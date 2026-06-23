/**
 * 花费记录图片迁移服务
 * 实现从 Supabase Storage 到缤纷云S3 的花费记录图片迁移
 * 基于 PhotoMigrationService 和 DocumentMigrationService 的成熟模式
 */

import { BinfenCloudS3Storage } from '@/services/storage/BinfenCloudS3Storage.js'
import { globalSettings } from '@/utils/settings.js'
import userFolderManager from '@/utils/userFolderManager.js'
import { MigrationStorageFacade, tryWithRetry, shouldRetryError } from './MigrationStorageFacade.js'
import { isBinfenConfigured, testBinfenConnection } from './ConfigReader.js'

export class ExpenseImageMigrationService {
  constructor(supabase) {
    this.supabase = supabase
    this.binfenStorage = null
    this.migrationFacade = null  // 新增：统一存储门面
    this.userFolderManager = userFolderManager
    this.isPaused = false
    this.currentBatch = null
    this.migrationStats = {
      total: 0,
      processed: 0,
      success: 0,
      failed: 0,
      skipped: 0
    }

    // 回调函数
    this.onProgress = null
    this.onLog = null
    this.onStatsUpdate = null
    this.concurrency = 3 // 并发控制
    this.retryLimit = 3   // 重试机制
  }

  /**
   * 初始化缤纷云S3存储
   * 新版本：使用统一存储门面，同时保持向后兼容
   */
  initBinfenStorage() {
    try {
      // 检查配置完整性（使用统一配置读取器）
      if (!isBinfenConfigured()) {
        throw new Error('缤纷云S3配置不完整')
      }

      // 创建统一存储门面
      this.migrationFacade = new MigrationStorageFacade()

      // 保持向后兼容：仍然创建原有的 binfenStorage
      const config = globalSettings.storage?.binfenS3
      this.binfenStorage = new BinfenCloudS3Storage(config)

      this.log('存储服务初始化成功（使用统一接口）', 'success')
      return true
    } catch (error) {
      this.log(`存储服务初始化失败: ${error.message}`, 'error')
      return false
    }
  }

  /**
   * 暂停迁移
   */
  pauseMigration() {
    this.isPaused = true
    this.log('迁移已暂停', 'warning')
  }

  /**
   * 恢复迁移
   */
  resumeMigration() {
    this.isPaused = false
    this.log('迁移已恢复', 'info')
  }

  /**
   * 重置迁移状态
   */
  resetMigration() {
    this.isPaused = false
    this.currentBatch = null
    this.migrationStats = {
      total: 0,
      processed: 0,
      success: 0,
      failed: 0,
      skipped: 0
    }
    this.log('迁移状态已重置', 'info')
  }

  /**
   * 获取迁移统计信息
   * @param {string|null} petId 宠物ID，为null时获取所有宠物的统计
   * @returns {Promise<Object>} 统计信息
   */
  async getMigrationStats(petId = null) {
    try {
      // 检查存储字段是否存在
      const hasStorageFields = await this.checkStorageFieldsExist()

      let selectFields = 'id, image_url, additional_images'
      if (hasStorageFields) {
        selectFields += ', storage_type, migration_status'
      }

      let query = this.supabase
        .from('expense_records')
        .select(selectFields)
        .or('image_url.not.is.null,additional_images.not.is.null')

      // 如果指定了petId，则只查询该宠物的记录
      if (petId) {
        query = query.eq('pet_id', petId)
      }

      const { data: records, error } = await query

      if (error) throw error

      const stats = {
        total: records.length,
        completed: hasStorageFields ? records.filter(r => r.migration_status === 'completed').length : 0,
        pending: hasStorageFields ? records.filter(r => r.migration_status === 'pending').length : records.length,
        failed: hasStorageFields ? records.filter(r => r.migration_status === 'failed').length : 0,
        processing: hasStorageFields ? records.filter(r => r.migration_status === 'processing').length : 0,
        supabaseCount: hasStorageFields ? records.filter(r => r.storage_type === 'supabase' || !r.storage_type).length : records.length,
        binfenCount: hasStorageFields ? records.filter(r => r.storage_type === 'binfen_s3').length : 0,
        databaseReady: hasStorageFields
      }

      return stats
    } catch (error) {
      console.error('获取迁移统计失败:', error)
      return {
        total: 0,
        completed: 0,
        pending: 0,
        failed: 0,
        processing: 0,
        supabaseCount: 0,
        binfenCount: 0,
        databaseReady: false
      }
    }
  }

