/**
 * 数据一致性检查和修复工具
 * 用于检查和修复存储路径记录与实际存储状态的不一致问题
 */

import { supabase } from '@/utils/supabase.js'
import { CloudPan123Client } from './CloudPan123Client.js'
import { globalSettings } from '@/utils/settings.js'

export class DataConsistencyChecker {
  constructor() {
    this.isRunning = false
    this.onProgress = null
    this.onComplete = null
    this.onError = null
    this.results = {
      totalChecked: 0,
      inconsistentRecords: [],
      fixedRecords: [],
      errors: []
    }
  }

  /**
   * 开始数据一致性检查
   * @param {Object} options 检查选项
   */
  async startCheck(options = {}) {
    if (this.isRunning) {
      throw new Error('检查正在进行中，请等待完成')
    }

    this.isRunning = true
    this.results = {
      totalChecked: 0,
      inconsistentRecords: [],
      fixedRecords: [],
      errors: []
    }

    try {
      console.log('开始数据一致性检查...')

      // 1. 获取所有照片记录
      const photos = await this.getAllPhotos()
      console.log(`找到 ${photos.length} 条照片记录`)

      // 2. 检查每条记录
      for (let i = 0; i < photos.length; i++) {
        const photo = photos[i]
        
        try {
          await this.checkPhotoConsistency(photo)
          this.results.totalChecked++
          
          // 报告进度
          this.onProgress?.({
            current: i + 1,
            total: photos.length,
            progress: ((i + 1) / photos.length) * 100,
            currentPhoto: photo.name
          })

          // 添加延迟避免API限流
          if (i % 10 === 0) {
            await this.delay(1000)
          }
        } catch (error) {
          console.error(`检查照片 ${photo.id} 失败:`, error)
          this.results.errors.push({
            photoId: photo.id,
            photoName: photo.name,
            error: error.message
          })
        }
      }

      console.log('数据一致性检查完成')
      this.onComplete?.(this.results)
      
      return this.results
    } catch (error) {
      console.error('数据一致性检查失败:', error)
      this.onError?.(error)
      throw error
    } finally {
      this.isRunning = false
    }
  }

  /**
   * 检查单张照片的一致性
   * @param {Object} photo 照片记录
   */
  async checkPhotoConsistency(photo) {
    const issues = []

    // 检查存储类型标识（统一使用123云盘）
    if (photo.storage_type !== '123pan') {
      // 如果不是123云盘存储，标记为需要迁移
      issues.push({
        type: 'storage_type_outdated',
        description: '文件存储类型需要更新为123云盘',
        suggestedFix: '123pan'
      })
    } else {
      // 检查文件是否真的在123云盘上
      const existsIn123Pan = await this.checkFileExistsIn123Pan(photo)

      if (!existsIn123Pan) {
        issues.push({
          type: 'file_missing',
          description: '文件在123云盘上不存在',
          suggestedFix: 'reupload'
        })
      }
    }

    // 检查存储路径
    if (photo.storage_type === '123pan' && photo.file_id) {
      const correctPath = await this.getCorrect123PanPath(photo.file_id)
      if (correctPath && correctPath !== photo.storage_path) {
        issues.push({
          type: 'path_mismatch',
          description: '存储路径不正确',
          currentPath: photo.storage_path,
          suggestedPath: correctPath
        })
      }
    }

    // 如果发现问题，记录并尝试修复
    if (issues.length > 0) {
      const inconsistentRecord = {
        photoId: photo.id,
        photoName: photo.name,
        currentStorageType: photo.storage_type,
        currentPath: photo.storage_path,
        issues: issues
      }

      this.results.inconsistentRecords.push(inconsistentRecord)

      // 自动修复（如果启用）
      if (options.autoFix) {
        await this.fixPhotoRecord(photo, issues)
      }
    }
  }

  /**
   * 修复照片记录
   * @param {Object} photo 照片记录
   * @param {Array} issues 发现的问题
   */
  async fixPhotoRecord(photo, issues) {
    const updates = {}

    for (const issue of issues) {
      switch (issue.type) {
        case 'storage_type_mismatch':
          updates.storage_type = issue.suggestedFix
          break
        case 'path_mismatch':
          updates.storage_path = issue.suggestedPath
          break
      }
    }

    if (Object.keys(updates).length > 0) {
      try {
        const { error } = await supabase
          .from('photos')
          .update(updates)
          .eq('id', photo.id)

        if (error) {
          throw error
        }

        this.results.fixedRecords.push({
          photoId: photo.id,
          photoName: photo.name,
          updates: updates
        })

        console.log(`已修复照片记录 ${photo.id}:`, updates)
      } catch (error) {
        console.error(`修复照片记录 ${photo.id} 失败:`, error)
        this.results.errors.push({
          photoId: photo.id,
          photoName: photo.name,
          error: `修复失败: ${error.message}`
        })
      }
    }
  }

  /**
   * 检查文件是否存在于123云盘
   * @param {Object} photo 照片记录
   */
  async checkFileExistsIn123Pan(photo) {
    try {
      if (!photo.file_id) return false

      const config = globalSettings.storage?.cloudPan123
      if (!config?.clientId || !config?.clientSecret) {
        return false
      }

      const client = new CloudPan123Client(config)
      
      // 尝试获取文件信息
      const fileInfo = await client.getFileInfo(photo.file_id)
      return !!fileInfo
    } catch (error) {
      console.warn(`检查123云盘文件存在性失败:`, error)
      return false
    }
  }

  /**
   * 检查文件是否存在于Supabase
   * @param {Object} photo 照片记录
   */
  async checkFileExistsInSupabase(photo) {
    try {
      if (!photo.storage_path) return false

      const { data, error } = await supabase.storage
        .from('pet-media')
        .list(photo.storage_path.split('/').slice(0, -1).join('/'), {
          search: photo.storage_path.split('/').pop()
        })

      if (error) {
        console.warn('检查Supabase文件存在性失败:', error)
        return false
      }

      return data && data.length > 0
    } catch (error) {
      console.warn('检查Supabase文件存在性失败:', error)
      return false
    }
  }

  /**
   * 获取123云盘文件的正确路径
   * @param {string} fileId 文件ID
   */
  async getCorrect123PanPath(fileId) {
    try {
      const config = globalSettings.storage?.cloudPan123
      if (!config?.clientId || !config?.clientSecret) {
        return null
      }

      const client = new CloudPan123Client(config)
      const fileInfo = await client.getFileInfo(fileId)
      
      return fileInfo?.path || null
    } catch (error) {
      console.warn('获取123云盘文件路径失败:', error)
      return null
    }
  }

  /**
   * 获取所有照片记录
   */
  async getAllPhotos() {
    const { data, error } = await supabase
      .from('photos')
      .select('*')
      .order('created_at', { ascending: false })

    if (error) {
      throw new Error(`获取照片记录失败: ${error.message}`)
    }

    return data || []
  }

  /**
   * 停止检查
   */
  stop() {
    this.isRunning = false
  }

  /**
   * 延迟函数
   * @param {number} ms 延迟毫秒数
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * 获取检查结果
   */
  getResults() {
    return this.results
  }

  /**
   * 重置结果
   */
  reset() {
    this.results = {
      totalChecked: 0,
      inconsistentRecords: [],
      fixedRecords: [],
      errors: []
    }
  }
}

// 创建单例实例
export const dataConsistencyChecker = new DataConsistencyChecker()
