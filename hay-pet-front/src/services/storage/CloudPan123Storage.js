/**
 * 123云盘存储策略实现
 * 支持图床功能
 */

import StorageStrategy from './StorageStrategy.js'
import CloudPan123Client from './CloudPan123Client.js'
import { CloudPan123ImageBed } from './CloudPan123ImageBed.js'

export class CloudPan123Storage extends StorageStrategy {
  constructor(config) {
    super(config)
    this.name = '123pan'

    console.log('创建CloudPan123Storage实例，配置:', config)

    // 确保配置对象存在
    const safeConfig = config || {}
    this.client = new CloudPan123Client(safeConfig)

    // 初始化图床功能
    this.imageBed = new CloudPan123ImageBed(safeConfig)

    // 默认配置
    this.defaultConfig = {
      basePath: '', // 文件夹ID，默认为空
      maxFileSize: 50 * 1024 * 1024, // 50MB
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp'],
      retryTimes: 3, // 减少重试次数，快速失败
      retryDelay: 1000, // 减少重试延迟
      useImageBed: true, // 默认启用图床功能
      ...safeConfig
    }

    console.log('最终配置:', this.defaultConfig)
  }

  /**
   * 验证配置
   */
  validateConfig() {
    try {
      this.client.validateConfig()
      return true
    } catch (error) {
      console.error('123云盘配置验证失败:', error.message)
      return false
    }
  }

  /**
   * 测试连接
   */
  async testConnection() {
    try {
      console.log('CloudPan123Storage.testConnection() - 开始测试连接')
      const result = await this.client.testConnection()
      console.log('CloudPan123Storage.testConnection() - 测试结果:', result)

      return {
        success: result.success,
        message: result.success ? '连接成功' : result.error,
        provider: '123云盘'
      }
    } catch (error) {
      console.error('CloudPan123Storage.testConnection() - 测试出错:', error)
      return {
        success: false,
        message: `连接失败: ${error.message || '未知错误'}`,
        provider: '123云盘'
      }
    }
  }

  /**
   * 上传文件 - 支持图床模式
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   */
  async upload(file, options = {}) {
    // 验证文件
    if (!this.validateFileType(file, this.defaultConfig.allowedTypes)) {
      throw new Error(`不支持的文件类型: ${file.type}`)
    }

    if (!this.validateFileSize(file, this.defaultConfig.maxFileSize)) {
      throw new Error(`文件过大，最大支持 ${this.formatFileSize(this.defaultConfig.maxFileSize)}`)
    }

    // 检查是否启用图床模式且为图片文件
    const useImageBed = options.useImageBed !== false && this.defaultConfig.useImageBed !== false
    if (useImageBed && this.imageBed.isImageFile(file)) {
      console.log('使用图床模式上传图片:', file.name)
      try {
        return await this.uploadAsImageBed(file, options)
      } catch (error) {
        console.warn('图床模式上传失败，回退到普通模式:', error.message)
        // 图床模式失败时回退到普通上传
        return await this.normalUpload(file, options)
      }
    }

    // 普通上传流程
    return await this.normalUpload(file, options)
  }

  /**
   * 图床上传流程
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   */
  async uploadAsImageBed(file, options = {}) {
    console.log('开始图床模式上传:', file.name)

    try {
      const result = await this.imageBed.uploadAsImageBed(file, options)

      // 检查是否为重复文件
      if (result.duplicate) {
        console.log('图床模式检测到重复文件，跳过上传')
      }

      return {
        url: result.imageUrl || result.downloadUrl, // 优先使用图床直链
        path: result.filePath,
        size: file.size,
        type: file.type,
        storage_type: this.name,
        fileId: result.fileId,
        isImageBed: result.isImageBed,
        directLinkEnabled: result.directLinkEnabled,
        duplicate: result.duplicate || false, // 传递重复文件标识
        reused: result.reused || false,
        uploadTime: result.uploadTime || new Date().toISOString()
      }
    } catch (error) {
      console.warn('图床上传失败，回退到普通上传:', error.message)
      // 图床上传失败时回退到普通上传
      return await this.normalUpload(file, options)
    }
  }

