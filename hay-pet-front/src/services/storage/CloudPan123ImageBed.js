/**
 * 123云盘图床功能实现
 * 提供直链功能，支持图片作为图床使用
 */

import { CloudPan123Client } from './CloudPan123Client.js'

export class CloudPan123ImageBed {
  constructor(config) {
    this.config = config || {}
    this.client = new CloudPan123Client(config)

    // 增强的缓存管理
    this.directLinkCache = new Map() // 直链状态缓存
    this.urlCache = new Map() // URL缓存
    this.uploadCache = new Map() // 上传结果缓存
    this.cacheTimeout = 5 * 60 * 1000 // 5分钟缓存
    this.maxCacheSize = 1000 // 最大缓存条目数

    // 性能统计
    this.stats = {
      cacheHits: 0,
      cacheMisses: 0,
      totalRequests: 0,
      errors: 0
    }

    // 定期清理过期缓存
    this.startCacheCleanup()

    console.log('CloudPan123ImageBed初始化完成')
  }

  /**
   * 检查是否为图片文件
   * @param {File} file 文件对象
   * @returns {boolean} 是否为图片
   */
  isImageFile(file) {
    const imageTypes = [
      'image/jpeg',
      'image/jpg', 
      'image/png',
      'image/gif',
      'image/webp',
      'image/bmp',
      'image/svg+xml'
    ]
    return imageTypes.includes(file.type.toLowerCase())
  }

  /**
   * 启用直链空间
   * @param {string|number} folderId 文件夹ID
   * @returns {Promise<Object>} 启用结果
   */
  async enableDirectLink(folderId) {
    try {
      console.log('启用直链空间，文件夹ID:', folderId)

      const result = await this.retryOperation(
        () => this.client.enableDirectLink(folderId),
        {
          maxRetries: 3,
          retryCondition: (error) => {
            // 频率限制错误可以重试
            return error.message.includes('429') || error.message.includes('频率')
          }
        }
      )

      console.log('直链空间启用成功:', result)

      // 缓存直链状态
      this.directLinkCache.set(folderId, {
        enabled: true,
        timestamp: Date.now()
      })

      return result
    } catch (error) {
      throw this.handleError(error, '启用直链空间')
    }
  }

  /**
   * 禁用直链空间
   * @param {string|number} folderId 文件夹ID
   * @returns {Promise<Object>} 禁用结果
   */
  async disableDirectLink(folderId) {
    try {
      console.log('禁用直链空间，文件夹ID:', folderId)

      const result = await this.client.disableDirectLink(folderId)

      console.log('直链空间禁用成功:', result)

      // 更新缓存状态
      this.directLinkCache.set(folderId, {
        enabled: false,
        timestamp: Date.now()
      })

      return result
    } catch (error) {
      console.error('禁用直链空间失败:', error)
      throw new Error(`禁用直链空间失败: ${error.message}`)
    }
  }

  /**
   * 获取图片直链URL
   * @param {string|number} fileId 文件ID
   * @returns {Promise<string>} 直链URL
   */
  async getImageDirectUrl(fileId) {
    try {
      // 检查缓存
      const cacheKey = `url_${fileId}`
      const cached = this.urlCache.get(cacheKey)
      if (cached && (Date.now() - cached.timestamp) < this.cacheTimeout) {
        console.log('使用缓存的直链URL:', cached.url)
        this.recordCacheHit()
        return cached.url
      }

      this.recordCacheMiss()
      console.log('获取图片直链URL，文件ID:', fileId)

      const result = await this.retryOperation(
        () => this.client.getDirectLinkUrl(fileId),
        {
          maxRetries: 3,
          retryCondition: (error) => {
            // 网络错误和频率限制可以重试
            return error.message.includes('429') ||
                   error.message.includes('频率') ||
                   error.message.includes('Network')
          }
        }
      )

      if (!result.data || !result.data.url) {
        this.recordError()
        throw new Error('未获取到有效的直链URL')
      }

      const directUrl = result.data.url
      console.log('获取直链URL成功:', directUrl)

      // 缓存URL
      this.urlCache.set(cacheKey, {
        url: directUrl,
        timestamp: Date.now()
      })

      return directUrl
    } catch (error) {
      throw this.handleError(error, '获取图片直链URL')
    }
  }

