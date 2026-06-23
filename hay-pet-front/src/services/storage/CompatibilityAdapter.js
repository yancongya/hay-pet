/**
 * 存储兼容性适配器
 * 处理新旧数据的URL获取，确保现有图片正常显示
 */

import { storageManager } from './StorageManager.js'
import { supabase } from '@/utils/supabase.js'
import { enhancedCacheManager } from '../cache/EnhancedCacheManager.js'
import { storageLogger, cacheLogger } from '@/utils/logger.js'

export class CompatibilityAdapter {
  constructor() {
    this.cache = enhancedCacheManager
    this.cacheTimeout = 5 * 60 * 1000 // 5分钟缓存（保留兼容性）

    // 性能统计
    this.stats = {
      urlRequests: 0,
      cacheHits: 0,
      errors: 0,
      batchRequests: 0
    }
  }

  /**
   * 统一的媒体文件访问接口（支持图片和视频）
   * @param {Object} media 媒体对象（照片或视频）
   * @returns {Promise<string>} 媒体文件URL
   */
  async getMediaUrl(media) {
    if (!media) {
      return null
    }

    this.stats.urlRequests++
    const mediaType = media.media_type || 'image'
    const cacheKey = `${mediaType}_${media.id}_${media.storage_type || 'supabase'}`

    // 检查增强缓存
    const cached = await this.cache.get(cacheKey)
    if (cached) {
      this.stats.cacheHits++
      // 确保返回的是字符串而不是对象
      if (typeof cached === 'object' && cached.url) {
        return cached.url
      }
      return cached
    }

    let url = null

    try {
      // 根据storage_type返回正确的URL
      switch (media.storage_type) {
        case '123pan':
          // 使用StorageManager获取123云盘URL
          url = await storageManager.getUrl(media.storage_path, '123pan')
          break
        case 'binfen':
        case 'binfencloud':
          // 使用StorageManager获取缤纷云URL
          url = await storageManager.getUrl(media.storage_path, 'binfen')
          break
        case 'supabase':
        default:
          // 对于Supabase存储，直接使用已有的URL
          url = media.url
          break
      }

      // 使用增强缓存存储URL
      if (url) {
        await this.cache.set(cacheKey, url, {
          mediaId: media.id,
          mediaType: mediaType,
          storageType: media.storage_type || 'supabase'
        })
      }

      return url

    } catch (error) {
      this.stats.errors++
      storageLogger.error('获取媒体URL失败', { mediaId: media.id, mediaType, error: error.message })

      // 对于缤纷云存储，尝试手动构建公共URL作为降级方案
      if (media.storage_type === 'binfen' || media.storage_type === 'binfencloud') {
        try {
          // 从全局设置获取缤纷云配置
          const binfenConfig = window.globalSettings?.storage?.binfenS3;
          if (binfenConfig && binfenConfig.endpoint && binfenConfig.bucket) {
            let cleanEndpoint = binfenConfig.endpoint.replace(/\/$/, '');
            if (!cleanEndpoint.startsWith('http://') && !cleanEndpoint.startsWith('https://')) {
              cleanEndpoint = `https://${cleanEndpoint}`;
            }
            const fallbackUrl = `${cleanEndpoint}/${binfenConfig.bucket}/${media.storage_path}`;
            console.log(`[CompatibilityAdapter] 使用降级URL: ${fallbackUrl}`);
            return fallbackUrl;
          }
        } catch (fallbackError) {
          console.warn('[CompatibilityAdapter] 降级URL生成失败:', fallbackError);
        }
      }

      // 返回原始URL作为最后的降级方案
      return media.url || null
    }
  }

  /**
   * 统一的图片访问接口（向后兼容）
   * @param {Object} photo 照片对象
   * @returns {Promise<string>} 图片URL
   */
  async getPhotoUrl(photo) {
    return this.getMediaUrl(photo)
  }

