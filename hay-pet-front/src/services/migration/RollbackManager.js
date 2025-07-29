/**
 * 回滚管理器
 * 负责安全地回滚迁移操作，恢复到原始状态
 */

import { supabase } from '@/utils/supabase.js'
import { storageManager } from '@/services/storage/StorageManager.js'

export class RollbackManager {
  constructor() {
    this.isRunning = false
    this.processedCount = 0
    this.successCount = 0
    this.errorCount = 0
    this.errors = []
    this.onProgress = null
    this.onComplete = null
    this.onError = null
  }

  /**
   * 开始回滚过程
   * @param {Object} options 回滚选项
   */
  async startRollback(options = {}) {
    if (this.isRunning) {
      throw new Error('回滚正在进行中，请等待完成')
    }

    try {
      this.isRunning = true
      this.resetCounters()

      const {
        petIds = [], // 指定宠物ID，空数组表示回滚所有
        fromStorage = '123pan', // 要回滚的源存储
        toStorage = 'supabase', // 回滚到的目标存储
        deleteFromSource = false // 是否删除源存储中的文件
      } = options

      // 获取需要回滚的照片
      const photosToRollback = await this.getPhotosToRollback(petIds, fromStorage)
      
      if (photosToRollback.length === 0) {
        this.onComplete?.({ message: '没有需要回滚的照片' })
        return
      }

      console.log(`开始回滚 ${photosToRollback.length} 张照片`)

      // 逐个处理照片回滚
      for (const photo of photosToRollback) {
        if (!this.isRunning) break // 检查是否被停止

        await this.rollbackPhoto(photo, toStorage, deleteFromSource)
        
        // 报告进度
        this.onProgress?.({
          processedCount: this.processedCount,
          successCount: this.successCount,
          errorCount: this.errorCount,
          totalCount: photosToRollback.length,
          progress: (this.processedCount / photosToRollback.length) * 100
        })

        // 避免过快处理
        await this.delay(500)
      }

      this.isRunning = false
      this.onComplete?.({
        totalCount: photosToRollback.length,
        successCount: this.successCount,
        errorCount: this.errorCount,
        errors: this.errors
      })

    } catch (error) {
      this.isRunning = false
      this.onError?.(error)
      throw error
    }
  }

  /**
   * 停止回滚
   */
  stopRollback() {
    this.isRunning = false
  }

  /**
   * 获取需要回滚的照片
   * @param {Array} petIds 宠物ID数组
   * @param {string} fromStorage 源存储类型
   * @returns {Array} 照片列表
   */
  async getPhotosToRollback(petIds = [], fromStorage = '123pan') {
    let query = supabase
      .from('photos')
      .select('*')
      .eq('storage_type', fromStorage)
      .eq('migration_status', 'completed')

    if (petIds.length > 0) {
      query = query.in('pet_id', petIds)
    }

    const { data, error } = await query.order('migrated_at', { ascending: false })

    if (error) {
      throw new Error(`获取待回滚照片失败: ${error.message}`)
    }

    return data || []
  }

  /**
   * 回滚单张照片
   * @param {Object} photo 照片对象
   * @param {string} toStorage 目标存储
   * @param {boolean} deleteFromSource 是否删除源文件
   */
  async rollbackPhoto(photo, toStorage, deleteFromSource = false) {
    const rollbackLogId = await this.createRollbackLog(photo, toStorage)
    
    try {
      // 检查是否有原始URL可以恢复
      if (photo.original_url && toStorage === 'supabase') {
        // 直接恢复到原始URL
        await this.restoreToOriginalUrl(photo)
      } else {
        // 需要重新下载和上传
        await this.reuploadPhoto(photo, toStorage)
      }

      // 如果需要，删除源存储中的文件
      if (deleteFromSource) {
        await this.deleteFromSourceStorage(photo)
      }

      // 更新回滚日志
      await this.updateRollbackLog(rollbackLogId, 'completed')

      this.successCount++
      console.log(`照片 ${photo.id} 回滚成功`)

    } catch (error) {
      console.error(`照片 ${photo.id} 回滚失败:`, error)
      
      // 更新回滚日志
      await this.updateRollbackLog(rollbackLogId, 'failed', error.message)

      this.errorCount++
      this.errors.push({
        photoId: photo.id,
        photoName: photo.name,
        error: error.message
      })
    } finally {
      this.processedCount++
    }
  }

  /**
   * 恢复到原始URL
   * @param {Object} photo 照片对象
   */
  async restoreToOriginalUrl(photo) {
    const { error } = await supabase
      .from('photos')
      .update({
        url: photo.original_url,
        storage_path: this.extractPathFromUrl(photo.original_url),
        storage_type: 'supabase',
        migration_status: 'rollback',
        migrated_at: null,
        original_url: null,
        file_id: null
      })
      .eq('id', photo.id)

    if (error) {
      throw new Error(`恢复原始URL失败: ${error.message}`)
    }
  }