  /**
   * 检查直链空间是否已启用
   * @param {string|number} folderId 文件夹ID
   * @returns {Promise<boolean>} 是否已启用
   */
  async isDirectLinkEnabled(folderId) {
    try {
      // 检查缓存
      const cached = this.directLinkCache.get(folderId)
      if (cached && (Date.now() - cached.timestamp) < this.cacheTimeout) {
        return cached.enabled
      }

      console.log('检查直链空间状态，文件夹ID:', folderId)

      try {
        // 尝试调用状态检查API
        const result = await this.client.checkDirectLinkStatus(folderId)
        const enabled = result.data && result.data.enabled

        // 缓存状态
        this.directLinkCache.set(folderId, {
          enabled: enabled,
          timestamp: Date.now()
        })

        return enabled
      } catch (statusError) {
        console.warn('状态检查API失败，尝试通过获取直链来检查:', statusError.message)

        // 如果状态检查API不可用，尝试通过获取直链来检查
        try {
          await this.client.getDirectLinkUrl(folderId)
          return true
        } catch (urlError) {
          return false
        }
      }
    } catch (error) {
      console.warn('检查直链状态失败:', error)
      return false
    }
  }

  /**
   * 确保直链空间已启用
   * @param {string|number} folderId 文件夹ID
   * @returns {Promise<boolean>} 是否成功启用
   */
  async ensureDirectLinkEnabled(folderId) {
    try {
      const isEnabled = await this.isDirectLinkEnabled(folderId)
      
      if (!isEnabled) {
        console.log('直链空间未启用，正在启用...')
        await this.enableDirectLink(folderId)
        return true
      }
      
      console.log('直链空间已启用')
      return true
    } catch (error) {
      console.error('确保直链启用失败:', error)
      return false
    }
  }

  /**
   * 图床上传流程
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   * @returns {Promise<Object>} 上传结果
   */
  async uploadAsImageBed(file, options = {}) {
    try {
      console.log('开始图床上传流程:', file.name)

      // 1. 验证是否为图片文件
      if (!this.isImageFile(file)) {
        throw new Error('只支持图片文件作为图床')
      }

      // 2. 执行普通上传
      console.log('执行文件上传...')
      const uploadResult = await this.client.uploadFile(file, '', {
        ...options,
        parentFileID: this.getParentFileID()
      })

      console.log('文件上传成功:', uploadResult)

      // 3. 确保直链空间已启用
      const parentFolderId = this.getParentFileID()
      const directLinkEnabled = await this.ensureDirectLinkEnabled(parentFolderId)
      
      if (!directLinkEnabled) {
        console.warn('直链空间启用失败，返回普通上传结果')
        return {
          ...uploadResult,
          isImageBed: false,
          directLinkEnabled: false,
          warning: '直链功能不可用，使用普通上传'
        }
      }

      // 4. 获取图片直链
      const directUrl = await this.getImageDirectUrl(uploadResult.fileId)

      console.log('图床URL获取成功:', directUrl)

      return {
        ...uploadResult,
        imageUrl: directUrl,     // 图床直链URL
        isImageBed: true,        // 标识为图床上传
        directLinkEnabled: true, // 直链已启用
        uploadTime: new Date().toISOString()
      }
    } catch (error) {
      throw this.handleError(error, '图床上传')
    }
  }

  /**
   * 获取父文件夹ID
   * @returns {number} 父文件夹ID
   */
  getParentFileID() {
    const basePath = this.config.basePath || ''
    // 如果basePath是数字字符串，转换为数字
    if (basePath && !isNaN(basePath)) {
      return parseInt(basePath)
    }
    // 默认返回0（根目录）
    return 0
  }