  /**
   * 统一的视频访问接口
   * @param {Object} video 视频对象
   * @returns {Promise<string>} 视频URL
   */
  async getVideoUrl(video) {
    return this.getMediaUrl(video)
  }

  /**
   * 获取视频缩略图URL
   * @param {Object} video 视频对象
   * @returns {Promise<string>} 缩略图URL
   */
  async getVideoThumbnailUrl(video) {
    if (!video || !video.thumbnail_url) {
      return null
    }

    const cacheKey = `thumbnail_${video.id}_${video.storage_type || 'supabase'}`

    // 检查缓存
    const cached = await this.cache.get(cacheKey)
    if (cached) {
      this.stats.cacheHits++
      return cached
    }

    let url = null

    try {
      // 根据storage_type返回正确的缩略图URL
      switch (video.storage_type) {
        case '123pan':
          url = await storageManager.getUrl(video.thumbnail_path, '123pan')
          break
        case 'binfen':
        case 'binfencloud':
          url = await storageManager.getUrl(video.thumbnail_path, 'binfen')
          break
        case 'supabase':
        default:
          url = video.thumbnail_url
          break
      }

      // 缓存URL
      if (url) {
        await this.cache.set(cacheKey, url, {
          videoId: video.id,
          storageType: video.storage_type || 'supabase'
        })
      }

      return url

    } catch (error) {
      this.stats.errors++
      storageLogger.error('获取视频缩略图URL失败', { videoId: video.id, error: error.message })
      return video.thumbnail_url || null
    }
  }

  /**
   * 统一的头像访问接口
   * @param {Object} pet 宠物对象
   * @returns {Promise<string>} 头像URL
   */
  async getAvatarUrl(pet) {
    if (!pet || !pet.avatar_url) return null

    const cacheKey = `avatar_${pet.id}_${pet.storage_type || 'supabase'}`
    
    // 检查缓存
    const cached = this.getCachedUrl(cacheKey)
    if (cached) {
      return cached
    }

    let url = null

    try {
      // 根据storage_type返回正确的URL
      switch (pet.storage_type) {
        case '123pan':
          // 使用StorageManager获取123云盘URL
          url = await storageManager.getUrl(pet.avatar_path, '123pan')
          break
        case 'binfen':
        case 'binfencloud':
          // 使用StorageManager获取缤纷云URL
          url = await storageManager.getUrl(pet.avatar_path, 'binfen')
          break
        case 'supabase':
        default:
          // 对于Supabase存储，直接使用已有的URL
          url = pet.avatar_url
          break
      }

      // 缓存URL
      this.cacheUrl(cacheKey, url)
      return url

    } catch (error) {
      storageLogger.error('获取头像URL失败', { petId: pet.id, error: error.message })
      // 降级处理：返回原始URL
      return pet.avatar_url
    }
  }

  /**
   * 统一的删除接口
   * @param {Object} item 要删除的项目（照片或宠物）
   * @param {string} type 类型：'photo' 或 'avatar'
   */
  async deleteFile(item, type = 'photo') {
    if (!item) return

    try {
      const storageType = item.storage_type || 'supabase'
      const path = type === 'photo' ? item.storage_path : item.avatar_path

      if (path) {
        await storageManager.delete(path, storageType)
      }

      // 删除数据库记录
      if (type === 'photo') {
        await supabase.from('photos').delete().eq('id', item.id)
      } else {
        // 对于头像，只清空相关字段，不删除宠物记录
        await supabase
          .from('pets')
          .update({ 
            avatar_url: null, 
            avatar_path: null,
            storage_type: 'supabase',
            file_id: null
          })
          .eq('id', item.id)
      }

      // 清除缓存
      this.clearCache(item.id, type)

    } catch (error) {
      storageLogger.error(`删除${type === 'photo' ? '照片' : '头像'}失败`, {
        itemId: item.id,
        type,
        error: error.message
      })
      throw error
    }
  }