  /**
   * 普通上传流程
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   */
  async normalUpload(file, options = {}) {
    // 生成文件路径（用于显示和记录）
    const path = this.generatePath(file, {
      ...options,
      prefix: this.defaultConfig.basePath
    })

    // 准备上传选项，包含正确的parentFileID
    const uploadOptions = {
      ...options,
      // 将basePath转换为parentFileID（数字）
      parentFileID: this.getParentFileID()
    }

    console.log('普通上传文件配置:', {
      fileName: file.name,
      path: path,
      parentFileID: uploadOptions.parentFileID,
      basePath: this.defaultConfig.basePath
    })

    try {
      // 执行上传，支持重试
      const result = await this.retryOperation(
        () => this.client.uploadFile(file, path, uploadOptions),
        this.defaultConfig.retryTimes,
        this.defaultConfig.retryDelay
      )

      return {
        url: result.downloadUrl,
        path: result.filePath,
        size: file.size,
        type: file.type,
        storage_type: this.name,
        fileId: result.fileId,
        isImageBed: false,
        uploadTime: new Date().toISOString()
      }
    } catch (error) {
      console.error('123云盘上传失败:', error)
      throw new Error(`上传失败: ${error.message}`)
    }
  }

  /**
   * 删除文件
   * @param {string} path 文件路径
   */
  async delete(path) {
    try {
      const result = await this.retryOperation(
        () => this.client.deleteFile(path),
        this.defaultConfig.retryTimes,
        this.defaultConfig.retryDelay
      )

      return {
        success: true,
        path,
        storage_type: this.name,
        deleteTime: new Date().toISOString()
      }
    } catch (error) {
      console.error('123云盘删除失败:', error)
      throw new Error(`删除失败: ${error.message}`)
    }
  }

  /**
   * 获取文件URL
   * @param {string} path 文件路径
   */
  async getUrl(path) {
    try {
      const url = await this.client.getDownloadUrl(path)
      return url
    } catch (error) {
      console.error('获取文件URL失败:', error)
      throw new Error(`获取URL失败: ${error.message}`)
    }
  }

  /**
   * 列出文件
   * @param {string} prefix 路径前缀
   * @param {Object} options 查询选项
   */
  async list(prefix = '', options = {}) {
    try {
      const fullPrefix = `${this.defaultConfig.basePath}/${prefix}`.replace(/\/+/g, '/')
      const result = await this.client.listFiles(fullPrefix, options)
      
      return {
        files: result.files || result.data || [],
        total: result.total || 0,
        hasMore: result.hasMore || false,
        nextOffset: result.nextOffset || 0
      }
    } catch (error) {
      console.error('列出文件失败:', error)
      throw new Error(`列出文件失败: ${error.message}`)
    }
  }

  /**
   * 获取文件信息
   * @param {string} path 文件路径
   */
  async getFileInfo(path) {
    try {
      const info = await this.client.getFileInfo(path)
      return {
        path: info.path,
        size: info.size,
        type: info.type || info.mimeType,
        createTime: info.createTime || info.createdAt,
        updateTime: info.updateTime || info.updatedAt,
        storage_type: this.name
      }
    } catch (error) {
      console.error('获取文件信息失败:', error)
      throw new Error(`获取文件信息失败: ${error.message}`)
    }
  }

  /**
   * 创建目录
   * @param {string} path 目录路径
   */
  async createDirectory(path) {
    try {
      const fullPath = `${this.defaultConfig.basePath}/${path}`.replace(/\/+/g, '/')
      const result = await this.client.createDirectory(fullPath)
      return result
    } catch (error) {
      console.error('创建目录失败:', error)
      throw new Error(`创建目录失败: ${error.message}`)
    }
  }

  /**
   * 重试操作
   * @param {Function} operation 要执行的操作
   * @param {number} maxRetries 最大重试次数
   * @param {number} delay 重试延迟
   */
  async retryOperation(operation, maxRetries = 3, delay = 1000) {
    let lastError
    
    for (let i = 0; i <= maxRetries; i++) {
      try {
        return await operation()
      } catch (error) {
        lastError = error
        
        // 如果是最后一次尝试，直接抛出错误
        if (i === maxRetries) {
          throw error
        }
        
        // 某些错误不需要重试
        if (this.shouldNotRetry(error)) {
          throw error
        }
        
        // 等待后重试
        await this.sleep(delay * Math.pow(2, i)) // 指数退避
      }
    }
    
    throw lastError
  }

  /**
   * 判断是否不应该重试
   * @param {Error} error 错误对象
   */
  shouldNotRetry(error) {
    const noRetryMessages = [
      '认证失败',
      '权限不足',
      '文件过大',
      '不支持的文件类型'
    ]

    // 频率限制错误应该重试，所以不包含在noRetryMessages中
    return noRetryMessages.some(msg => error.message.includes(msg))
  }