  /**
   * 批量启用图床功能
   * @param {Array} fileIds 文件ID数组
   * @param {Object} options 批量处理选项
   * @returns {Promise<Array>} 处理结果
   */
  async batchEnableImageBed(fileIds, options = {}) {
    const {
      batchSize = 10,        // 每批处理数量
      concurrency = 2,       // 并发数量
      delay = 1000,          // 批次间延迟(ms)
      onProgress = null,     // 进度回调
      onBatchComplete = null // 批次完成回调
    } = options

    const results = []
    const totalCount = fileIds.length
    let processedCount = 0

    console.log(`开始批量处理 ${totalCount} 个文件，批次大小: ${batchSize}，并发数: ${concurrency}`)

    // 分批处理
    for (let i = 0; i < fileIds.length; i += batchSize) {
      const batch = fileIds.slice(i, i + batchSize)
      console.log(`处理第 ${Math.floor(i / batchSize) + 1} 批，包含 ${batch.length} 个文件`)

      // 并发处理当前批次
      const batchPromises = []
      for (let j = 0; j < batch.length; j += concurrency) {
        const concurrentBatch = batch.slice(j, j + concurrency)

        const promise = Promise.all(
          concurrentBatch.map(async (fileId) => {
            try {
              const directUrl = await this.getImageDirectUrl(fileId)
              processedCount++

              const result = {
                fileId,
                success: true,
                imageUrl: directUrl,
                processedAt: new Date().toISOString()
              }

              // 调用进度回调
              if (onProgress) {
                onProgress({
                  processedCount,
                  totalCount,
                  progress: (processedCount / totalCount) * 100,
                  currentResult: result
                })
              }

              return result
            } catch (error) {
              processedCount++
              this.recordError()

              const result = {
                fileId,
                success: false,
                error: error.message,
                processedAt: new Date().toISOString()
              }

              // 调用进度回调
              if (onProgress) {
                onProgress({
                  processedCount,
                  totalCount,
                  progress: (processedCount / totalCount) * 100,
                  currentResult: result
                })
              }

              return result
            }
          })
        )

        batchPromises.push(promise)
      }

      // 等待当前批次完成
      const batchResults = await Promise.all(batchPromises)
      const flatResults = batchResults.flat()
      results.push(...flatResults)

      // 调用批次完成回调
      if (onBatchComplete) {
        onBatchComplete({
          batchIndex: Math.floor(i / batchSize),
          batchResults: flatResults,
          totalProcessed: processedCount,
          totalCount
        })
      }

      // 批次间延迟（除了最后一批）
      if (i + batchSize < fileIds.length && delay > 0) {
        console.log(`批次完成，等待 ${delay}ms 后继续...`)
        await new Promise(resolve => setTimeout(resolve, delay))
      }
    }

    const successCount = results.filter(r => r.success).length
    const errorCount = results.filter(r => !r.success).length

    console.log(`批量处理完成: 成功 ${successCount}，失败 ${errorCount}`)

    return {
      results,
      summary: {
        total: totalCount,
        success: successCount,
        failed: errorCount,
        successRate: totalCount > 0 ? (successCount / totalCount * 100).toFixed(2) : 0
      }
    }
  }

  /**
   * 清除缓存
   */
  clearCache() {
    this.directLinkCache.clear()
    this.urlCache.clear()
    this.uploadCache.clear()
    console.log('图床缓存已清除')
  }

  /**
   * 重试机制
   * @param {Function} operation 要执行的操作
   * @param {Object} options 重试选项
   * @returns {Promise} 操作结果
   */
  async retryOperation(operation, options = {}) {
    const {
      maxRetries = 3,
      baseDelay = 1000,
      maxDelay = 10000,
      backoffFactor = 2,
      retryCondition = (error) => true
    } = options

    let lastError
    let delay = baseDelay

    for (let attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        const result = await operation()
        if (attempt > 0) {
          console.log(`操作在第 ${attempt + 1} 次尝试后成功`)
        }
        return result
      } catch (error) {
        lastError = error

        // 检查是否应该重试
        if (attempt === maxRetries || !retryCondition(error)) {
          break
        }

        // 特定错误不重试
        if (this.shouldNotRetry(error)) {
          break
        }

        console.warn(`操作失败，第 ${attempt + 1} 次尝试，${delay}ms 后重试:`, error.message)

        // 等待后重试
        await new Promise(resolve => setTimeout(resolve, delay))

        // 指数退避
        delay = Math.min(delay * backoffFactor, maxDelay)
      }
    }