  /**
   * 重新上传照片到目标存储
   * @param {Object} photo 照片对象
   * @param {string} toStorage 目标存储
   */
  async reuploadPhoto(photo, toStorage) {
    // 从当前存储下载文件
    const fileBlob = await this.downloadFromCurrentStorage(photo)
    
    // 创建File对象
    const file = new File([fileBlob], photo.name, { type: photo.type })

    // 上传到目标存储
    const uploadResult = await storageManager.upload(file, {
      petId: photo.pet_id,
      strategy: toStorage
    })

    // 更新照片记录
    await this.updatePhotoRecord(photo.id, uploadResult, toStorage)
  }

  /**
   * 从当前存储下载文件
   * @param {Object} photo 照片对象
   * @returns {Blob} 文件数据
   */
  async downloadFromCurrentStorage(photo) {
    if (photo.storage_type === 'supabase') {
      const { data, error } = await supabase.storage
        .from('pet-media')
        .download(photo.storage_path)

      if (error) {
        throw new Error(`从Supabase下载文件失败: ${error.message}`)
      }

      return data
    } else {
      // 对于其他存储类型，通过URL下载
      const response = await fetch(photo.url)
      if (!response.ok) {
        throw new Error(`下载文件失败: ${response.statusText}`)
      }
      return await response.blob()
    }
  }

  /**
   * 删除源存储中的文件
   * @param {Object} photo 照片对象
   */
  async deleteFromSourceStorage(photo) {
    try {
      await storageManager.delete(photo.storage_path, photo.storage_type)
    } catch (error) {
      console.warn(`删除源文件失败: ${error.message}`)
      // 不抛出错误，因为回滚的主要目的是恢复数据
    }
  }

  /**
   * 更新照片记录
   * @param {string} photoId 照片ID
   * @param {Object} uploadResult 上传结果
   * @param {string} toStorage 目标存储
   */
  async updatePhotoRecord(photoId, uploadResult, toStorage) {
    const { error } = await supabase
      .from('photos')
      .update({
        url: uploadResult.url,
        storage_path: uploadResult.path,
        storage_type: toStorage,
        file_id: uploadResult.fileId,
        migration_status: 'rollback',
        migrated_at: null,
        original_url: null
      })
      .eq('id', photoId)

    if (error) {
      throw new Error(`更新照片记录失败: ${error.message}`)
    }
  }

  /**
   * 创建回滚日志
   * @param {Object} photo 照片对象
   * @param {string} toStorage 目标存储
   * @returns {string} 日志ID
   */
  async createRollbackLog(photo, toStorage) {
    const { data, error } = await supabase
      .from('photo_migration_logs')
      .insert({
        photo_id: photo.id,
        from_storage: photo.storage_type,
        to_storage: toStorage,
        status: 'pending'
      })
      .select()

    if (error) {
      console.error('创建回滚日志失败:', error)
      return null
    }

    return data[0]?.id
  }

  /**
   * 更新回滚日志
   * @param {string} logId 日志ID
   * @param {string} status 状态
   * @param {string} errorMessage 错误信息
   */
  async updateRollbackLog(logId, status, errorMessage = null) {
    if (!logId) return

    const updateData = {
      status,
      completed_at: new Date().toISOString()
    }

    if (errorMessage) {
      updateData.error_message = errorMessage
    }

    const { error } = await supabase
      .from('photo_migration_logs')
      .update(updateData)
      .eq('id', logId)

    if (error) {
      console.error('更新回滚日志失败:', error)
    }
  }

  /**
   * 批量回滚到Supabase
   * @param {Array} photoIds 照片ID数组
   */
  async batchRollbackToSupabase(photoIds = []) {
    if (photoIds.length === 0) {
      throw new Error('请选择要回滚的照片')
    }

    const { error } = await supabase
      .from('photos')
      .update({
        migration_status: 'pending',
        migrated_at: null
      })
      .in('id', photoIds)
      .eq('storage_type', '123pan')

    if (error) {
      throw new Error(`批量回滚失败: ${error.message}`)
    }

    return photoIds.length
  }

  /**
   * 从URL提取路径
   * @param {string} url URL
   * @returns {string} 路径
   */
  extractPathFromUrl(url) {
    try {
      const urlObj = new URL(url)
      return urlObj.pathname.replace('/storage/v1/object/public/pet-media/', '')
    } catch (error) {
      return url
    }
  }

  /**
   * 重置计数器
   */
  resetCounters() {
    this.processedCount = 0
    this.successCount = 0
    this.errorCount = 0
    this.errors = []
  }

  /**
   * 延迟函数
   * @param {number} ms 毫秒
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * 获取回滚统计信息
   */
  async getRollbackStats() {
    const { data, error } = await supabase
      .from('photos')
      .select('storage_type, migration_status')

    if (error) {
      throw new Error(`获取回滚统计失败: ${error.message}`)
    }

    const stats = {
      canRollback: data.filter(p => 
        p.storage_type === '123pan' && p.migration_status === 'completed'
      ).length,
      rolledBack: data.filter(p => p.migration_status === 'rollback').length
    }

    return stats
  }
}

// 创建全局实例
export const rollbackManager = new RollbackManager()

export default RollbackManager