  /**
   * 批量获取媒体文件URL（支持图片和视频）
   * @param {Array} mediaItems 媒体文件数组
   * @param {Object} options 选项
   * @returns {Promise<Array>} 包含URL的媒体文件数组
   */
  async batchGetMediaUrls(mediaItems, options = {}) {
    if (!mediaItems || mediaItems.length === 0) {
      return []
    }

    this.stats.batchRequests++
    const {
      batchSize = 8, // 分批处理大小
      enablePreload = true, // 是否启用预加载
      concurrent = true, // 是否并发处理
      includeThumbnails = true // 是否包含视频缩略图
    } = options

    // 1. 准备缓存键
    const cacheKeys = mediaItems.map(item => {
      const mediaType = item.media_type || 'image'
      return `${mediaType}_${item.id}_${item.storage_type || 'supabase'}`
    })

    // 2. 批量检查缓存
    const cachedResults = await this.cache.getBatch(cacheKeys)

    // 3. 分离已缓存和未缓存的媒体项
    const results = []
    const uncachedItems = []
    const uncachedIndexes = []

    for (let i = 0; i < mediaItems.length; i++) {
      const item = mediaItems[i]
      const cacheKey = cacheKeys[i]
      const cachedUrl = cachedResults.get(cacheKey)

      if (cachedUrl) {
        results[i] = { ...item, displayUrl: cachedUrl }
        this.stats.cacheHits++
      } else {
        uncachedItems.push(item)
        uncachedIndexes.push(i)
      }
    }

    // 4. 处理未缓存的媒体项
    if (uncachedItems.length > 0) {
      const uncachedResults = concurrent
        ? await this.processBatchConcurrent(uncachedItems, batchSize, includeThumbnails)
        : await this.processBatchSequential(uncachedItems, batchSize, includeThumbnails)

      // 5. 将结果合并到正确的位置
      for (let i = 0; i < uncachedResults.length; i++) {
        const resultIndex = uncachedIndexes[i]
        results[resultIndex] = uncachedResults[i]
      }
    }

    // 6. 预加载相关媒体（如果启用）
    if (enablePreload && mediaItems.length > 0) {
      this.schedulePreload(mediaItems)
    }

    return results
  }

  /**
   * 并发批量处理媒体文件URL获取
   */
  async processBatchConcurrent(mediaItems, batchSize, includeThumbnails = true) {
    const results = []

    // 分批处理避免过多并发请求
    for (let i = 0; i < mediaItems.length; i += batchSize) {
      const batch = mediaItems.slice(i, i + batchSize)

      const batchPromises = batch.map(async (item) => {
        const mediaUrl = await this.getMediaUrl(item)
        const result = { ...item, displayUrl: mediaUrl }

        // 如果是视频且需要缩略图
        if (includeThumbnails && item.media_type === 'video') {
          try {
            const thumbnailUrl = await this.getVideoThumbnailUrl(item)
            result.thumbnailUrl = thumbnailUrl
          } catch (error) {
            console.warn('获取视频缩略图失败:', error)
          }
        }

        return result
      })

      const batchResults = await Promise.all(batchPromises)
      results.push(...batchResults)

      // 避免过于频繁的请求
      if (i + batchSize < mediaItems.length) {
        await this.delay(50)
      }
    }

    return results
  }

  /**
   * 批量获取图片URL（向后兼容）
   * @param {Array} photos 照片数组
   * @param {Object} options 选项
   * @returns {Promise<Array>} 包含URL的照片数组
   */
  async batchGetPhotoUrls(photos, options = {}) {
    return this.batchGetMediaUrls(photos, { ...options, includeThumbnails: false })
  }