    this.recordError()
    throw lastError
  }

  /**
   * 判断错误是否不应该重试
   * @param {Error} error 错误对象
   * @returns {boolean} 是否不应该重试
   */
  shouldNotRetry(error) {
    const noRetryPatterns = [
      '认证失败',
      '权限不足',
      '文件不存在',
      '参数错误',
      '配置错误'
    ]

    return noRetryPatterns.some(pattern =>
      error.message && error.message.includes(pattern)
    )
  }

  /**
   * 增强的错误处理
   * @param {Error} error 原始错误
   * @param {string} context 错误上下文
   * @returns {Error} 处理后的错误
   */
  handleError(error, context = '') {
    this.recordError()

    let message = error.message || '未知错误'

    // 根据错误类型提供更友好的错误信息
    if (message.includes('Network Error') || message.includes('fetch')) {
      message = '网络连接失败，请检查网络设置'
    } else if (message.includes('401') || message.includes('认证')) {
      message = 'API认证失败，请检查Client ID和Client Secret'
    } else if (message.includes('403') || message.includes('权限')) {
      message = '权限不足，请检查API权限设置'
    } else if (message.includes('404')) {
      message = '文件或文件夹不存在，请检查文件夹ID'
    } else if (message.includes('429') || message.includes('频率')) {
      message = 'API调用频率过高，请稍后重试'
    }

    const enhancedError = new Error(context ? `${context}: ${message}` : message)
    enhancedError.originalError = error
    enhancedError.context = context
    enhancedError.timestamp = new Date().toISOString()

    return enhancedError
  }

  /**
   * 获取缓存统计
   * @returns {Object} 缓存统计信息
   */
  getCacheStats() {
    const cacheHitRate = this.stats.totalRequests > 0 ?
      (this.stats.cacheHits / this.stats.totalRequests * 100).toFixed(2) : 0

    return {
      directLinkCacheSize: this.directLinkCache.size,
      urlCacheSize: this.urlCache.size,
      uploadCacheSize: this.uploadCache.size,
      cacheTimeout: this.cacheTimeout,
      maxCacheSize: this.maxCacheSize,
      stats: {
        ...this.stats,
        cacheHitRate: `${cacheHitRate}%`
      }
    }
  }

  /**
   * 启动缓存清理定时器
   */
  startCacheCleanup() {
    // 每10分钟清理一次过期缓存
    this.cleanupInterval = setInterval(() => {
      this.cleanupExpiredCache()
    }, 10 * 60 * 1000)
  }

  /**
   * 停止缓存清理定时器
   */
  stopCacheCleanup() {
    if (this.cleanupInterval) {
      clearInterval(this.cleanupInterval)
      this.cleanupInterval = null
    }
  }

  /**
   * 清理过期缓存
   */
  cleanupExpiredCache() {
    const now = Date.now()
    let cleanedCount = 0

    // 清理直链状态缓存
    for (const [key, value] of this.directLinkCache.entries()) {
      if (now - value.timestamp > this.cacheTimeout) {
        this.directLinkCache.delete(key)
        cleanedCount++
      }
    }

    // 清理URL缓存
    for (const [key, value] of this.urlCache.entries()) {
      if (now - value.timestamp > this.cacheTimeout) {
        this.urlCache.delete(key)
        cleanedCount++
      }
    }

    // 清理上传结果缓存
    for (const [key, value] of this.uploadCache.entries()) {
      if (now - value.timestamp > this.cacheTimeout) {
        this.uploadCache.delete(key)
        cleanedCount++
      }
    }

    if (cleanedCount > 0) {
      console.log(`清理了 ${cleanedCount} 个过期缓存条目`)
    }

    // 如果缓存过大，清理最旧的条目
    this.limitCacheSize()
  }

  /**
   * 限制缓存大小
   */
  limitCacheSize() {
    const totalSize = this.directLinkCache.size + this.urlCache.size + this.uploadCache.size

    if (totalSize > this.maxCacheSize) {
      const excess = totalSize - this.maxCacheSize
      let removed = 0

      // 优先清理最旧的URL缓存
      const urlEntries = Array.from(this.urlCache.entries())
        .sort((a, b) => a[1].timestamp - b[1].timestamp)

      for (let i = 0; i < Math.min(excess, urlEntries.length); i++) {
        this.urlCache.delete(urlEntries[i][0])
        removed++
      }

      console.log(`缓存大小超限，清理了 ${removed} 个最旧的条目`)
    }
  }

  /**
   * 记录缓存命中
   */
  recordCacheHit() {
    this.stats.cacheHits++
    this.stats.totalRequests++
  }

  /**
   * 记录缓存未命中
   */
  recordCacheMiss() {
    this.stats.cacheMisses++
    this.stats.totalRequests++
  }

  /**
   * 记录错误
   */
  recordError() {
    this.stats.errors++
  }

  /**
   * 重置统计信息
   */
  resetStats() {
    this.stats = {
      cacheHits: 0,
      cacheMisses: 0,
      totalRequests: 0,
      errors: 0
    }
  }

  /**
   * 销毁实例，清理资源
   */
  destroy() {
    this.stopCacheCleanup()
    this.clearCache()
    console.log('CloudPan123ImageBed实例已销毁')
  }
}
