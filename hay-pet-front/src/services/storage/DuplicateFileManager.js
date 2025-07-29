/**
 * 重复文件管理器
 * 用于识别、清理重复文件和迁移目录结构
 */

import { supabase } from '@/utils/supabase.js'
import { CloudPan123Client } from './CloudPan123Client.js'
import { globalSettings } from '@/utils/settings.js'

export class DuplicateFileManager {
  constructor() {
    this.isRunning = false
    this.onProgress = null
    this.onComplete = null
    this.onError = null
    this.results = {
      totalFiles: 0,
      duplicateGroups: [],
      cleanedFiles: [],
      migratedFiles: [],
      errors: []
    }
  }

  /**
   * 开始重复文件检测和清理
   * @param {Object} options 选项
   */
  async startCleanup(options = {}) {
    if (this.isRunning) {
      throw new Error('清理正在进行中，请等待完成')
    }

    this.isRunning = true
    this.resetResults()

    try {
      console.log('开始重复文件检测和清理...')

      // 1. 获取123云盘文件列表
      const files = await this.get123PanFiles()
      this.results.totalFiles = files.length
      console.log(`找到 ${files.length} 个文件`)

      // 2. 检测重复文件
      const duplicateGroups = await this.detectDuplicates(files)
      this.results.duplicateGroups = duplicateGroups
      console.log(`发现 ${duplicateGroups.length} 组重复文件`)

      // 3. 清理重复文件（如果启用）
      if (options.cleanDuplicates && duplicateGroups.length > 0) {
        await this.cleanDuplicateFiles(duplicateGroups)
      }

      // 4. 迁移根目录文件（如果启用）
      if (options.migrateRootFiles) {
        await this.migrateRootFiles(files, options.targetFolderId)
      }

      console.log('重复文件清理完成')
      this.onComplete?.(this.results)
      
      return this.results
    } catch (error) {
      console.error('重复文件清理失败:', error)
      this.onError?.(error)
      throw error
    } finally {
      this.isRunning = false
    }
  }

  /**
   * 获取123云盘文件列表
   */
  async get123PanFiles() {
    const config = globalSettings.storage?.cloudPan123
    if (!config?.clientId || !config?.clientSecret) {
      throw new Error('123云盘配置不完整')
    }

    const client = new CloudPan123Client(config)
    const files = []

    // 获取根目录文件
    const rootFiles = await this.getFilesInDirectory(client, 0)
    files.push(...rootFiles)

    // 获取指定文件夹中的文件
    if (config.basePath) {
      const folderFiles = await this.getFilesInDirectory(client, config.basePath)
      files.push(...folderFiles)
    }

    return files
  }

  /**
   * 获取指定目录中的文件
   * @param {CloudPan123Client} client 客户端
   * @param {number} parentFileID 父目录ID
   */
  async getFilesInDirectory(client, parentFileID) {
    try {
      const result = await client.listFiles('/', { 
        parentFileID, 
        limit: 1000 
      })

      if (result?.data?.fileList) {
        return result.data.fileList.filter(item => 
          item.type === 0 && // 只要文件，不要文件夹
          this.isImageFile(item.fileName)
        ).map(file => ({
          ...file,
          parentFileID
        }))
      }

      return []
    } catch (error) {
      console.warn(`获取目录 ${parentFileID} 文件失败:`, error)
      return []
    }
  }

  /**
   * 检测重复文件
   * @param {Array} files 文件列表
   */
  async detectDuplicates(files) {
    const duplicateGroups = []
    const filesByMD5 = new Map()

    // 按MD5分组
    files.forEach(file => {
      if (file.etag) { // etag就是MD5
        if (!filesByMD5.has(file.etag)) {
          filesByMD5.set(file.etag, [])
        }
        filesByMD5.get(file.etag).push(file)
      }
    })

    // 找出重复的组
    filesByMD5.forEach((group, md5) => {
      if (group.length > 1) {
        duplicateGroups.push({
          md5,
          files: group,
          totalSize: group.reduce((sum, file) => sum + file.size, 0),
          duplicateCount: group.length - 1 // 保留一个，其余为重复
        })
      }
    })

    // 按重复数量排序
    duplicateGroups.sort((a, b) => b.duplicateCount - a.duplicateCount)

    return duplicateGroups
  }