  /**
   * 阶段1: 扫描需要迁移的花费记录
   * @param {string|null} petId 宠物ID
   * @returns {Promise<Object>} 扫描结果
   */
  async startPhase1(petId = null) {
    try {
      this.updateProgress(0, '正在扫描花费记录...')
      this.log('开始阶段1: 数据扫描', 'info')

      const records = await this.getExpenseRecordsToMigrate(petId)
      this.migrationStats.total = records.length

      this.log(`找到 ${records.length} 条需要迁移的花费记录`, 'info')
      this.updateProgress(25, `扫描完成，找到 ${records.length} 条记录`)

      return {
        success: true,
        data: records,
        message: `扫描完成，找到 ${records.length} 条需要迁移的记录`
      }
    } catch (error) {
      this.log(`阶段1失败: ${error.message}`, 'error')
      throw error
    }
  }

  /**
   * 阶段2: 下载图片数据
   * @param {Array} records 花费记录列表
   * @returns {Promise<Object>} 下载结果
   */
  async startPhase2(records) {
    try {
      this.updateProgress(25, '正在下载图片数据...')
      this.log('开始阶段2: 图片下载', 'info')

      const downloadResults = await this.downloadExpenseImages(records)

      this.updateProgress(50, '图片下载完成')
      this.log(`图片下载完成，成功: ${downloadResults.filter(r => r.success).length}`, 'success')

      return {
        success: true,
        data: downloadResults,
        message: '图片下载完成'
      }
    } catch (error) {
      this.log(`阶段2失败: ${error.message}`, 'error')
      throw error
    }
  }

  /**
   * 阶段3: 上传到缤纷云S3
   * @param {Array} downloadResults 下载结果
   * @returns {Promise<Object>} 上传结果
   */
  async startPhase3(downloadResults) {
    try {
      this.updateProgress(50, '正在上传到缤纷云S3...')
      this.log('开始阶段3: S3上传', 'info')

      if (!this.initBinfenStorage()) {
        throw new Error('缤纷云S3存储初始化失败')
      }

      const uploadResults = await this.uploadToS3(downloadResults)

      this.updateProgress(75, 'S3上传完成')
      this.log(`S3上传完成，成功: ${uploadResults.filter(r => r.success).length}`, 'success')

      return {
        success: true,
        data: uploadResults,
        message: 'S3上传完成'
      }
    } catch (error) {
      this.log(`阶段3失败: ${error.message}`, 'error')
      throw error
    }
  }

  /**
   * 阶段4: 更新数据库记录
   * @param {Array} uploadResults 上传结果
   * @returns {Promise<Object>} 更新结果
   */
  async startPhase4(uploadResults) {
    try {
      this.updateProgress(75, '正在更新数据库记录...')
      this.log('开始阶段4: 数据库更新', 'info')

      const updateResults = await this.updateDatabaseRecords(uploadResults)

      this.updateProgress(100, '迁移完成')
      this.log('迁移流程完成', 'success')

      return {
        success: true,
        data: updateResults,
        message: '迁移完成'
      }
    } catch (error) {
      this.log(`阶段4失败: ${error.message}`, 'error')
      throw error
    }
  }

