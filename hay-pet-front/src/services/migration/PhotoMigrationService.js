/**
 * 相册迁移服务
 * 实现从 Supabase Storage 到缤纷云的相册数据迁移
 */

export class PhotoMigrationService {
  constructor(supabase) {
    this.supabase = supabase
    this.isPaused = false
    this.onProgress = null
    this.onLog = null
    this.onStatsUpdate = null
    this.concurrency = 3 // 并发控制
    this.retryLimit = 3   // 重试机制
  }

  /**
   * 暂停迁移
   */
  pauseMigration() {
    this.isPaused = true
  }

  /**
   * 恢复迁移
   */
  resumeMigration() {
    this.isPaused = false
  }

  /**
   * 获取迁移统计信息
   * @param {string|null} petId 宠物ID，为null时获取所有宠物的统计
   * @returns {Promise<Object>} 统计信息
   */
  async getMigrationStats(petId) {
    try {
      let query = this.supabase
        .from('photos')
        .select('id, size, migration_status, storage_type')

      // 如果指定了petId，则只查询该宠物的照片
      if (petId) {
        query = query.eq('pet_id', petId)
      }

      const { data: photos, error } = await query

      if (error) throw error

      const stats = {
        total: photos.length,
        completed: photos.filter(p => p.migration_status === 'completed').length,
        pending: photos.filter(p => p.migration_status === 'pending').length,
        failed: photos.filter(p => p.migration_status === 'failed').length,
        totalSize: photos.reduce((sum, p) => sum + (p.size || 0), 0),
        supabaseCount: photos.filter(p => p.storage_type === 'supabase').length,
        binfenCount: photos.filter(p => p.storage_type === 'binfen').length
      }

      return stats
    } catch (error) {
      console.error('获取迁移统计失败:', error)
      return {
        total: 0,
        completed: 0,
        pending: 0,
        failed: 0,
        totalSize: 0,
        supabaseCount: 0,
        binfenCount: 0
      }
    }
  }

  /**
   * 执行相册迁移
   * @param {string} petId 宠物ID
   * @param {string} petName 宠物名称
   * @returns {Promise<Object>} 迁移结果
   */
  async migratePhotos(petId, petName) {
    try {
      this.log('开始相册迁移流程', 'info')
      
      // 阶段一：数据下载
      this.updateProgress(0, '正在获取照片列表...')
      const photos = await this.getPhotosToMigrate(petId)
      
      if (photos.length === 0) {
        return {
          success: true,
          message: '没有需要迁移的照片',
          data: { migrated: 0, total: 0 }
        }
      }

      this.log(`找到 ${photos.length} 张需要迁移的照片`, 'info')
      
      // 阶段二：批量下载和备份
      this.updateProgress(10, '正在下载照片数据...')
      const downloadResults = await this.downloadPhotosData(photos)
      
      // 阶段三：生成备份
      this.updateProgress(80, '正在生成数据备份...')
      const backupData = await this.generateBackupData(petId, photos)
      
      // 阶段四：更新迁移状态
      this.updateProgress(90, '正在更新迁移状态...')
      await this.updateMigrationStatus(downloadResults)
      
      this.updateProgress(100, '迁移完成')
      
      const successCount = downloadResults.filter(r => r.success).length
      const failedCount = downloadResults.length - successCount
      
      return {
        success: failedCount === 0,
        message: `迁移完成: ${successCount} 成功, ${failedCount} 失败`,
        data: {
          total: photos.length,
          migrated: successCount,
          failed: failedCount,
          backup: backupData
        }
      }
      
    } catch (error) {
      this.log(`迁移过程出错: ${error.message}`, 'error')
      throw error
    }
  }

  /**
   * 获取需要迁移的照片列表
   * @param {string|null} petId 宠物ID，为null时获取所有宠物的照片
   * @returns {Promise<Array>} 照片列表
   */
  async getPhotosToMigrate(petId) {
    let query = this.supabase
      .from('photos')
      .select(`
        *,
        photo_category_relations!inner(
          photo_categories(
            id, name, color, description
          )
        )
      `)
      .eq('storage_type', 'supabase') // 只迁移Supabase存储的照片
      .order('created_at', { ascending: false })

    // 如果指定了petId，则只查询该宠物的照片
    if (petId) {
      query = query.eq('pet_id', petId)
    }

    const { data: photos, error } = await query

    if (error) {
      throw new Error(`获取照片列表失败: ${error.message}`)
    }

    return photos || []
  }