  /**
   * 清理重复文件
   * @param {Array} duplicateGroups 重复文件组
   */
  async cleanDuplicateFiles(duplicateGroups) {
    const config = globalSettings.storage?.cloudPan123
    const client = new CloudPan123Client(config)

    for (let i = 0; i < duplicateGroups.length; i++) {
      const group = duplicateGroups[i]
      
      try {
        // 保留最新的文件，删除其他重复文件
        const sortedFiles = group.files.sort((a, b) => 
          new Date(b.createTime) - new Date(a.createTime)
        )
        
        const keepFile = sortedFiles[0] // 保留最新的
        const deleteFiles = sortedFiles.slice(1) // 删除其余的

        for (const file of deleteFiles) {
          try {
            await client.deleteFile(file.fileID)
            this.results.cleanedFiles.push({
              fileName: file.fileName,
              fileID: file.fileID,
              size: file.size,
              reason: 'duplicate'
            })
            console.log(`已删除重复文件: ${file.fileName}`)
          } catch (error) {
            console.error(`删除文件 ${file.fileName} 失败:`, error)
            this.results.errors.push({
              fileName: file.fileName,
              fileID: file.fileID,
              error: error.message,
              operation: 'delete'
            })
          }
        }

        // 报告进度
        this.onProgress?.({
          operation: 'cleaning',
          current: i + 1,
          total: duplicateGroups.length,
          progress: ((i + 1) / duplicateGroups.length) * 100,
          currentGroup: group
        })

        // 添加延迟避免API限流
        await this.delay(1000)
      } catch (error) {
        console.error(`处理重复文件组失败:`, error)
        this.results.errors.push({
          md5: group.md5,
          error: error.message,
          operation: 'group_processing'
        })
      }
    }
  }

  /**
   * 迁移根目录文件到指定文件夹
   * @param {Array} files 文件列表
   * @param {number} targetFolderId 目标文件夹ID
   */
  async migrateRootFiles(files, targetFolderId) {
    if (!targetFolderId) {
      console.log('未指定目标文件夹，跳过迁移')
      return
    }

    const config = globalSettings.storage?.cloudPan123
    const client = new CloudPan123Client(config)

    // 找出根目录中的文件
    const rootFiles = files.filter(file => file.parentFileID === 0)
    
    if (rootFiles.length === 0) {
      console.log('根目录中没有文件需要迁移')
      return
    }

    console.log(`开始迁移 ${rootFiles.length} 个根目录文件到文件夹 ${targetFolderId}`)

    for (let i = 0; i < rootFiles.length; i++) {
      const file = rootFiles[i]
      
      try {
        // 移动文件到目标文件夹
        await client.moveFile(file.fileID, targetFolderId)
        
        this.results.migratedFiles.push({
          fileName: file.fileName,
          fileID: file.fileID,
          fromParent: 0,
          toParent: targetFolderId
        })

        console.log(`已迁移文件: ${file.fileName}`)

        // 报告进度
        this.onProgress?.({
          operation: 'migrating',
          current: i + 1,
          total: rootFiles.length,
          progress: ((i + 1) / rootFiles.length) * 100,
          currentFile: file
        })

        // 添加延迟避免API限流
        await this.delay(500)
      } catch (error) {
        console.error(`迁移文件 ${file.fileName} 失败:`, error)
        this.results.errors.push({
          fileName: file.fileName,
          fileID: file.fileID,
          error: error.message,
          operation: 'migrate'
        })
      }
    }
  }

  /**
   * 检查是否为图片文件
   * @param {string} fileName 文件名
   */
  isImageFile(fileName) {
    const imageExts = ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp']
    const ext = fileName.toLowerCase().substring(fileName.lastIndexOf('.'))
    return imageExts.includes(ext)
  }

  /**
   * 停止清理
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
   * 重置结果
   */
  resetResults() {
    this.results = {
      totalFiles: 0,
      duplicateGroups: [],
      cleanedFiles: [],
      migratedFiles: [],
      errors: []
    }
  }

  /**
   * 获取结果
   */
  getResults() {
    return this.results
  }

  /**
   * 计算可节省的空间
   */
  calculateSpaceSavings() {
    const duplicateSize = this.results.duplicateGroups.reduce((total, group) => {
      return total + (group.files.length - 1) * group.files[0].size
    }, 0)

    return duplicateSize
  }

  /**
   * 获取统计信息
   */
  getStatistics() {
    return {
      totalFiles: this.results.totalFiles,
      duplicateGroups: this.results.duplicateGroups.length,
      totalDuplicates: this.results.duplicateGroups.reduce((sum, group) => sum + group.duplicateCount, 0),
      spaceSavings: this.calculateSpaceSavings(),
      cleanedFiles: this.results.cleanedFiles.length,
      migratedFiles: this.results.migratedFiles.length,
      errors: this.results.errors.length
    }
  }
}

// 创建单例实例
export const duplicateFileManager = new DuplicateFileManager()
