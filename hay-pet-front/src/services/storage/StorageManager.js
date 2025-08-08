/**
 * 存储管理器
 * 统一管理多种存储策略，提供统一的接口
 */

import { globalSettings } from '@/utils/settings.js'

export class StorageManager {
  constructor() {
    this.strategies = new Map()
    this.defaultStrategy = null
    this.cache = new Map()
    this.cacheTimeout = 5 * 60 * 1000 // 5分钟缓存
  }

  /**
   * 注册存储策略
   * @param {string} name 策略名称
   * @param {StorageStrategy} strategy 策略实例
   */
  registerStrategy(name, strategy) {
    this.strategies.set(name, strategy)
    
    // 如果是第一个策略，设为默认策略
    if (!this.defaultStrategy) {
      this.defaultStrategy = name
    }
  }

  /**
   * 获取存储策略
   * @param {string} name 策略名称，不传则使用默认策略
   */
  getStrategy(name = null) {
    const strategyName = name || this.getDefaultStrategy()
    const strategy = this.strategies.get(strategyName)
    
    if (!strategy) {
      throw new Error(`Storage strategy '${strategyName}' not found`)
    }
    
    return strategy
  }

  /**
   * 获取默认存储策略名称
   */
  getDefaultStrategy() {
    // 从全局设置中获取默认策略
    const configuredStrategy = globalSettings.storage?.provider
    
    if (configuredStrategy && this.strategies.has(configuredStrategy)) {
      return configuredStrategy
    }
    
    return this.defaultStrategy || 'supabase'
  }

  /**
   * 设置默认存储策略
   * @param {string} name 策略名称
   */
  setDefaultStrategy(name) {
    if (!this.strategies.has(name)) {
      throw new Error(`Strategy '${name}' is not registered`)
    }
    
    this.defaultStrategy = name
  }

  /**
   * 获取所有已注册的策略
   */
  getAvailableStrategies() {
    return Array.from(this.strategies.keys())
  }

  /**
   * 上传文件
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   */
  async upload(file, options = {}) {
    const { strategy: strategyName, ...uploadOptions } = options
    const strategy = this.getStrategy(strategyName)
    
    try {
      const result = await strategy.upload(file, uploadOptions)
      
      // 缓存上传结果
      this.cacheResult(`upload_${file.name}_${file.size}`, result)
      
      return {
        ...result,
        strategy: strategy.getName()
      }
    } catch (error) {
      console.error(`Upload failed with strategy '${strategy.getName()}':`, error)
      
      // 如果当前策略失败，尝试回退策略
      if (this.shouldFallback(error) && strategyName !== 'supabase') {
        console.log('Attempting fallback to Supabase storage...')
        return await this.upload(file, { ...uploadOptions, strategy: 'supabase' })
      }
      
      throw error
    }
  }

  /**
   * 删除文件
   * @param {string} path 文件路径
   * @param {string} strategyName 存储策略名称
   */
  async delete(path, strategyName = null) {
    const strategy = this.getStrategy(strategyName)
    
    try {
      const result = await strategy.delete(path)
      
      // 清除相关缓存
      this.clearCacheByPath(path)
      
      return {
        ...result,
        strategy: strategy.getName()
      }
    } catch (error) {
      console.error(`Delete failed with strategy '${strategy.getName()}':`, error)
      throw error
    }
  }

  /**
   * 获取文件URL
   * @param {string} path 文件路径
   * @param {string} strategyName 存储策略名称
   */
  async getUrl(path, strategyName = null) {
    console.log('[StorageManager] getUrl 开始:', {
      path,
      strategyName,
      defaultStrategy: this.defaultStrategy
    })
    
    const cacheKey = `url_${strategyName || 'default'}_${path}`
    
    // 检查缓存
    const cached = this.getCachedResult(cacheKey)
    if (cached) {
      console.log('[StorageManager] 使用缓存URL:', cached)
      return cached
    }
    
    const strategy = this.getStrategy(strategyName)
    console.log('[StorageManager] 使用存储策略:', strategy.getName())
    
    try {
      console.log('[StorageManager] 调用策略getUrl方法, path:', path)
      const url = await strategy.getUrl(path)
      console.log('[StorageManager] 策略返回URL:', url)
      
      // 缓存URL
      this.cacheResult(cacheKey, url)
      
      return url
    } catch (error) {
      console.error(`[StorageManager] Get URL failed with strategy '${strategy.getName()}':`, error)
      throw error
    }
  }

  /**
   * 列出文件
   * @param {string} prefix 路径前缀
   * @param {Object} options 查询选项
   */
  async list(prefix = '', options = {}) {
    const { strategy: strategyName, ...listOptions } = options
    const strategy = this.getStrategy(strategyName)
    
    try {
      const result = await strategy.list(prefix, listOptions)
      return {
        ...result,
        strategy: strategy.getName()
      }
    } catch (error) {
      console.error(`List failed with strategy '${strategy.getName()}':`, error)
      throw error
    }
  }

  /**
   * 测试存储策略连接
   * @param {string} strategyName 策略名称
   */
  async testConnection(strategyName = null) {
    const strategy = this.getStrategy(strategyName)
    
    try {
      const result = await strategy.testConnection()
      return {
        ...result,
        strategy: strategy.getName()
      }
    } catch (error) {
      return {
        success: false,
        message: error.message,
        strategy: strategy.getName()
      }
    }
  }

  /**
   * 测试所有存储策略
   */
  async testAllConnections() {
    const results = {}
    
    for (const [name, strategy] of this.strategies) {
      try {
        results[name] = await this.testConnection(name)
      } catch (error) {
        results[name] = {
          success: false,
          message: error.message,
          strategy: name
        }
      }
    }
    
    return results
  }

  /**
   * 判断是否应该回退到其他策略
   * @param {Error} error 错误对象
   */
  shouldFallback(error) {
    const fallbackErrors = [
      '请求过于频繁',
      '服务器错误',
      'Request timeout',
      'Network error'
    ]
    
    return fallbackErrors.some(msg => error.message.includes(msg))
  }

  /**
   * 缓存结果
   * @param {string} key 缓存键
   * @param {any} value 缓存值
   */
  cacheResult(key, value) {
    this.cache.set(key, {
      value,
      timestamp: Date.now()
    })
  }

  /**
   * 获取缓存结果
   * @param {string} key 缓存键
   */
  getCachedResult(key) {
    const cached = this.cache.get(key)
    
    if (!cached) {
      return null
    }
    
    // 检查是否过期
    if (Date.now() - cached.timestamp > this.cacheTimeout) {
      this.cache.delete(key)
      return null
    }
    
    return cached.value
  }

  /**
   * 清除指定路径相关的缓存
   * @param {string} path 文件路径
   */
  clearCacheByPath(path) {
    for (const [key] of this.cache) {
      if (key.includes(path)) {
        this.cache.delete(key)
      }
    }
  }

  /**
   * 清除所有缓存
   */
  clearCache() {
    this.cache.clear()
  }

  /**
   * 获取策略统计信息
   */
  getStrategyStats() {
    const stats = {}
    
    for (const [name, strategy] of this.strategies) {
      stats[name] = {
        name: strategy.getName(),
        isDefault: name === this.getDefaultStrategy(),
        isConfigured: strategy.validateConfig()
      }
    }
    
    return stats
  }
}

// 创建全局存储管理器实例
export const storageManager = new StorageManager()

export default StorageManager