  /**
   * 睡眠函数
   * @param {number} ms 毫秒数
   */
  sleep(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * 生成文件路径（重写父类方法）
   * @param {File} file 文件对象
   * @param {Object} options 选项
   */
  generatePath(file, options = {}) {
    const { petId, prefix = '', customPath } = options
    
    // 如果提供了自定义路径，直接使用
    if (customPath) {
      return customPath
    }
    
    const timestamp = Date.now()
    const randomStr = Math.random().toString(36).substr(2, 9)
    const ext = file.name.split('.').pop()
    const fileName = `${timestamp}_${randomStr}.${ext}`
    
    let path = prefix || this.defaultConfig.basePath
    
    if (petId) {
      path += `/pets/${petId}`
    }
    
    // 按年月分目录
    const now = new Date()
    const year = now.getFullYear()
    const month = String(now.getMonth() + 1).padStart(2, '0')
    path += `/${year}/${month}`
    
    path += `/${fileName}`

    return path.replace(/\/+/g, '/') // 清理多余的斜杠
  }

  /**
   * 获取父文件夹ID
   * @returns {number} 父文件夹ID
   */
  getParentFileID() {
    const basePath = this.defaultConfig.basePath

    // 如果basePath为空或未设置，使用根目录（ID为0）
    if (!basePath || basePath === '' || basePath === '/') {
      console.log('使用根目录，parentFileID: 0')
      return 0
    }

    // 如果basePath是数字字符串，转换为数字
    const parentFileID = parseInt(basePath, 10)
    if (!isNaN(parentFileID) && parentFileID > 0) {
      console.log('使用配置的文件夹ID，parentFileID:', parentFileID)
      return parentFileID
    }

    // 如果basePath不是有效的数字，警告并使用根目录
    console.warn('basePath不是有效的文件夹ID:', basePath, '使用根目录')
    return 0
  }

  /**
   * 启用图床功能
   * @param {boolean} enabled 是否启用
   */
  setImageBedEnabled(enabled) {
    this.defaultConfig.useImageBed = enabled
    console.log('图床功能已', enabled ? '启用' : '禁用')
  }

  /**
   * 检查图床功能是否启用
   * @returns {boolean} 是否启用
   */
  isImageBedEnabled() {
    return this.defaultConfig.useImageBed
  }

  /**
   * 启用直链空间
   * @param {string|number} folderId 文件夹ID
   * @returns {Promise<Object>} 启用结果
   */
  async enableDirectLink(folderId) {
    return await this.imageBed.enableDirectLink(folderId)
  }

  /**
   * 禁用直链空间
   * @param {string|number} folderId 文件夹ID
   * @returns {Promise<Object>} 禁用结果
   */
  async disableDirectLink(folderId) {
    return await this.imageBed.disableDirectLink(folderId)
  }

  /**
   * 获取图片直链URL
   * @param {string|number} fileId 文件ID
   * @returns {Promise<string>} 直链URL
   */
  async getImageDirectUrl(fileId) {
    return await this.imageBed.getImageDirectUrl(fileId)
  }

  /**
   * 批量启用图床功能
   * @param {Array} fileIds 文件ID数组
   * @returns {Promise<Array>} 处理结果
   */
  async batchEnableImageBed(fileIds) {
    return await this.imageBed.batchEnableImageBed(fileIds)
  }

  /**
   * 清除图床缓存
   */
  clearImageBedCache() {
    this.imageBed.clearCache()
  }

  /**
   * 获取图床缓存统计
   * @returns {Object} 缓存统计信息
   */
  getImageBedCacheStats() {
    return this.imageBed.getCacheStats()
  }

  /**
   * 批量转换为图床
   * @param {Array} fileIds 文件ID数组
   * @param {Object} options 批量处理选项
   * @returns {Promise<Object>} 批量处理结果
   */
  async batchConvertToImageBed(fileIds, options = {}) {
    if (!this.isImageBedEnabled()) {
      throw new Error('图床功能未启用')
    }

    return await this.imageBed.batchEnableImageBed(fileIds, options)
  }

  /**
   * 获取存储性能统计
   * @returns {Object} 性能统计信息
   */
  getPerformanceStats() {
    const imageBedStats = this.imageBed.getCacheStats()

    return {
      imageBed: imageBedStats,
      storage: {
        name: this.name,
        config: {
          useImageBed: this.defaultConfig.useImageBed,
          maxFileSize: this.defaultConfig.maxFileSize,
          retryTimes: this.defaultConfig.retryTimes,
          retryDelay: this.defaultConfig.retryDelay
        }
      }
    }
  }

  /**
   * 重置性能统计
   */
  resetPerformanceStats() {
    this.imageBed.resetStats()
  }

  /**
   * 销毁存储实例
   */
  destroy() {
    if (this.imageBed && typeof this.imageBed.destroy === 'function') {
      this.imageBed.destroy()
    }
    console.log('CloudPan123Storage实例已销毁')
  }
}

export default CloudPan123Storage