  /**
   * 获取需要迁移的花费记录列表
   * @param {string|null} petId 宠物ID
   * @returns {Promise<Array>} 记录列表
   */
  async getExpenseRecordsToMigrate(petId = null) {
    try {
      // 首先检查数据库结构是否已更新
      const hasStorageFields = await this.checkStorageFieldsExist()

      let query = this.supabase
        .from('expense_records')
        .select(`
          *,
          pets(id, name, user_id)
        `)
        .or('image_url.not.is.null,additional_images.not.is.null')
        .order('created_at', { ascending: false })

      // 如果存储字段存在，则添加存储相关的过滤条件
      if (hasStorageFields) {
        query = query
          .or('storage_type.eq.supabase,storage_type.is.null')
          .eq('migration_status', 'pending')
      }

      // 如果指定了petId，则只查询该宠物的记录
      if (petId) {
        query = query.eq('pet_id', petId)
      }

      const { data: records, error } = await query

      if (error) {
        throw new Error(`获取花费记录列表失败: ${error.message}`)
      }

      return records || []
    } catch (error) {
      // 如果是字段不存在的错误，提供更友好的错误信息
      if (error.message.includes('column') && error.message.includes('does not exist')) {
        throw new Error('数据库结构未更新，请先执行数据库迁移脚本。详见文档：hay-pet-front/database/migrations/add_storage_fields_to_expense_records.sql')
      }
      throw error
    }
  }

  /**
   * 检查存储相关字段是否存在
   * @returns {Promise<boolean>} 字段是否存在
   */
  async checkStorageFieldsExist() {
    try {
      // 尝试查询一条记录的storage_type字段
      const { error } = await this.supabase
        .from('expense_records')
        .select('storage_type')
        .limit(1)

      return !error
    } catch (error) {
      return false
    }
  }

  /**
   * 生成S3存储路径
   * @param {Object} expenseRecord 花费记录
   * @param {string} imageType 图片类型 ('main' 或 'additional')
   * @param {number} imageIndex 图片索引（额外图片使用）
   * @returns {Promise<string>} S3路径
   */
  async generateS3Path(expenseRecord, imageType, imageIndex = 0) {
    // 获取当前登录用户的邮箱
    let userEmail = 'unknown'
    try {
      const { data: { user } } = await this.supabase.auth.getUser()
      userEmail = user?.email || 'unknown'
    } catch (error) {
      this.log(`获取当前用户邮箱失败: ${error.message}`, 'warning')
      userEmail = 'unknown'
    }

    const petName = expenseRecord.pets?.name || 'unknown'
    const recordDate = new Date(expenseRecord.date || expenseRecord.created_at)
    const timestamp = recordDate.getTime()

    const suffix = imageType === 'main' ? 'main' : `additional_${imageIndex}`
    const fileName = `expense_${expenseRecord.id}_${suffix}_${timestamp}.jpg`

    return await this.userFolderManager.generateFilePath(petName, 'expense_records', fileName, userEmail)
  }

  /**
   * 更新进度
   * @param {number} percentage 进度百分比
   * @param {string} message 进度消息
   */
  updateProgress(percentage, message) {
    if (this.onProgress) {
      this.onProgress({
        percentage: Math.min(100, Math.max(0, percentage)),
        message: message
      })
    }
  }

  /**
   * 记录日志
   * @param {string} message 日志消息
   * @param {string} level 日志级别
   */
  log(message, level = 'info') {
    console.log(`[ExpenseImageMigration] ${message}`)
    if (this.onLog) {
      this.onLog(message, level)
    }
  }

