/**
 * 缤纷云S3存储服务封装
 * 基于BinfenS3Client实现，提供统一的存储接口
 */

import { BinfenS3Client } from './BinfenS3Client.js'
import { StorageStrategy } from './StorageStrategy.js'

export class BinfenCloudS3Storage extends StorageStrategy {
  constructor(config) {
    super(config)
    this.name = 'binfen'
    this.client = null
    this.initClient()
  }

  /**
   * 初始化客户端
   */
  initClient() {
    if (!this.config.accessKeyId || !this.config.secretAccessKey || !this.config.endpoint || !this.config.bucket) {
      throw new Error('缤纷云S3配置不完整，请先在存储设置中配置Access Key ID、Secret Access Key、Endpoint和Bucket')
    }

    this.client = new BinfenS3Client({
      accessKeyId: this.config.accessKeyId,
      secretAccessKey: this.config.secretAccessKey,
      endpoint: this.config.endpoint,
      region: this.config.region || 'us-east-1'
    })
  }

  /**
   * 测试连接
   */
  async testConnection() {
    try {
      if (!this.client) {
        this.initClient()
      }

      // 测试连接
      const connectionResult = await this.client.testConnection()
      if (!connectionResult.success) {
        return connectionResult
      }

      // 测试存储桶访问
      const bucketResult = await this.client.getBucketInfo(this.config.bucket)
      if (!bucketResult.success) {
        return {
          success: false,
          message: `存储桶 ${this.config.bucket} 不可访问: ${bucketResult.error}`
        }
      }

      return {
        success: true,
        message: `缤纷云S3连接成功，存储桶 ${this.config.bucket} 可访问`
      }
    } catch (error) {
      console.error('缤纷云S3连接测试失败:', error)
      return {
        success: false,
        message: `连接失败: ${error.message}`
      }
    }
  }

  /**
   * 创建目录
   * 在S3中，目录是通过创建以"/"结尾的空对象来实现的
   * @param {string} path 目录路径
   */
  async createDirectory(path) {
    try {
      if (!this.client) {
        this.initClient()
      }

      // 确保路径以"/"结尾
      const directoryPath = path.endsWith('/') ? path : `${path}/`
      
      console.log(`创建缤纷云S3目录: ${directoryPath}`)
      
      // 在S3中创建一个空对象来表示目录
      const result = await this.client.uploadFile(
        this.config.bucket,
        directoryPath,
        new Uint8Array(0) // 空内容
      )

      if (result.success) {
        console.log(`缤纷云S3目录创建成功: ${directoryPath}`)
        return {
          success: true,
          message: `目录创建成功: ${directoryPath}`,
          path: directoryPath
        }
      } else {
        console.error(`缤纷云S3目录创建失败: ${directoryPath}`, result.error)
        return {
          success: false,
          message: `目录创建失败: ${result.error}`,
          path: directoryPath
        }
      }
    } catch (error) {
      console.error('创建缤纷云S3目录失败:', error)
      return {
        success: false,
        message: `创建目录失败: ${error.message}`,
        path: path
      }
    }
  }

  /**
   * 列出目录内容
   * @param {string} path 目录路径
   */
  async listDirectory(path = '') {
    try {
      if (!this.client) {
        this.initClient()
      }

      // 确保路径格式正确
      const prefix = path ? (path.endsWith('/') ? path : `${path}/`) : ''
      
      const result = await this.client.listObjects(this.config.bucket, prefix)
      
      if (result.success) {
        return {
          success: true,
          objects: result.objects,
          message: `获取到 ${result.objects.length} 个对象`
        }
      } else {
        return {
          success: false,
          message: `列出目录失败: ${result.error}`
        }
      }
    } catch (error) {
      console.error('列出缤纷云S3目录失败:', error)
      return {
        success: false,
        message: `列出目录失败: ${error.message}`
      }
    }
  }

  /**
   * 上传文件
   * @param {string} path 文件路径
   * @param {File|Blob|ArrayBuffer|string} file 文件内容
   */
  async uploadFile(path, file) {
    try {
      if (!this.client) {
        this.initClient()
      }

      console.log(`[BinfenCloudS3Storage] 开始上传文件到路径: ${path}`)
      const result = await this.client.uploadFile(this.config.bucket, path, file)

      if (result.success) {
        // 使用S3客户端返回的key作为真实存储路径
        const realPath = result.key || path
        console.log(`[BinfenCloudS3Storage] 文件上传成功，真实路径: ${realPath}`)

        return {
          success: true,
          message: `文件上传成功: ${realPath}`,
          path: realPath, // 返回真实的存储路径
          key: realPath,  // 兼容性字段
          etag: result.etag
        }
      } else {
        console.error(`[BinfenCloudS3Storage] 文件上传失败: ${result.error}`)
        return {
          success: false,
          message: `文件上传失败: ${result.error}`,
          path: path
        }
      }
    } catch (error) {
      console.error('[BinfenCloudS3Storage] 文件上传异常:', error)
      return {
        success: false,
        message: `文件上传失败: ${error.message}`,
        path: path
      }
    }
  }