  /**
   * 顺序批量处理媒体文件URL获取
   */
  async processBatchSequential(mediaItems, batchSize, includeThumbnails = true) {
    const results = []

    for (let i = 0; i < mediaItems.length; i += batchSize) {
      const batch = mediaItems.slice(i, i + batchSize)

      for (const item of batch) {
        const mediaUrl = await this.getMediaUrl(item)
        const result = { ...item, displayUrl: mediaUrl }

        // 如果是视频且需要缩略图
        if (includeThumbnails && item.media_type === 'video') {
          try {
            const thumbnailUrl = await this.getVideoThumbnailUrl(item)
            result.thumbnailUrl = thumbnailUrl
          } catch (error) {
            console.warn('获取视频缩略图失败:', error)
          }
        }

        results.push(result)
      }
    }

    return results
  }

  /**
   * 调度预加载任务
   */
  schedulePreload(mediaItems) {
    // 异步预加载，不阻塞主流程
    setTimeout(async () => {
      try {
        // 预加载相关媒体的URL
        const preloadKeys = mediaItems.slice(0, 20).map(item => {
          const mediaType = item.media_type || 'image'
          return `${mediaType}_${item.id}_${item.storage_type || 'supabase'}`
        })

        await this.cache.preload(preloadKeys, async (key) => {
          const [mediaType, itemId] = key.split('_')
          const item = mediaItems.find(p => p.id === itemId)
          return item ? await this.getMediaUrl(item) : null
        })
      } catch (error) {
        cacheLogger.warn('预加载失败', { error: error.message })
      }
    }, 100)
  }

  /**
   * 延迟工具方法
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * 清除缓存
   * @param {string} itemId 项目ID
   * @param {string} type 类型
   */
  async clearCache(itemId, type = 'photo') {
    // 支持多种媒体类型
    const prefixes = []
    if (type === 'photo' || type === 'media') {
      prefixes.push('image_', 'photo_') // 向后兼容
    }
    if (type === 'video' || type === 'media') {
      prefixes.push('video_', 'thumbnail_')
    }
    if (type === 'avatar') {
      prefixes.push('avatar_')
    }

    // 清除增强缓存中的相关条目
    const storageTypes = ['supabase', '123pan', 'binfen', 'binfencloud']
    const keysToRemove = []

    for (const prefix of prefixes) {
      for (const storageType of storageTypes) {
        keysToRemove.push(`${prefix}${itemId}_${storageType}`)
      }
    }

    for (const key of keysToRemove) {
      await this.cache.set(key, null) // 设置为null来标记删除
    }
  }

  /**
   * 批量清除已删除记录的缓存
   * @param {Array} deletedIds 已删除的记录ID数组
   */
  async clearDeletedRecordsCache(deletedIds) {
    if (!deletedIds || deletedIds.length === 0) return

    const prefixes = ['image_', 'photo_', 'video_', 'thumbnail_']
    const storageTypes = ['supabase', '123pan', 'binfen', 'binfencloud']
    const keysToRemove = []

    for (const itemId of deletedIds) {
      for (const prefix of prefixes) {
        for (const storageType of storageTypes) {
          keysToRemove.push(`${prefix}${itemId}_${storageType}`)
        }
      }
    }

    // 批量清除缓存
    for (const key of keysToRemove) {
      await this.cache.set(key, null)
    }

    console.log(`[CompatibilityAdapter] 清除了 ${deletedIds.length} 个已删除记录的缓存`)
  }

  /**
   * 获取性能统计信息
   * @returns {Object} 统计信息
   */
  getStats() {
    const cacheStats = this.cache.getStats()
    const hitRate = this.stats.urlRequests > 0
      ? ((this.stats.cacheHits / this.stats.urlRequests) * 100).toFixed(2)
      : '0.00'

    return {
      // 适配器统计
      urlRequests: this.stats.urlRequests,
      cacheHits: this.stats.cacheHits,
      errors: this.stats.errors,
      batchRequests: this.stats.batchRequests,
      hitRate: `${hitRate}%`,

      // 缓存管理器统计
      ...cacheStats
    }
  }

