/**
 * 增强的缓存管理器
 * 提供持久化缓存、智能预热、批量更新等功能
 * 专门优化相册页面的图片URL缓存性能
 */

export class EnhancedCacheManager {
  constructor(options = {}) {
    this.options = {
      // 缓存配置
      memoryTimeout: options.memoryTimeout || 5 * 60 * 1000, // 5分钟内存缓存
      persistentTimeout: options.persistentTimeout || 24 * 60 * 60 * 1000, // 24小时持久化缓存
      maxMemorySize: options.maxMemorySize || 1000, // 最大内存缓存条目数
      maxPersistentSize: options.maxPersistentSize || 5000, // 最大持久化缓存条目数
      
      // 性能配置
      batchSize: options.batchSize || 10, // 批量处理大小
      preloadCount: options.preloadCount || 20, // 预加载数量
      
      // 存储配置
      storagePrefix: options.storagePrefix || 'hay_pet_cache_',
      enablePersistent: options.enablePersistent !== false, // 默认启用持久化
      
      ...options
    }

    // 内存缓存
    this.memoryCache = new Map()
    
    // 性能统计
    this.stats = {
      memoryHits: 0,
      persistentHits: 0,
      misses: 0,
      totalRequests: 0,
      cacheSize: 0,
      lastCleanup: Date.now()
    }

    // 预加载队列
    this.preloadQueue = new Set()
    this.isPreloading = false

    // 初始化
    this.init()
  }

  /**
   * 初始化缓存管理器
   */
  async init() {
    // 启动定期清理
    this.startPeriodicCleanup()
    
    // 预热缓存
    if (this.options.enablePersistent) {
      await this.warmupCache()
    }
  }

  /**
   * 获取缓存值
   * @param {string} key 缓存键
   * @returns {Promise<any>} 缓存值
   */
  async get(key) {
    this.stats.totalRequests++

    // 1. 检查内存缓存
    const memoryResult = this.getFromMemory(key)
    if (memoryResult !== null) {
      this.stats.memoryHits++
      return memoryResult
    }

    // 2. 检查持久化缓存
    if (this.options.enablePersistent) {
      const persistentResult = await this.getFromPersistent(key)
      if (persistentResult !== null) {
        this.stats.persistentHits++
        // 将持久化缓存提升到内存缓存
        this.setInMemory(key, persistentResult)
        return persistentResult
      }
    }

    // 3. 缓存未命中
    this.stats.misses++
    return null
  }

  /**
   * 设置缓存值
   * @param {string} key 缓存键
   * @param {any} value 缓存值
   * @param {Object} options 选项
   */
  async set(key, value, options = {}) {
    const cacheData = {
      value,
      timestamp: Date.now(),
      accessCount: 1,
      lastAccess: Date.now(),
      ...options
    }

    // 设置内存缓存
    this.setInMemory(key, value, cacheData)

    // 设置持久化缓存
    if (this.options.enablePersistent) {
      await this.setInPersistent(key, cacheData)
    }

    this.updateStats()
  }

  /**
   * 批量设置缓存
   * @param {Array} items 缓存项数组 [{key, value, options}]
   */
  async setBatch(items) {
    const timestamp = Date.now()
    
    // 批量设置内存缓存
    for (const item of items) {
      const cacheData = {
        value: item.value,
        timestamp,
        accessCount: 1,
        lastAccess: timestamp,
        ...item.options
      }
      this.setInMemory(item.key, item.value, cacheData)
    }

    // 批量设置持久化缓存
    if (this.options.enablePersistent) {
      await this.setBatchPersistent(items, timestamp)
    }

    this.updateStats()
  }

