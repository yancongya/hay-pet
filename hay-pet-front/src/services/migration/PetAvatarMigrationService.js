/**
 * 宠物头像迁移服务
 * 实现从 Supabase Storage 到缤纷云S3 的宠物头像迁移
 * 基于现有迁移服务的成熟模式
 */

import { getSupabase } from '@/utils/settings.js'
import userFolderManager from '@/utils/userFolderManager.js'
import { MigrationStorageFacade, tryWithRetry, shouldRetryError } from './MigrationStorageFacade.js'
import { isBinfenConfigured, testBinfenConnection } from './ConfigReader.js'

export class PetAvatarMigrationService {
  constructor(options = {}) {
    this.storageManager = options.storageManager
    this.onProgress = options.onProgress
    this.onLog = options.onLog
    this.userFolderManager = userFolderManager
    this.migrationFacade = null
    this.supabase = null
  }

  /**
   * 初始化服务
   */
  async initialize() {
    try {
      // 初始化Supabase
      this.supabase = await getSupabase()
      if (!this.supabase) {
        throw new Error('Supabase 未初始化')
      }

      // 检查缤纷云配置
      if (!isBinfenConfigured()) {
        throw new Error('缤纷云S3配置不完整')
      }

      // 测试连接
      const connectionResult = await testBinfenConnection()
      if (!connectionResult.success) {
        throw new Error(`连接测试失败: ${connectionResult.message}`)
      }

      // 初始化存储门面
      this.migrationFacade = new MigrationStorageFacade({ 
        storageManager: this.storageManager 
      })
      await this.migrationFacade.initialize()

      this.addLog('宠物头像迁移服务初始化成功', 'success')
      return { success: true }
    } catch (error) {
      this.addLog(`初始化失败: ${error.message}`, 'error')
      return { success: false, error: error.message }
    }
  }

  /**
   * 获取需要迁移的宠物头像列表
   */
  async getPendingAvatars() {
    try {
      const { data, error } = await this.supabase
        .from('pets')
        .select('*')
        .or('migration_status.is.null,migration_status.eq.pending')
        .not('avatar_url', 'is', null)

      if (error) throw error

      this.addLog(`找到 ${data.length} 个待迁移的宠物头像`, 'info')
      return { success: true, data }
    } catch (error) {
      this.addLog(`获取待迁移头像列表失败: ${error.message}`, 'error')
      return { success: false, error: error.message }
    }
  }

  /**
   * 迁移单个宠物头像
   */
  async migratePetAvatar(pet, userEmail = null) {
    const petName = pet.name || 'unknown'
    this.addLog(`开始迁移宠物 ${petName} 的头像`, 'info')

    try {
      // 更新迁移状态为进行中
      await this.updateMigrationStatus(pet.id, 'in_progress')

      // 1. 从Supabase下载头像
      this.updateProgress(20, `正在下载 ${petName} 的头像...`)
      const avatarBlob = await this.downloadAvatarFromSupabase(pet)

      // 2. 生成目标文件路径
      this.updateProgress(40, `正在生成存储路径...`)
      const targetPath = await this.generateAvatarPath(pet, userEmail)

      // 3. 上传到缤纷云S3
      this.updateProgress(60, `正在上传到缤纷云...`)
      const uploadResult = await this.uploadToS3(avatarBlob, targetPath, pet)

      // 4. 更新数据库记录
      this.updateProgress(80, `正在更新数据库...`)
      await this.updatePetRecord(pet.id, uploadResult, targetPath)

      // 5. 验证迁移结果
      this.updateProgress(90, `正在验证迁移结果...`)
      const isValid = await this.verifyMigration(uploadResult.data.key)
      if (!isValid) {
        throw new Error('迁移验证失败')
      }

      this.updateProgress(100, `${petName} 头像迁移完成`)
      this.addLog(`宠物 ${petName} 头像迁移成功`, 'success')

      return { success: true, targetPath, uploadResult }
    } catch (error) {
      this.addLog(`宠物 ${petName} 头像迁移失败: ${error.message}`, 'error')
      await this.updateMigrationStatus(pet.id, 'failed')
      return { success: false, error: error.message }
    }
  }

