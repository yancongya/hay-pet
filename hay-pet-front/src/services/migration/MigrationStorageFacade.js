/**
 * 数据迁移存储操作门面
 * 提供统一的存储操作接口，支持StorageManager优先、S3直连降级策略
 */

import { getBinfenS3Config, isBinfenConfigured, createBinfenStorage } from './ConfigReader.js'
import { BinfenS3Client } from '@/services/storage/BinfenS3Client.js'

/**
 * 统一返回结构
 */
export class Result {
  constructor(success, data = null, errorCode = null, message = '', meta = null) {
    this.success = success
    this.data = data
    this.errorCode = errorCode
    this.message = message
    this.meta = meta
  }

  static ok(data, message = 'ok', meta = null) {
    return new Result(true, data, null, message, meta)
  }

  static fail(errorCode, message, meta = null) {
    return new Result(false, null, errorCode, message, meta)
  }
}

/**
 * 数据迁移存储操作门面类
 */
export class MigrationStorageFacade {
  constructor({ storageManager = null, s3Client = null } = {}) {
    this.storageManager = storageManager
    this.s3Client = s3Client
    this.binfenStorage = null
    this.initialized = false
  }

  /**
   * 初始化存储客户端
   */
  async initialize() {
    if (this.initialized) return

    try {
      // 创建缤纷云存储实例
      this.binfenStorage = createBinfenStorage()
      
      // 如果没有传入s3Client，尝试创建一个
      if (!this.s3Client && isBinfenConfigured()) {
        const config = getBinfenS3Config()
        this.s3Client = new BinfenS3Client(config)
      }

      this.initialized = true
    } catch (error) {
      console.error('[MigrationStorageFacade] 初始化失败:', error)
    }
  }

  /**
   * 文件上传
   * @param {File|Blob} fileOrBlob 文件或Blob对象
   * @param {string} key 对象键/路径
   * @returns {Promise<Result<{key: string, url?: string}>>} 上传结果
   */
  async upload(fileOrBlob, key) {
    await this.initialize()

    if (!fileOrBlob) {
      return Result.fail('MIG.UPLOAD.INVALID_FILE', '文件对象为空')
    }

    if (!key || typeof key !== 'string') {
      return Result.fail('MIG.PATH.INVALID', '文件路径无效')
    }

    // 路径长度检查
    if (key.length > 1000) {
      return Result.fail('MIG.PATH.TOO_LONG', '文件路径过长')
    }

    // 文件大小检查（50MB限制）
    const maxSize = 50 * 1024 * 1024
    if (fileOrBlob.size > maxSize) {
      return Result.fail('MIG.UPLOAD.TOO_LARGE', `文件大小超过限制 (${Math.round(fileOrBlob.size / 1024 / 1024)}MB > 50MB)`)
    }

    try {
      // 策略1: 优先使用 StorageManager('binfen')
      if (this.storageManager) {
        try {
          const strategy = this.storageManager.getStrategy('binfen')
          if (strategy) {
            const result = await strategy.upload(fileOrBlob, { path: key })
            if (result.success) {
              return Result.ok(
                { key: result.path || key, url: null },
                '通过StorageManager上传成功',
                { strategy: 'storageManager', realPath: result.path }
              )
            }
          }
        } catch (error) {
          console.warn('[MigrationStorageFacade] StorageManager上传失败，尝试降级:', error.message)
        }
      }

      // 策略2: 降级到 BinfenCloudS3Storage
      if (this.binfenStorage) {
        try {
          const result = await this.binfenStorage.uploadFile(key, fileOrBlob)
          if (result.success) {
            return Result.ok(
              { key: result.path || key, url: null },
              '通过BinfenCloudS3Storage上传成功',
              { strategy: 'binfenStorage', realPath: result.path }
            )
          }
        } catch (error) {
          console.warn('[MigrationStorageFacade] BinfenCloudS3Storage上传失败，尝试S3直连:', error.message)
        }
      }

      // 策略3: 最后降级到 S3Client 直连
      if (this.s3Client) {
        try {
          const config = getBinfenS3Config()
          const result = await this.s3Client.uploadFile(config.bucket, key, fileOrBlob)
          if (result.success) {
            return Result.ok(
              { key: result.key || key, url: null },
              '通过S3Client直连上传成功',
              { strategy: 's3Client', realKey: result.key }
            )
          } else {
            return Result.fail('MIG.UPLOAD.FAIL', `S3直连上传失败: ${result.error}`)
          }
        } catch (error) {
          return Result.fail('MIG.UPLOAD.FAIL', `S3直连上传异常: ${error.message}`)
        }
      }

      return Result.fail('MIG.STORAGE.STRATEGY_NOT_FOUND', '没有可用的存储策略')
    } catch (error) {
      // 根据错误类型返回相应的错误码
      if (error.message.includes('401') || error.message.includes('Unauthorized')) {
        return Result.fail('MIG.UPLOAD.UNAUTHORIZED', `上传权限不足: ${error.message}`)
      } else if (error.message.includes('429') || error.message.includes('Rate')) {
        return Result.fail('MIG.S3.RATE_LIMIT', `请求频率限制: ${error.message}`)
      } else if (error.message.includes('Network') || error.message.includes('timeout')) {
        return Result.fail('MIG.NETWORK.TEMP', `网络错误: ${error.message}`)
      } else {
        return Result.fail('MIG.UPLOAD.FAIL', `上传失败: ${error.message}`)
      }
    }
  }