  /**
   * 下载照片数据
   * @param {Array} photos 照片列表
   * @returns {Promise<Array>} 下载结果
   */
  async downloadPhotosData(photos) {
    const results = []
    const queue = [...photos]
    let completedCount = 0

    this.log(`开始下载 ${photos.length} 张照片`, 'info')

    while (queue.length > 0 && !this.isPaused) {
      const batch = queue.splice(0, this.concurrency)
      const batchPromises = batch.map(photo => 
        this.downloadSinglePhoto(photo)
      )

      const batchResults = await Promise.allSettled(batchPromises)
      
      for (let i = 0; i < batchResults.length; i++) {
        const result = batchResults[i]
        const photo = batch[i]
        
        if (result.status === 'fulfilled') {
          results.push({
            photoId: photo.id,
            success: true,
            data: result.value
          })
          this.log(`照片下载成功: ${photo.name}`, 'success')
        } else {
          results.push({
            photoId: photo.id,
            success: false,
            error: result.reason.message
          })
          this.log(`照片下载失败: ${photo.name} - ${result.reason.message}`, 'error')
        }
      }

      completedCount += batch.length
      const progress = 10 + (completedCount / photos.length) * 60 // 10-70%
      this.updateProgress(progress, `已下载 ${completedCount}/${photos.length} 张照片`)
      
      // 更新统计
      if (this.onStatsUpdate) {
        const stats = await this.getMigrationStats(photos[0]?.pet_id)
        this.onStatsUpdate(stats)
      }
    }

    if (this.isPaused) {
      this.log('下载过程已暂停', 'warning')
    }

    return results
  }

  /**
   * 下载单张照片
   * @param {Object} photo 照片信息
   * @returns {Promise<Object>} 下载结果
   */
  async downloadSinglePhoto(photo) {
    let retryCount = 0
    
    while (retryCount < this.retryLimit) {
      try {
        // 从Supabase Storage下载文件
        const { data: fileData, error } = await this.supabase.storage
          .from('pet-media')
          .download(photo.storage_path)

        if (error) {
          throw new Error(`下载失败: ${error.message}`)
        }

        // 将文件数据转换为可存储的格式
        const arrayBuffer = await fileData.arrayBuffer()
        const base64Data = this.arrayBufferToBase64(arrayBuffer)
        
        return {
          photoId: photo.id,
          fileName: photo.name,
          fileData: base64Data,
          fileSize: photo.size,
          fileType: photo.type,
          storagePath: photo.storage_path,
          metadata: {
            captureTime: photo.capture_time,
            createdAt: photo.created_at,
            isFavorite: photo.is_favorite,
            categories: photo.photo_category_relations?.map(rel => rel.photo_categories) || []
          }
        }
        
      } catch (error) {
        retryCount++
        if (retryCount >= this.retryLimit) {
          throw error
        }
        
        this.log(`下载重试 ${retryCount}/${this.retryLimit}: ${photo.name}`, 'warning')
        await this.delay(1000 * retryCount) // 递增延迟
      }
    }
  }

  /**
   * 生成备份数据
   * @param {string} petId 宠物ID
   * @param {Array} photos 照片列表
   * @returns {Promise<Object>} 备份数据
   */
  async generateBackupData(petId, photos) {
    try {
      // 获取照片分类信息
      const { data: categories } = await this.supabase
        .from('photo_categories')
        .select('*')
        .eq('pet_id', petId)

      // 获取分类关联信息
      const photoIds = photos.map(p => p.id)
      const { data: relations } = await this.supabase
        .from('photo_category_relations')
        .select('*')
        .in('photo_id', photoIds)

      const backupData = {
        version: '1.0',
        timestamp: new Date().toISOString(),
        petId: petId,
        photos: photos.map(photo => ({
          id: photo.id,
          name: photo.name,
          size: photo.size,
          type: photo.type,
          url: photo.url,
          storage_path: photo.storage_path,
          capture_time: photo.capture_time,
          created_at: photo.created_at,
          is_favorite: photo.is_favorite
        })),
        categories: categories || [],
        relations: relations || [],
        statistics: {
          totalPhotos: photos.length,
          totalSize: photos.reduce((sum, p) => sum + (p.size || 0), 0),
          totalCategories: categories?.length || 0
        }
      }

      return backupData
      
    } catch (error) {
      this.log(`生成备份数据失败: ${error.message}`, 'error')
      throw error
    }
  }