  /**
   * 批量获取缓存
   * @param {Array} keys 缓存键数组
   * @returns {Promise<Map>} 缓存结果Map
   */
  async getBatch(keys) {
    const results = new Map()
    const missedKeys = []

    // 批量检查内存缓存
    for (const key of keys) {
      const memoryResult = this.getFromMemory(key)
      if (memoryResult !== null) {
        results.set(key, memoryResult)
        this.stats.memoryHits++
      } else {
        missedKeys.push(key)
      }
    }

    // 批量检查持久化缓存
    if (missedKeys.length > 0 && this.options.enablePersistent) {
      const persistentResults = await this.getBatchPersistent(missedKeys)
      
      for (const [key, value] of persistentResults) {
        results.set(key, value)
        this.setInMemory(key, value) // 提升到内存缓存
        this.stats.persistentHits++
      }
    }

    // 统计未命中的键
    const finalMissedKeys = keys.filter(key => !results.has(key))
    this.stats.misses += finalMissedKeys.length
    this.stats.totalRequests += keys.length

    return results
  }

  /**
   * 预加载缓存
   * @param {Array} keys 要预加载的键数组
   * @param {Function} loader 加载函数
   */
  async preload(keys, loader) {
    if (this.isPreloading) return

    this.isPreloading = true
    
    try {
      // 过滤已缓存的键
      const uncachedKeys = []
      for (const key of keys) {
        if (await this.get(key) === null) {
          uncachedKeys.push(key)
        }
      }

      // 分批预加载
      const batches = this.chunkArray(uncachedKeys, this.options.batchSize)
      
      for (const batch of batches) {
        const loadPromises = batch.map(async (key) => {
          try {
            const value = await loader(key)
            if (value !== null) {
              await this.set(key, value, { preloaded: true })
            }
          } catch (error) {
            console.warn(`预加载失败 ${key}:`, error)
          }
        })

        await Promise.all(loadPromises)
        
        // 避免过于频繁的请求
        await this.delay(100)
      }
    } finally {
      this.isPreloading = false
    }
  }

  /**
   * 从内存缓存获取
   */
  getFromMemory(key) {
    const cached = this.memoryCache.get(key)
    if (!cached) return null

    // 检查是否过期
    if (Date.now() - cached.timestamp > this.options.memoryTimeout) {
      this.memoryCache.delete(key)
      return null
    }

    // 更新访问信息
    cached.accessCount++
    cached.lastAccess = Date.now()

    return cached.value
  }

  /**
   * 设置内存缓存
   */
  setInMemory(key, value, cacheData = null) {
    // 检查内存缓存大小限制
    if (this.memoryCache.size >= this.options.maxMemorySize) {
      this.cleanupMemoryCache()
    }

    this.memoryCache.set(key, cacheData || {
      value,
      timestamp: Date.now(),
      accessCount: 1,
      lastAccess: Date.now()
    })
  }

  /**
   * 从持久化缓存获取
   */
  async getFromPersistent(key) {
    try {
      const storageKey = this.options.storagePrefix + key
      const cached = localStorage.getItem(storageKey)
      
      if (!cached) return null

      const data = JSON.parse(cached)
      
      // 检查是否过期
      if (Date.now() - data.timestamp > this.options.persistentTimeout) {
        localStorage.removeItem(storageKey)
        return null
      }

      return data.value
    } catch (error) {
      console.warn('读取持久化缓存失败:', error)
      return null
    }
  }

  /**
   * 设置持久化缓存
   */
  async setInPersistent(key, cacheData) {
    try {
      const storageKey = this.options.storagePrefix + key
      localStorage.setItem(storageKey, JSON.stringify(cacheData))
    } catch (error) {
      // localStorage可能已满，清理旧缓存
      if (error.name === 'QuotaExceededError') {
        await this.cleanupPersistentCache()
        try {
          localStorage.setItem(storageKey, JSON.stringify(cacheData))
        } catch (retryError) {
          console.warn('持久化缓存设置失败:', retryError)
        }
      }
    }
  }

  /**
   * 批量设置持久化缓存
   */
  async setBatchPersistent(items, timestamp) {
    for (const item of items) {
      const cacheData = {
        value: item.value,
        timestamp,
        accessCount: 1,
        lastAccess: timestamp,
        ...item.options
      }
      await this.setInPersistent(item.key, cacheData)
    }
  }

  /**
   * 批量获取持久化缓存
   */
  async getBatchPersistent(keys) {
    const results = new Map()
    
    for (const key of keys) {
      const value = await this.getFromPersistent(key)
      if (value !== null) {
        results.set(key, value)
      }
    }

    return results
  }