  /**
   * 下载花费记录图片
   * @param {Array} records 花费记录列表
   * @returns {Promise<Array>} 下载结果
   */
  async downloadExpenseImages(records) {
    const results = []
    const queue = [...records]
    let completedCount = 0

    this.log(`开始下载 ${records.length} 条记录的图片`, 'info')

    while (queue.length > 0 && !this.isPaused) {
      const batch = queue.splice(0, this.concurrency)
      const batchPromises = batch.map(record =>
        this.downloadSingleRecordImages(record)
      )

      const batchResults = await Promise.allSettled(batchPromises)

      for (let i = 0; i < batchResults.length; i++) {
        const result = batchResults[i]
        const record = batch[i]

        if (result.status === 'fulfilled') {
          results.push({
            recordId: record.id,
            success: true,
            data: result.value
          })
          this.log(`记录图片下载成功: ${record.id}`, 'success')
        } else {
          results.push({
            recordId: record.id,
            success: false,
            error: result.reason.message
          })
          this.log(`记录图片下载失败: ${record.id} - ${result.reason.message}`, 'error')
        }
      }

      completedCount += batch.length
      const progress = 25 + (completedCount / records.length) * 25 // 25-50%
      this.updateProgress(progress, `已处理 ${completedCount}/${records.length} 条记录`)
    }

    if (this.isPaused) {
      this.log('下载过程已暂停', 'warning')
    }

    return results
  }

  /**
   * 下载单条记录的所有图片
   * @param {Object} record 花费记录
   * @returns {Promise<Object>} 下载结果
   */
  async downloadSingleRecordImages(record) {
    const images = []

    try {
      // 下载主图片
      if (record.image_url && record.image_path) {
        const mainImage = await this.downloadSingleImage(record.image_url, record.image_path, 'main', 0)
        if (mainImage) {
          images.push(mainImage)
        }
      }

      // 下载额外图片
      if (record.additional_images && record.additional_image_paths) {
        try {
          const additionalUrls = JSON.parse(record.additional_images)
          const additionalPaths = JSON.parse(record.additional_image_paths)

          for (let i = 0; i < additionalUrls.length; i++) {
            const url = additionalUrls[i]
            const path = additionalPaths[i]
            if (url && path) {
              const additionalImage = await this.downloadSingleImage(url, path, 'additional', i)
              if (additionalImage) {
                images.push(additionalImage)
              }
            }
          }
        } catch (e) {
          this.log(`解析额外图片失败: ${record.id}`, 'warning')
        }
      }

      return {
        recordId: record.id,
        record: record,
        images: images
      }
    } catch (error) {
      throw new Error(`下载记录 ${record.id} 的图片失败: ${error.message}`)
    }
  }

  /**
   * 下载单张图片
   * @param {string} imageUrl 图片URL
   * @param {string} imagePath 图片路径
   * @param {string} imageType 图片类型
   * @param {number} imageIndex 图片索引
   * @returns {Promise<Object|null>} 图片数据
   */
  async downloadSingleImage(imageUrl, imagePath, imageType, imageIndex) {
    let retryCount = 0

    while (retryCount < this.retryLimit) {
      try {
        // 从URL直接下载（适用于Supabase公共URL）
        const response = await fetch(imageUrl)
        if (!response.ok) {
          throw new Error(`HTTP ${response.status}: ${response.statusText}`)
        }

        const blob = await response.blob()
        const arrayBuffer = await blob.arrayBuffer()

        return {
          type: imageType,
          index: imageIndex,
          originalUrl: imageUrl,
          originalPath: imagePath,
          data: arrayBuffer,
          size: blob.size,
          mimeType: blob.type
        }

      } catch (error) {
        retryCount++
        if (retryCount >= this.retryLimit) {
          this.log(`图片下载失败 ${imageType}[${imageIndex}]: ${error.message}`, 'error')
          return null
        }

        this.log(`图片下载重试 ${retryCount}/${this.retryLimit}: ${imageType}[${imageIndex}]`, 'warning')
        await this.delay(1000 * retryCount)
      }
    }

    return null
  }