  /**
   * 批量迁移所有待迁移的头像
   */
  async migrateAllAvatars(userEmail = null) {
    try {
      const pendingResult = await this.getPendingAvatars()
      if (!pendingResult.success) {
        return pendingResult
      }

      const pets = pendingResult.data
      if (pets.length === 0) {
        this.addLog('没有需要迁移的宠物头像', 'info')
        return { success: true, migrated: 0 }
      }

      let successCount = 0
      let failedCount = 0

      for (let i = 0; i < pets.length; i++) {
        const pet = pets[i]
        const overallProgress = Math.floor((i / pets.length) * 100)
        
        this.updateProgress(overallProgress, `正在迁移第 ${i + 1}/${pets.length} 个头像...`)
        
        const result = await this.migratePetAvatar(pet, userEmail)
        if (result.success) {
          successCount++
        } else {
          failedCount++
        }

        // 添加延迟避免请求过于频繁
        if (i < pets.length - 1) {
          await this.delay(1000)
        }
      }

      this.updateProgress(100, '批量迁移完成')
      this.addLog(`批量迁移完成: 成功 ${successCount} 个，失败 ${failedCount} 个`, 'info')

      return { 
        success: true, 
        total: pets.length,
        migrated: successCount, 
        failed: failedCount 
      }
    } catch (error) {
      this.addLog(`批量迁移失败: ${error.message}`, 'error')
      return { success: false, error: error.message }
    }
  }

  /**
   * 从Supabase下载头像
   */
  async downloadAvatarFromSupabase(pet) {
    try {
      const { data, error } = await this.supabase.storage
        .from('pet-media')
        .download(pet.avatar_path)

      if (error) throw new Error(`下载失败: ${error.message}`)
      return data
    } catch (error) {
      throw new Error(`从Supabase下载头像失败: ${error.message}`)
    }
  }

  /**
   * 生成头像存储路径
   */
  async generateAvatarPath(pet, userEmail = null) {
    try {
      const petName = pet.name || 'unknown'
      const timestamp = Date.now()
      const fileExtension = this.getFileExtension(pet.avatar_path) || 'png'
      const fileName = `${pet.id}_avatar_${timestamp}.${fileExtension}`

      // 使用avatars作为功能文件夹
      const path = await this.userFolderManager.generateFilePath(
        petName, 
        'avatars', 
        fileName, 
        userEmail
      )

      return path
    } catch (error) {
      throw new Error(`生成存储路径失败: ${error.message}`)
    }
  }

  /**
   * 上传到缤纷云S3
   */
  async uploadToS3(avatarBlob, targetPath, pet) {
    try {
      const uploadResult = await tryWithRetry(
        () => this.migrationFacade.upload(avatarBlob, targetPath),
        {
          retries: 2,
          baseDelay: 1000,
          retryOn: shouldRetryError
        }
      )

      if (!uploadResult.success) {
        throw new Error(`[${uploadResult.errorCode}] ${uploadResult.message}`)
      }

      return uploadResult
    } catch (error) {
      throw new Error(`上传到S3失败: ${error.message}`)
    }
  }

  /**
   * 更新宠物记录
   */
  async updatePetRecord(petId, uploadResult, targetPath) {
    try {
      const { error } = await this.supabase
        .from('pets')
        .update({
          s3_avatar_path: targetPath,
          s3_avatar_url: uploadResult.data.key,
          storage_type: 'binfen',
          migration_status: 'completed',
          migrated_at: new Date().toISOString()
        })
        .eq('id', petId)

      if (error) throw error
    } catch (error) {
      throw new Error(`更新数据库记录失败: ${error.message}`)
    }
  }

  /**
   * 验证迁移结果
   */
  async verifyMigration(s3Key) {
    try {
      const urlResult = await this.migrationFacade.getUrl(s3Key)
      return urlResult.success && urlResult.data.url
    } catch (error) {
      this.addLog(`验证迁移结果失败: ${error.message}`, 'warning')
      return false
    }
  }

  /**
   * 更新迁移状态
   */
  async updateMigrationStatus(petId, status) {
    try {
      const { error } = await this.supabase
        .from('pets')
        .update({ migration_status: status })
        .eq('id', petId)

      if (error) throw error
    } catch (error) {
      console.error('更新迁移状态失败:', error)
    }
  }

  /**
   * 获取文件扩展名
   */
  getFileExtension(filePath) {
    if (!filePath) return null
    const parts = filePath.split('.')
    return parts.length > 1 ? parts[parts.length - 1] : null
  }

  /**
   * 延迟函数
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * 更新进度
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
   * 添加日志
   */
  addLog(message, type = 'info') {
    const timestamp = new Date().toLocaleTimeString()
    const logEntry = {
      timestamp,
      message,
      type
    }
    
    console.log(`[${timestamp}] [${type.toUpperCase()}] ${message}`)
    
    if (this.onLog) {
      this.onLog(logEntry)
    }
  }
}

export default PetAvatarMigrationService