  /**
   * 清理内存缓存
   */
  cleanupMemoryCache() {
    // 按最后访问时间排序，删除最旧的条目
    const entries = Array.from(this.memoryCache.entries())
    entries.sort((a, b) => a[1].lastAccess - b[1].lastAccess)
    
    const deleteCount = Math.floor(this.options.maxMemorySize * 0.2) // 删除20%
    for (let i = 0; i < deleteCount && i < entries.length; i++) {
      this.memoryCache.delete(entries[i][0])
    }
  }

  /**
   * 清理持久化缓存
   */
  async cleanupPersistentCache() {
    try {
      const keys = []
      const prefix = this.options.storagePrefix
      
      // 收集所有相关的缓存键
      for (let i = 0; i < localStorage.length; i++) {
        const key = localStorage.key(i)
        if (key && key.startsWith(prefix)) {
          keys.push(key)
        }
      }

      // 按时间戳排序，删除最旧的条目
      const entries = keys.map(key => {
        try {
          const data = JSON.parse(localStorage.getItem(key))
          return { key, timestamp: data.timestamp }
        } catch {
          return { key, timestamp: 0 }
        }
      }).sort((a, b) => a.timestamp - b.timestamp)

      // 删除一半的旧缓存
      const deleteCount = Math.floor(entries.length * 0.5)
      for (let i = 0; i < deleteCount; i++) {
        localStorage.removeItem(entries[i].key)
      }
    } catch (error) {
      console.warn('清理持久化缓存失败:', error)
    }
  }

  /**
   * 缓存预热
   */
  async warmupCache() {
    // 从持久化缓存中加载最近访问的条目到内存
    try {
      const prefix = this.options.storagePrefix
      const entries = []
      const deletedRecordIds = [
        '11aac34a-04d1-4f00-9deb-547d5ce253bb',
        'aefea119-5489-4470-88b2-7a1b5754b583'
      ]

      for (let i = 0; i < localStorage.length; i++) {
        const key = localStorage.key(i)
        if (key && key.startsWith(prefix)) {
          try {
            const data = JSON.parse(localStorage.getItem(key))
            const cacheKey = key.substring(prefix.length)

            // 检查是否是已删除记录的缓存
            const isDeletedRecord = deletedRecordIds.some(id => cacheKey.includes(id))
            if (isDeletedRecord) {
              console.log(`[EnhancedCacheManager] 清理已删除记录的缓存: ${key}`)
              localStorage.removeItem(key)
              continue
            }

            // 检查是否过期
            if (Date.now() - data.timestamp < this.options.persistentTimeout) {
              entries.push({
                key: cacheKey,
                data
              })
            } else {
              // 删除过期的缓存条目
              localStorage.removeItem(key)
            }
          } catch (error) {
            // 删除损坏的缓存条目
            localStorage.removeItem(key)
          }
        }
      }

      // 按访问频率和时间排序，加载热点数据到内存
      entries.sort((a, b) => {
        const scoreA = a.data.accessCount * 0.7 + (Date.now() - a.data.lastAccess) * -0.3
        const scoreB = b.data.accessCount * 0.7 + (Date.now() - b.data.lastAccess) * -0.3
        return scoreB - scoreA
      })

      const warmupCount = Math.min(entries.length, Math.floor(this.options.maxMemorySize * 0.5))
      for (let i = 0; i < warmupCount; i++) {
        const entry = entries[i]
        this.setInMemory(entry.key, entry.data.value, entry.data)
      }

      console.log(`缓存预热完成，加载了 ${warmupCount} 个条目到内存`)

      // 调试信息：显示缓存条目的类型分布
      if (entries.length > 0) {
        const typeStats = {}
        const detailedKeys = []

        entries.forEach(entry => {
          const keyParts = entry.key.split('_')
          const type = keyParts[0] || 'unknown'
          typeStats[type] = (typeStats[type] || 0) + 1
          detailedKeys.push(entry.key)
        })

        console.log('缓存条目类型分布:', typeStats)
        console.log('详细缓存键列表:', detailedKeys)
      }
    } catch (error) {
      console.warn('缓存预热失败:', error)
    }
  }