  /**
   * 上传图片到缤纷云S3
   * @param {Array} downloadResults 下载结果
   * @returns {Promise<Array>} 上传结果
   */
  async uploadToS3(downloadResults) {
    const results = []
    const queue = [...downloadResults.filter(r => r.success)]
    let completedCount = 0

    this.log(`开始上传 ${queue.length} 条记录的图片到S3`, 'info')

    while (queue.length > 0 && !this.isPaused) {
      const batch = queue.splice(0, this.concurrency)
      const batchPromises = batch.map(result =>
        this.uploadSingleRecordToS3(result.data)
      )

      const batchResults = await Promise.allSettled(batchPromises)

      for (let i = 0; i < batchResults.length; i++) {
        const result = batchResults[i]
        const downloadResult = batch[i]

        if (result.status === 'fulfilled') {
          results.push({
            recordId: downloadResult.data.recordId,
            success: true,
            data: result.value
          })
          this.log(`记录S3上传成功: ${downloadResult.data.recordId}`, 'success')
        } else {
          results.push({
            recordId: downloadResult.data.recordId,
            success: false,
            error: result.reason.message
          })
          this.log(`记录S3上传失败: ${downloadResult.data.recordId} - ${result.reason.message}`, 'error')
        }
      }

      completedCount += batch.length
      const progress = 50 + (completedCount / queue.length) * 25 // 50-75%
      this.updateProgress(progress, `已上传 ${completedCount}/${queue.length} 条记录`)
    }

    if (this.isPaused) {
      this.log('上传过程已暂停', 'warning')
    }

    return results
  }

  /**
   * 上传单条记录的所有图片到S3
   * @param {Object} recordData 记录数据
   * @returns {Promise<Object>} 上传结果
   */
  async uploadSingleRecordToS3(recordData) {
    const uploadedImages = []

    try {
      for (const image of recordData.images) {
        const s3Path = await this.generateS3Path(recordData.record, image.type, image.index)

        // 使用统一存储门面进行上传（带重试机制）
        const uploadResult = await tryWithRetry(
          () => this.migrationFacade.upload(image.data, s3Path),
          {
            retries: this.retryLimit - 1, // 减1因为第一次不算重试
            baseDelay: 1000,
            retryOn: shouldRetryError
          }
        )

        if (uploadResult.success) {
          uploadedImages.push({
            type: image.type,
            index: image.index,
            originalUrl: image.originalUrl,
            originalPath: image.originalPath,
            s3Path: uploadResult.data.key, // 使用统一返回结构
            s3Key: uploadResult.data.key,
            size: image.size
          })
          this.log(`图片上传成功: ${s3Path} (策略: ${uploadResult.meta?.strategy || 'unknown'})`, 'success')
        } else {
          throw new Error(`[${uploadResult.errorCode}] ${uploadResult.message}`)
        }
      }

      return {
        recordId: recordData.recordId,
        record: recordData.record,
        uploadedImages: uploadedImages
      }
    } catch (error) {
      throw new Error(`上传记录 ${recordData.recordId} 的图片失败: ${error.message}`)
    }
  }

  /**
   * 更新数据库记录
   * @param {Array} uploadResults 上传结果
   * @returns {Promise<Array>} 更新结果
   */
  async updateDatabaseRecords(uploadResults) {
    const results = []
    const successfulUploads = uploadResults.filter(r => r.success)
    let completedCount = 0

    this.log(`开始更新 ${successfulUploads.length} 条数据库记录`, 'info')
    this.currentBatch = `batch_${Date.now()}`

    for (const uploadResult of successfulUploads) {
      if (this.isPaused) break

      try {
        const updateData = this.prepareUpdateData(uploadResult.data, this.currentBatch)

        const { error } = await this.supabase
          .from('expense_records')
          .update(updateData)
          .eq('id', uploadResult.data.recordId)

        if (error) {
          throw new Error(`数据库更新失败: ${error.message}`)
        }

        // 记录迁移日志
        await this.createMigrationLogs(uploadResult.data, this.currentBatch)

        results.push({
          recordId: uploadResult.data.recordId,
          success: true
        })

        this.log(`数据库记录更新成功: ${uploadResult.data.recordId}`, 'success')

      } catch (error) {
        results.push({
          recordId: uploadResult.data.recordId,
          success: false,
          error: error.message
        })
        this.log(`数据库记录更新失败: ${uploadResult.data.recordId} - ${error.message}`, 'error')
      }

      completedCount++
      const progress = 75 + (completedCount / successfulUploads.length) * 25 // 75-100%
      this.updateProgress(progress, `已更新 ${completedCount}/${successfulUploads.length} 条记录`)
    }

    return results
  }

