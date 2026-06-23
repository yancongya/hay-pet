/**
 * 图片元数据管理器
 * 实现图片元数据的本地存储、批量获取、智能预取
 * 减少存储桶访问频率，优化性能和成本
 */

import { supabase } from '@/utils/supabase.js'
import { enhancedCacheManager } from '../cache/EnhancedCacheManager.js'

export class PhotoMetadataManager {
  constructor(options = {}) {
    this.options = {
      // 缓存配置
      metadataCacheTimeout: options.metadataCacheTimeout || 24 * 60 * 60 * 1000, // 24小时
      urlCacheTimeout: options.urlCacheTimeout || 7 * 24 * 60 * 60 * 1000, // 7天
      
      // 批量处理配置
      batchSize: options.batchSize || 20,
      preloadSize: options.preloadSize || 50,
      
      // 存储配置
      storagePrefix: options.storagePrefix || 'hay_pet_metadata_',
      enablePersistent: options.enablePersistent !== false,
      
      // 智能预取配置
      enableSmartPreload: options.enableSmartPreload !== false,
      preloadThreshold: options.preloadThreshold || 0.7, // 滚动到70%时预加载
      
      ...options
    }

    // 缓存管理器
    this.metadataCache = new Map() // 内存元数据缓存
    this.urlCache = enhancedCacheManager // 复用URL缓存
    
    // 预取队列
    this.preloadQueue = new Set()
    this.isPreloading = false
    
    // 性能统计
    this.stats = {
      metadataRequests: 0,
      metadataCacheHits: 0,
      urlRequests: 0,
      urlCacheHits: 0,
      batchRequests: 0,
      preloadRequests: 0,
      errors: 0
    }

    // 初始化
    this.init()
  }

  /**
   * 初始化管理器
   */
  async init() {
    // 加载持久化的元数据
    if (this.options.enablePersistent) {
      await this.loadPersistedMetadata()
    }
    
    // 启动定期清理
    this.startPeriodicCleanup()
  }

  /**
   * 获取宠物的所有照片元数据
   * @param {string} petId 宠物ID
   * @param {Object} options 选项
   * @returns {Promise<Array>} 照片元数据数组
   */
  async getPhotoMetadata(petId, options = {}) {
    const {
      forceRefresh = false,
      includeUrls = true,
      enablePreload = true
    } = options

    this.stats.metadataRequests++
    const cacheKey = `metadata_${petId}`

    // 1. 检查缓存
    if (!forceRefresh) {
      const cached = await this.getCachedMetadata(cacheKey)
      if (cached) {
        this.stats.metadataCacheHits++
        
        // 异步更新URL缓存
        if (includeUrls) {
          this.updateUrlsInBackground(cached)
        }
        
        return cached
      }
    }

    try {
      // 2. 从数据库获取元数据
      const { data, error } = await supabase
        .from('photos')
        .select(`
          id,
          name,
          url,
          storage_type,
          storage_path,
          size,
          type,
          media_type,
          file_id,
          is_favorite,
          caption,
          description,
          taken_at,
          created_at,
          updated_at,
          photo_category_relations (
            photo_categories (
              id,
              name,
              color
            )
          )
        `)
        .eq('pet_id', petId)
        .order('created_at', { ascending: false })

      if (error) throw error

      // 3. 处理数据结构
      const processedPhotos = (data || []).map(photo => ({
        ...photo,
        tags: photo.photo_category_relations?.map(relation => relation.photo_categories) || []
      }))

      // 4. 缓存元数据
      await this.cacheMetadata(cacheKey, processedPhotos)

      // 5. 批量获取URL（如果需要）
      if (includeUrls && processedPhotos.length > 0) {
        await this.batchUpdateUrls(processedPhotos)
      }

      // 6. 智能预加载
      if (enablePreload && this.options.enableSmartPreload) {
        this.scheduleSmartPreload(processedPhotos)
      }

      return processedPhotos

    } catch (error) {
      this.stats.errors++
      console.error('获取照片元数据失败:', error)
      throw error
    }
  }