  /**
   * 启动定期清理
   */
  startPeriodicCleanup() {
    setInterval(() => {
      this.cleanupMemoryCache()
      this.stats.lastCleanup = Date.now()
    }, 10 * 60 * 1000) // 每10分钟清理一次
  }

  /**
   * 更新统计信息
   */
  updateStats() {
    this.stats.cacheSize = this.memoryCache.size
  }

  /**
   * 获取性能统计
   */
  getStats() {
    const memoryHitRate = this.stats.totalRequests > 0 
      ? (this.stats.memoryHits / this.stats.totalRequests * 100).toFixed(2)
      : '0.00'
    
    const persistentHitRate = this.stats.totalRequests > 0
      ? (this.stats.persistentHits / this.stats.totalRequests * 100).toFixed(2)
      : '0.00'

    const totalHitRate = this.stats.totalRequests > 0
      ? ((this.stats.memoryHits + this.stats.persistentHits) / this.stats.totalRequests * 100).toFixed(2)
      : '0.00'

    return {
      ...this.stats,
      memoryHitRate: `${memoryHitRate}%`,
      persistentHitRate: `${persistentHitRate}%`,
      totalHitRate: `${totalHitRate}%`
    }
  }

  /**
   * 清空所有缓存
   */
  async clear() {
    this.memoryCache.clear()

    if (this.options.enablePersistent) {
      const prefix = this.options.storagePrefix
      const keysToRemove = []

      for (let i = 0; i < localStorage.length; i++) {
        const key = localStorage.key(i)
        if (key && key.startsWith(prefix)) {
          keysToRemove.push(key)
        }
      }

      keysToRemove.forEach(key => localStorage.removeItem(key))
    }

    // 重置统计
    this.stats = {
      memoryHits: 0,
      persistentHits: 0,
      misses: 0,
      totalRequests: 0,
      cacheSize: 0,
      lastCleanup: Date.now()
    }
  }

  /**
   * 强制清理特定记录的缓存
   * @param {Array} recordIds 要清理的记录ID数组
   */
  async forceCleanRecords(recordIds) {
    if (!recordIds || recordIds.length === 0) return

    let clearedCount = 0
    const clearedKeys = []

    // 清理内存缓存
    for (const [key, value] of this.memoryCache.entries()) {
      if (recordIds.some(id => key.includes(id))) {
        this.memoryCache.delete(key)
        clearedKeys.push(`memory:${key}`)
        clearedCount++
      }
    }

    // 清理持久化缓存
    if (this.options.enablePersistent) {
      const prefix = this.options.storagePrefix
      for (let i = localStorage.length - 1; i >= 0; i--) {
        const key = localStorage.key(i)
        if (key && key.startsWith(prefix)) {
          const cacheKey = key.substring(prefix.length)
          if (recordIds.some(id => cacheKey.includes(id))) {
            localStorage.removeItem(key)
            clearedKeys.push(`persistent:${key}`)
            clearedCount++
          }
        }
      }
    }

    console.log(`[EnhancedCacheManager] 强制清理完成: 删除了 ${clearedCount} 个缓存条目`)
    console.log(`[EnhancedCacheManager] 清理的键:`, clearedKeys)

    return { clearedCount, clearedKeys }
  }

  /**
   * 工具方法：数组分块
   */
  chunkArray(array, size) {
    const chunks = []
    for (let i = 0; i < array.length; i += size) {
      chunks.push(array.slice(i, i + size))
    }
    return chunks
  }

  /**
   * 工具方法：延迟
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }
}

// 创建默认实例
export const enhancedCacheManager = new EnhancedCacheManager({
  storagePrefix: 'hay_pet_photo_cache_',
  memoryTimeout: 10 * 60 * 1000, // 10分钟内存缓存
  persistentTimeout: 7 * 24 * 60 * 60 * 1000, // 7天持久化缓存
  maxMemorySize: 500,
  maxPersistentSize: 2000,
  batchSize: 8,
  preloadCount: 15
})