  /**
   * 准备数据库更新数据
   * @param {Object} uploadData 上传数据
   * @param {string} batchId 批次ID
   * @returns {Object} 更新数据
   */
  prepareUpdateData(uploadData, batchId) {
    const mainImage = uploadData.uploadedImages.find(img => img.type === 'main')
    const additionalImages = uploadData.uploadedImages.filter(img => img.type === 'additional')

    const updateData = {
      storage_type: 'binfen_s3',
      migration_status: 'completed',
      migration_batch: batchId,
      migrated_at: new Date().toISOString()
    }

    // 设置主图片S3路径
    if (mainImage) {
      updateData.s3_image_path = mainImage.s3Path
    }

    // 设置额外图片S3路径
    if (additionalImages.length > 0) {
      const s3Paths = additionalImages
        .sort((a, b) => a.index - b.index)
        .map(img => img.s3Path)
      updateData.s3_additional_images = JSON.stringify(s3Paths)
    }

    return updateData
  }

  /**
   * 创建迁移日志
   * @param {Object} uploadData 上传数据
   * @param {string} batchId 批次ID
   */
  async createMigrationLogs(uploadData, batchId) {
    const logs = uploadData.uploadedImages.map(image => ({
      expense_record_id: uploadData.recordId,
      migration_batch: batchId,
      image_type: image.type,
      image_index: image.type === 'additional' ? image.index : null,
      original_url: image.originalUrl,
      original_path: image.originalPath,
      s3_path: image.s3Path,
      s3_url: image.s3Path, // 可以根据需要生成完整URL
      file_size: image.size,
      migration_status: 'completed',
      completed_at: new Date().toISOString(),
      retry_count: 0
    }))

    const { error } = await this.supabase
      .from('expense_image_migration_logs')
      .insert(logs)

    if (error) {
      this.log(`创建迁移日志失败: ${error.message}`, 'warning')
    }
  }

  /**
   * 批量迁移花费记录图片
   * @param {string|null} petId 宠物ID
   * @param {number} batchSize 批次大小
   * @returns {Promise<Object>} 迁移结果
   */
  async batchMigrateExpenseImages(petId = null, batchSize = 10) {
    try {
      this.resetMigration()
      this.log('开始批量迁移花费记录图片', 'info')

      // 阶段1: 扫描数据
      const phase1Result = await this.startPhase1(petId)
      if (!phase1Result.success || phase1Result.data.length === 0) {
        return {
          success: true,
          message: '没有需要迁移的记录',
          stats: this.migrationStats
        }
      }

      // 限制批次大小
      const records = phase1Result.data.slice(0, batchSize)

      // 阶段2: 下载图片
      const phase2Result = await this.startPhase2(records)
      if (!phase2Result.success) {
        throw new Error('图片下载阶段失败')
      }

      // 阶段3: 上传到S3
      const phase3Result = await this.startPhase3(phase2Result.data)
      if (!phase3Result.success) {
        throw new Error('S3上传阶段失败')
      }

      // 阶段4: 更新数据库
      const phase4Result = await this.startPhase4(phase3Result.data)
      if (!phase4Result.success) {
        throw new Error('数据库更新阶段失败')
      }

      // 统计结果
      const successCount = phase4Result.data.filter(r => r.success).length
      const failedCount = phase4Result.data.length - successCount

      this.migrationStats.processed = records.length
      this.migrationStats.success = successCount
      this.migrationStats.failed = failedCount

      return {
        success: failedCount === 0,
        message: `迁移完成: ${successCount} 成功, ${failedCount} 失败`,
        stats: this.migrationStats
      }

    } catch (error) {
      this.log(`批量迁移失败: ${error.message}`, 'error')
      throw error
    }
  }

  /**
   * 延迟函数
   * @param {number} ms 延迟毫秒数
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }
}
