/**
 * 123云盘存储策略实现
 */

import StorageStrategy from './StorageStrategy.js'
import CloudPan123Client from './CloudPan123Client.js'

export class CloudPan123Storage extends StorageStrategy {
  constructor(config) {
    super(config)
    this.name = '123pan'

    console.log('创建CloudPan123Storage实例，配置:', config)

    // 确保配置对象存在
    const safeConfig = config || {}
    this.client = new CloudPan123Client(safeConfig)

    // 默认配置
    this.defaultConfig = {
      basePath: '', // 文件夹ID，默认为空
      maxFileSize: 50 * 1024 * 1024, // 50MB
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp'],
      retryTimes: 3,
      retryDelay: 1000,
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
   * 上传文件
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

    // 生成文件路径
    const path = this.generatePath(file, {
      ...options,
      prefix: this.defaultConfig.basePath
    })

    try {
      // 执行上传，支持重试
      const result = await this.retryOperation(
        () => this.client.uploadFile(file, path, options),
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
}

export default CloudPan123Storage