  /**
   * 批量更新照片URL
   * @param {Array} photos 照片数组
   * @returns {Promise<Array>} 包含URL的照片数组
   */
  async batchUpdateUrls(photos) {
    if (!photos || photos.length === 0) return photos

    this.stats.batchRequests++
    
    // 1. 准备缓存键
    const urlCacheKeys = photos.map(photo => 
      `photo_${photo.id}_${photo.storage_type || 'supabase'}`
    )

    // 2. 批量检查URL缓存
    const cachedUrls = await this.urlCache.getBatch(urlCacheKeys)
    
    // 3. 分离已缓存和未缓存的照片
    const uncachedPhotos = []
    const urlUpdates = []

    for (let i = 0; i < photos.length; i++) {
      const photo = photos[i]
      const cacheKey = urlCacheKeys[i]
      const cachedUrl = cachedUrls.get(cacheKey)
      
      if (cachedUrl) {
        photo.displayUrl = cachedUrl
        this.stats.urlCacheHits++
      } else {
        uncachedPhotos.push({ photo, index: i })
      }
    }

    // 4. 分批获取未缓存的URL
    if (uncachedPhotos.length > 0) {
      await this.processBatchUrls(uncachedPhotos, photos)
    }

    return photos
  }

  /**
   * 分批处理URL获取
   */
  async processBatchUrls(uncachedPhotos, allPhotos) {
    const batchSize = this.options.batchSize
    
    for (let i = 0; i < uncachedPhotos.length; i += batchSize) {
      const batch = uncachedPhotos.slice(i, i + batchSize)
      
      const batchPromises = batch.map(async ({ photo, index }) => {
        try {
          this.stats.urlRequests++
          const url = await this.getPhotoUrl(photo)
          
          if (url) {
            photo.displayUrl = url
            allPhotos[index] = photo
            
            // 缓存URL
            const cacheKey = `photo_${photo.id}_${photo.storage_type || 'supabase'}`
            await this.urlCache.set(cacheKey, url, {
              photoId: photo.id,
              storageType: photo.storage_type || 'supabase'
            })
          }
        } catch (error) {
          this.stats.errors++
          console.warn(`获取照片 ${photo.id} URL失败:`, error)
          photo.displayUrl = photo.url // 降级处理
        }
      })

      await Promise.all(batchPromises)
      
      // 避免过于频繁的请求
      if (i + batchSize < uncachedPhotos.length) {
        await this.delay(100)
      }
    }
  }

  /**
   * 智能预加载调度
   */
  scheduleSmartPreload(photos) {
    if (this.isPreloading || photos.length === 0) return

    // 异步预加载，不阻塞主流程
    setTimeout(async () => {
      try {
        await this.smartPreload(photos)
      } catch (error) {
        console.warn('智能预加载失败:', error)
      }
    }, 500)
  }

  /**
   * 智能预加载实现
   */
  async smartPreload(photos) {
    if (this.isPreloading) return

    this.isPreloading = true
    this.stats.preloadRequests++

    try {
      // 1. 选择预加载的照片（最新的N张）
      const preloadPhotos = photos.slice(0, this.options.preloadSize)
      
      // 2. 过滤已缓存的照片
      const uncachedPhotos = []
      for (const photo of preloadPhotos) {
        const cacheKey = `photo_${photo.id}_${photo.storage_type || 'supabase'}`
        const cached = await this.urlCache.get(cacheKey)
        if (!cached) {
          uncachedPhotos.push(photo)
        }
      }

      // 3. 分批预加载
      if (uncachedPhotos.length > 0) {
        await this.processBatchUrls(
          uncachedPhotos.map((photo, index) => ({ photo, index })),
          uncachedPhotos
        )
      }

    } finally {
      this.isPreloading = false
    }
  }

  /**
   * 获取单个照片URL
   */
  async getPhotoUrl(photo) {
    // 为了避免循环依赖，这里实现简化版本
    // 根据storage_type返回正确的URL
    switch (photo.storage_type) {
      case 'supabase':
      default:
        return photo.url
      case '123pan':
      case 'binfen':
      case 'binfencloud':
        // 对于云存储，暂时返回原URL作为降级处理
        // 实际的URL获取应该由CompatibilityAdapter处理
        return photo.url
    }
  }

  /**
   * 缓存元数据
   */
  async cacheMetadata(key, metadata) {
    const cacheData = {
      data: metadata,
      timestamp: Date.now(),
      version: 1
    }

    // 内存缓存
    this.metadataCache.set(key, cacheData)

    // 持久化缓存
    if (this.options.enablePersistent) {
      try {
        const storageKey = this.options.storagePrefix + key
        localStorage.setItem(storageKey, JSON.stringify(cacheData))
      } catch (error) {
        console.warn('持久化元数据缓存失败:', error)
      }
    }
  }