  /**
   * 重置统计信息
   */
  resetStats() {
    this.stats = {
      urlRequests: 0,
      cacheHits: 0,
      errors: 0,
      batchRequests: 0
    }
  }

  /**
   * 清空所有缓存
   */
  async clearAllCache() {
    await this.cache.clear()
    this.resetStats()
  }

  /**
   * 清除所有缓存
   */
  clearAllCache() {
    this.cache.clear()
  }

  /**
   * 检查文件是否可访问
   * @param {string} url 文件URL
   * @returns {Promise<boolean>} 是否可访问
   */
  async checkFileAccess(url) {
    if (!url) return false

    try {
      const response = await fetch(url, { method: 'HEAD' })
      return response.ok
    } catch (error) {
      storageLogger.warn('文件访问检查失败', { url, error: error.message })
      return false
    }
  }

  /**
   * 检查视频文件是否可播放
   * @param {string} url 视频URL
   * @returns {Promise<boolean>} 是否可播放
   */
  async checkVideoPlayability(url) {
    if (!url) return false

    return new Promise((resolve) => {
      const video = document.createElement('video')
      video.preload = 'metadata'
      video.muted = true

      const cleanup = () => {
        video.remove()
      }

      video.addEventListener('loadedmetadata', () => {
        cleanup()
        resolve(true)
      })

      video.addEventListener('error', () => {
        cleanup()
        resolve(false)
      })

      // 5秒超时
      setTimeout(() => {
        cleanup()
        resolve(false)
      }, 5000)

      video.src = url
    })
  }

  /**
   * 获取视频流信息
   * @param {Object} video 视频对象
   * @returns {Promise<Object>} 视频流信息
   */
  async getVideoStreamInfo(video) {
    if (!video) return null

    try {
      const videoUrl = await this.getVideoUrl(video)
      if (!videoUrl) return null

      const streamInfo = {
        url: videoUrl,
        type: this.getVideoMimeType(videoUrl),
        duration: video.duration || 0,
        resolution: video.resolution || 'unknown',
        codec: video.codec || 'unknown',
        hasAudio: video.has_audio || false,
        fileSize: video.size || 0
      }

      // 检查是否支持HLS或DASH
      if (videoUrl.includes('.m3u8')) {
        streamInfo.type = 'application/x-mpegURL'
        streamInfo.streaming = 'hls'
      } else if (videoUrl.includes('.mpd')) {
        streamInfo.type = 'application/dash+xml'
        streamInfo.streaming = 'dash'
      }

      return streamInfo
    } catch (error) {
      storageLogger.error('获取视频流信息失败', { videoId: video.id, error: error.message })
      return null
    }
  }

  /**
   * 根据URL获取视频MIME类型
   * @param {string} url 视频URL
   * @returns {string} MIME类型
   */
  getVideoMimeType(url) {
    if (!url) return 'video/mp4'

    const extension = url.split('.').pop().toLowerCase().split('?')[0]
    const mimeTypes = {
      'mp4': 'video/mp4',
      'webm': 'video/webm',
      'ogg': 'video/ogg',
      'mov': 'video/quicktime',
      'avi': 'video/x-msvideo',
      'm3u8': 'application/x-mpegURL',
      'mpd': 'application/dash+xml'
    }

    return mimeTypes[extension] || 'video/mp4'
  }

  /**
   * 批量获取视频流信息
   * @param {Array} videos 视频数组
   * @returns {Promise<Array>} 视频流信息数组
   */
  async batchGetVideoStreamInfo(videos) {
    if (!videos || videos.length === 0) return []

    const promises = videos.map(async (video) => {
      try {
        const streamInfo = await this.getVideoStreamInfo(video)
        return { ...video, streamInfo }
      } catch (error) {
        console.warn('获取视频流信息失败:', error)
        return { ...video, streamInfo: null }
      }
    })

    return Promise.all(promises)
  }
}

// 创建全局实例
export const compatibilityAdapter = new CompatibilityAdapter()

export default CompatibilityAdapter