  /**
   * 获取访问URL
   * @param {string} key 对象键/路径
   * @returns {Promise<Result<{url: string}>>} URL获取结果
   */
  async getUrl(key) {
    await this.initialize()

    if (!key || typeof key !== 'string') {
      return Result.fail('MIG.PATH.INVALID', '文件路径无效')
    }

    try {
      // 策略1: 优先使用 StorageManager
      if (this.storageManager) {
        try {
          const url = await this.storageManager.getUrl(key, 'binfen')
          if (url) {
            return Result.ok({ url }, '通过StorageManager获取URL成功', { strategy: 'storageManager' })
          }
        } catch (error) {
          console.warn('[MigrationStorageFacade] StorageManager获取URL失败，尝试降级:', error.message)
        }
      }

      // 策略2: 降级到 BinfenCloudS3Storage
      if (this.binfenStorage) {
        try {
          const result = await this.binfenStorage.getDownloadUrl(key)
          if (result.success && result.downloadUrl) {
            return Result.ok({ url: result.downloadUrl }, '通过BinfenCloudS3Storage获取URL成功', { strategy: 'binfenStorage' })
          }
        } catch (error) {
          console.warn('[MigrationStorageFacade] BinfenCloudS3Storage获取URL失败，尝试手动拼接:', error.message)
        }
      }

      // 策略3: 手动拼接URL（最后的降级方案）
      const config = getBinfenS3Config()
      if (config.endpoint && config.bucket) {
        const baseUrl = config.endpoint.endsWith('/') ? config.endpoint.slice(0, -1) : config.endpoint
        const url = `${baseUrl}/${config.bucket}/${key}`
        return Result.ok({ url }, '通过手动拼接获取URL', { strategy: 'manual', baseUrl, bucket: config.bucket })
      }

      return Result.fail('MIG.CONFIG.MISSING', '缤纷云S3配置不完整，无法生成URL')
    } catch (error) {
      return Result.fail('MIG.READ.PERMISSION', `获取URL失败: ${error.message}`)
    }
  }

  /**
   * 检查文件是否存在
   * @param {string} key 对象键/路径
   * @returns {Promise<Result<{exists: boolean}>>} 存在性检查结果
   */
  async exists(key) {
    await this.initialize()

    if (!key || typeof key !== 'string') {
      return Result.fail('MIG.PATH.INVALID', '文件路径无效')
    }

    try {
      // 使用S3Client检查文件存在性
      if (this.s3Client) {
        const config = getBinfenS3Config()
        const result = await this.s3Client.headObject(config.bucket, key)
        return Result.ok({ exists: result.success }, result.success ? '文件存在' : '文件不存在')
      }

      return Result.fail('MIG.STORAGE.STRATEGY_NOT_FOUND', '没有可用的存储策略检查文件存在性')
    } catch (error) {
      if (error.message.includes('404') || error.message.includes('NotFound')) {
        return Result.ok({ exists: false }, '文件不存在')
      }
      return Result.fail('MIG.READ.PERMISSION', `检查文件存在性失败: ${error.message}`)
    }
  }