  /**
   * 获取缓存的元数据
   */
  async getCachedMetadata(key) {
    // 1. 检查内存缓存
    const memoryCache = this.metadataCache.get(key)
    if (memoryCache && this.isValidCache(memoryCache, this.options.metadataCacheTimeout)) {
      return memoryCache.data
    }

    // 2. 检查持久化缓存
    if (this.options.enablePersistent) {
      try {
        const storageKey = this.options.storagePrefix + key
        const cached = localStorage.getItem(storageKey)
        
        if (cached) {
          const data = JSON.parse(cached)
          if (this.isValidCache(data, this.options.metadataCacheTimeout)) {
            // 提升到内存缓存
            this.metadataCache.set(key, data)
            return data.data
          }
        }
      } catch (error) {
        console.warn('读取持久化元数据缓存失败:', error)
      }
    }

    return null
  }

  /**
   * 检查缓存是否有效
   */
  isValidCache(cacheData, timeout) {
    return cacheData && (Date.now() - cacheData.timestamp) < timeout
  }

  /**
   * 后台更新URL
   */
  updateUrlsInBackground(photos) {
    setTimeout(async () => {
      try {
        await this.batchUpdateUrls(photos)
      } catch (error) {
        console.warn('后台更新URL失败:', error)
      }
    }, 100)
  }

  /**
   * 加载持久化的元数据
   */
  async loadPersistedMetadata() {
    try {
      const prefix = this.options.storagePrefix
      const loadedCount = 0
      
      for (let i = 0; i < localStorage.length; i++) {
        const key = localStorage.key(i)
        if (key && key.startsWith(prefix)) {
          try {
            const data = JSON.parse(localStorage.getItem(key))
            if (this.isValidCache(data, this.options.metadataCacheTimeout)) {
              const cacheKey = key.substring(prefix.length)
              this.metadataCache.set(cacheKey, data)
            } else {
              // 删除过期的缓存
              localStorage.removeItem(key)
            }
          } catch (error) {
            // 删除损坏的缓存
            localStorage.removeItem(key)
          }
        }
      }

      if (loadedCount > 0) {
        console.log(`元数据缓存预热完成，加载了 ${loadedCount} 个条目`)
      }
    } catch (error) {
      console.warn('加载持久化元数据失败:', error)
    }
  }

  /**
   * 启动定期清理
   */
  startPeriodicCleanup() {
    setInterval(() => {
      this.cleanupExpiredCache()
    }, 30 * 60 * 1000) // 每30分钟清理一次
  }

  /**
   * 清理过期缓存
   */
  cleanupExpiredCache() {
    // 清理内存缓存
    for (const [key, data] of this.metadataCache.entries()) {
      if (!this.isValidCache(data, this.options.metadataCacheTimeout)) {
        this.metadataCache.delete(key)
      }
    }

    // 清理持久化缓存
    if (this.options.enablePersistent) {
      const prefix = this.options.storagePrefix
      const keysToRemove = []
      
      for (let i = 0; i < localStorage.length; i++) {
        const key = localStorage.key(i)
        if (key && key.startsWith(prefix)) {
          try {
            const data = JSON.parse(localStorage.getItem(key))
            if (!this.isValidCache(data, this.options.metadataCacheTimeout)) {
              keysToRemove.push(key)
            }
          } catch (error) {
            keysToRemove.push(key)
          }
        }
      }
      
      keysToRemove.forEach(key => localStorage.removeItem(key))
    }
  }

  /**
   * 获取性能统计
   */
  getStats() {
    const metadataHitRate = this.stats.metadataRequests > 0
      ? ((this.stats.metadataCacheHits / this.stats.metadataRequests) * 100).toFixed(2)
      : '0.00'

    const urlHitRate = this.stats.urlRequests > 0
      ? ((this.stats.urlCacheHits / this.stats.urlRequests) * 100).toFixed(2)
      : '0.00'

    return {
      ...this.stats,
      metadataHitRate: `${metadataHitRate}%`,
      urlHitRate: `${urlHitRate}%`,
      cacheSize: this.metadataCache.size
    }
  }

  /**
   * 清空所有缓存
   */
  async clearAllCache() {
    // 清空内存缓存
    this.metadataCache.clear()
    
    // 清空持久化缓存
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
      metadataRequests: 0,
      metadataCacheHits: 0,
      urlRequests: 0,
      urlCacheHits: 0,
      batchRequests: 0,
      preloadRequests: 0,
      errors: 0
    }
  }

  /**
   * 延迟工具方法
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }
}

// 创建默认实例
export const photoMetadataManager = new PhotoMetadataManager({
  metadataCacheTimeout: 24 * 60 * 60 * 1000, // 24小时
  urlCacheTimeout: 7 * 24 * 60 * 60 * 1000, // 7天
  batchSize: 15,
  preloadSize: 30,
  enableSmartPreload: true,
  preloadThreshold: 0.7
})