  /**
   * 删除文件或目录
   * @param {string} path 文件或目录路径
   */
  async deleteObject(path) {
    try {
      if (!this.client) {
        this.initClient()
      }

      const result = await this.client.deleteObject(this.config.bucket, path)
      
      if (result.success) {
        return {
          success: true,
          message: `删除成功: ${path}`,
          path: path
        }
      } else {
        return {
          success: false,
          message: `删除失败: ${result.error}`,
          path: path
        }
      }
    } catch (error) {
      console.error('删除缤纷云S3对象失败:', error)
      return {
        success: false,
        message: `删除失败: ${error.message}`,
        path: path
      }
    }
  }

  /**
   * 获取文件下载链接
   * @param {string} path 文件路径
   */
  async getDownloadUrl(path) {
    try {
      if (!this.client) {
        this.initClient()
      }

      const result = await this.client.downloadFile(this.config.bucket, path)

      if (result.success) {
        return {
          success: true,
          downloadUrl: result.downloadUrl,
          message: `获取下载链接成功: ${path}`,
          path: path
        }
      } else {
        return {
          success: false,
          message: `获取下载链接失败: ${result.error}`,
          path: path
        }
      }
    } catch (error) {
      console.error('获取缤纷云S3下载链接失败:', error)
      return {
        success: false,
        message: `获取下载链接失败: ${error.message}`,
        path: path
      }
    }
  }

  /**
   * 读取文件内容
   * @param {string} path 文件路径
   */
  async downloadFile(path) {
    try {
      if (!this.client) {
        this.initClient()
      }

      console.log(`[BinfenCloudS3Storage] 开始读取文件内容: ${path}`)
      const result = await this.client.readFileContent(this.config.bucket, path)

      if (result.success) {
        console.log(`[BinfenCloudS3Storage] 文件内容读取成功: ${path}`)
        return {
          success: true,
          content: result.content,
          contentType: result.contentType,
          lastModified: result.lastModified,
          message: `文件内容读取成功: ${path}`,
          path: path
        }
      } else {
        console.error(`[BinfenCloudS3Storage] 文件内容读取失败: ${result.error}`)
        return {
          success: false,
          message: `文件内容读取失败: ${result.error}`,
          path: path
        }
      }
    } catch (error) {
      console.error('[BinfenCloudS3Storage] 文件内容读取异常:', error)
      return {
        success: false,
        message: `文件内容读取失败: ${error.message}`,
        path: path
      }
    }
  }

  /**
   * 实现StorageStrategy接口 - 上传文件
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   */
  async upload(file, options = {}) {
    const path = options.path || this.generatePath(file, options)
    return await this.uploadFile(path, file)
  }

  /**
   * 实现StorageStrategy接口 - 删除文件
   * @param {string} path 文件路径
   */
  async delete(path) {
    return await this.deleteObject(path)
  }

  /**
   * 实现StorageStrategy接口 - 获取文件URL
   * @param {string} path 文件路径
   */
  async getUrl(path) {
    console.log('[BinfenCloudS3Storage] getUrl 开始获取URL, path:', path)
    console.log('[BinfenCloudS3Storage] 当前配置:', {
      bucket: this.config.bucket,
      endpoint: this.config.endpoint,
      hasAccessKey: !!this.config.accessKeyId,
      hasSecretKey: !!this.config.secretAccessKey
    })
    
    const result = await this.getDownloadUrl(path)
    console.log('[BinfenCloudS3Storage] getDownloadUrl 结果:', result)
    
    if (result.success) {
      console.log('[BinfenCloudS3Storage] 成功获取URL:', result.downloadUrl)
      return result.downloadUrl
    } else {
      console.error('[BinfenCloudS3Storage] 获取URL失败:', result.message)
      throw new Error(result.message)
    }
  }

  /**
   * 实现StorageStrategy接口 - 列出文件
   * @param {string} prefix 路径前缀
   * @param {Object} options 查询选项
   */
  async list(prefix = '', options = {}) {
    const result = await this.listDirectory(prefix)
    if (result.success) {
      return result.objects
    } else {
      throw new Error(result.message)
    }
  }

  /**
   * 删除文件
   * @param {string} path 文件路径
   */
  async deleteFile(path) {
    try {
      if (!this.client) {
        this.initClient()
      }

      console.log(`[BinfenCloudS3Storage] 开始删除文件: ${path}`)
      const result = await this.client.deleteObject(this.config.bucket, path)

      if (result.success) {
        console.log(`[BinfenCloudS3Storage] 文件删除成功: ${path}`)
        return {
          success: true,
          message: `文件删除成功: ${path}`,
          path: path
        }
      } else {
        console.error(`[BinfenCloudS3Storage] 文件删除失败: ${result.error}`)
        return {
          success: false,
          message: `文件删除失败: ${result.error}`,
          path: path
        }
      }
    } catch (error) {
      console.error('[BinfenCloudS3Storage] 文件删除异常:', error)
      return {
        success: false,
        message: `文件删除失败: ${error.message}`,
        path: path
      }
    }
  }

  /**
   * 验证配置
   */
  validateConfig() {
    return !!(this.config.accessKeyId && this.config.secretAccessKey && this.config.endpoint && this.config.bucket)
  }
}

// 默认导出
export default BinfenCloudS3Storage