  /**
   * 文件下载
   * @param {string} key 对象键/路径
   * @returns {Promise<Result<{blob: Blob}>>} 下载结果
   */
  async download(key) {
    await this.initialize()

    if (!key || typeof key !== 'string') {
      return Result.fail('MIG.PATH.INVALID', '文件路径无效')
    }

    try {
      // 使用BinfenCloudS3Storage下载
      if (this.binfenStorage) {
        const result = await this.binfenStorage.getFileContent(key)
        if (result.success && result.content) {
          return Result.ok({ blob: result.content }, '文件下载成功')
        }
      }

      return Result.fail('MIG.READ.NOT_FOUND', '文件下载失败或文件不存在')
    } catch (error) {
      if (error.message.includes('404') || error.message.includes('NotFound')) {
        return Result.fail('MIG.READ.NOT_FOUND', '文件不存在')
      }
      return Result.fail('MIG.READ.PERMISSION', `文件下载失败: ${error.message}`)
    }
  }

  /**
   * 文件删除
   * @param {string} key 对象键/路径
   * @returns {Promise<Result<{removed: boolean}>>} 删除结果
   */
  async remove(key) {
    await this.initialize()

    if (!key || typeof key !== 'string') {
      return Result.fail('MIG.PATH.INVALID', '文件路径无效')
    }

    try {
      // 使用BinfenCloudS3Storage删除
      if (this.binfenStorage) {
        const result = await this.binfenStorage.deleteObject(key)
        return Result.ok({ removed: result.success }, result.success ? '文件删除成功' : '文件删除失败')
      }

      return Result.fail('MIG.STORAGE.STRATEGY_NOT_FOUND', '没有可用的存储策略删除文件')
    } catch (error) {
      return Result.fail('MIG.READ.PERMISSION', `文件删除失败: ${error.message}`)
    }
  }
}

/**
 * 轻量重试机制
 * @param {Function} operation 要执行的操作
 * @param {Object} options 重试选项
 * @returns {Promise<any>} 操作结果
 */
export async function tryWithRetry(operation, options = {}) {
  const {
    retries = 2,
    baseDelay = 500,
    backoff = 2,
    jitter = true,
    retryOn = null
  } = options

  let attempt = 0
  let lastError

  while (attempt <= retries) {
    try {
      return await operation()
    } catch (error) {
      lastError = error

      // 检查是否应该重试
      const shouldRetry = !retryOn || retryOn(error)
      if (!shouldRetry || attempt === retries) {
        throw error
      }

      // 计算延迟时间
      const delay = baseDelay * Math.pow(backoff, attempt)
      const finalDelay = jitter ? delay * (0.8 + Math.random() * 0.4) : delay

      console.warn(`[tryWithRetry] 第${attempt + 1}次尝试失败，${Math.round(finalDelay)}ms后重试:`, error.message)

      await new Promise(resolve => setTimeout(resolve, finalDelay))
      attempt++
    }
  }

  throw lastError
}

/**
 * 判断错误是否应该重试
 * @param {Error} error 错误对象
 * @returns {boolean} 是否应该重试
 */
export function shouldRetryError(error) {
  const message = error.message.toLowerCase()

  // 网络类错误应该重试
  if (message.includes('network') || message.includes('timeout') || message.includes('econnreset')) {
    return true
  }

  // HTTP 5xx 错误应该重试
  if (message.includes('500') || message.includes('502') || message.includes('503') || message.includes('504')) {
    return true
  }

  // 429 限流错误应该重试
  if (message.includes('429') || message.includes('rate limit')) {
    return true
  }

  // 其他错误不重试
  return false
}