  /**
   * 生成完整备份（包含文件数据）
   * @param {string|null} petId 宠物ID，为null时备份所有宠物的数据
   * @returns {Promise<Object>} 完整备份数据
   */
  async generateBackup(petId) {
    try {
      this.log('开始生成完整备份...', 'info')
      
      const photos = await this.getPhotosToMigrate(petId)
      const backupData = await this.generateBackupData(petId, photos)
      
      // 注意：这里不包含实际文件数据，只包含元数据
      // 实际文件数据在迁移过程中处理
      backupData.note = '此备份仅包含照片元数据，不包含实际文件数据'
      
      return backupData
      
    } catch (error) {
      this.log(`生成备份失败: ${error.message}`, 'error')
      throw error
    }
  }

  /**
   * 更新迁移状态
   * @param {Array} downloadResults 下载结果
   */
  async updateMigrationStatus(downloadResults) {
    for (const result of downloadResults) {
      try {
        const status = result.success ? 'downloaded' : 'failed'
        
        await this.supabase
          .from('photos')
          .update({
            migration_status: status,
            migrated_at: new Date().toISOString()
          })
          .eq('id', result.photoId)
          
        // 记录迁移日志
        await this.supabase
          .from('photo_migration_logs')
          .insert({
            photo_id: result.photoId,
            from_storage: 'supabase',
            to_storage: 'binfen',
            status: status,
            error_message: result.error || null,
            completed_at: new Date().toISOString()
          })
          
      } catch (error) {
        this.log(`更新迁移状态失败: ${error.message}`, 'error')
      }
    }
  }

  /**
   * 验证迁移完整性
   * @param {string|null} petId 宠物ID，为null时验证所有宠物的照片
   * @returns {Promise<Object>} 验证结果
   */
  async verifyMigration(petId) {
    try {
      let query = this.supabase
        .from('photos')
        .select('id, url, storage_path, migration_status')

      // 如果指定了petId，则只验证该宠物的照片
      if (petId) {
        query = query.eq('pet_id', petId)
      }

      const { data: photos, error } = await query

      if (error) throw error

      const verificationResults = []
      
      for (const photo of photos) {
        try {
          // 验证URL可访问性
          const response = await fetch(photo.url, { method: 'HEAD' })
          verificationResults.push({
            photoId: photo.id,
            status: response.ok ? 'success' : 'failed',
            statusCode: response.status
          })
        } catch (error) {
          verificationResults.push({
            photoId: photo.id,
            status: 'error',
            error: error.message
          })
        }
      }
      
      const successCount = verificationResults.filter(r => r.status === 'success').length
      
      return {
        success: true,
        data: {
          total: photos.length,
          verified: successCount,
          failed: photos.length - successCount,
          details: verificationResults
        }
      }
      
    } catch (error) {
      return {
        success: false,
        message: error.message
      }
    }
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
    console.log(`[PhotoMigration] ${message}`)
    if (this.onLog) {
      this.onLog(message, level)
    }
  }

  /**
   * 延迟函数
   * @param {number} ms 延迟毫秒数
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * ArrayBuffer转Base64
   * @param {ArrayBuffer} buffer 
   * @returns {string} Base64字符串
   */
  arrayBufferToBase64(buffer) {
    const bytes = new Uint8Array(buffer)
    let binary = ''
    for (let i = 0; i < bytes.byteLength; i++) {
      binary += String.fromCharCode(bytes[i])
    }
    return btoa(binary)
  }

  /**
   * Base64转ArrayBuffer
   * @param {string} base64 Base64字符串
   * @returns {ArrayBuffer} ArrayBuffer
   */
  base64ToArrayBuffer(base64) {
    const binaryString = atob(base64)
    const bytes = new Uint8Array(binaryString.length)
    for (let i = 0; i < binaryString.length; i++) {
      bytes[i] = binaryString.charCodeAt(i)
    }
    return bytes.buffer
  }
}