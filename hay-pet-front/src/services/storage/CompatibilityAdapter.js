/**
 * 存储兼容性适配器
 * 处理新旧数据的URL获取，确保现有图片正常显示
 */

import { storageManager } from './StorageManager.js'
import { supabase } from '@/utils/supabase.js'

export class CompatibilityAdapter {
  constructor() {
    this.cache = new Map()
    this.cacheTimeout = 5 * 60 * 1000 // 5分钟缓存
  }

  /**
   * 统一的图片访问接口
   * @param {Object} photo 照片对象
   * @returns {Promise<string>} 图片URL
   */
  async getPhotoUrl(photo) {
    if (!photo) {
      console.log('[CompatibilityAdapter] getPhotoUrl: photo为空')
      return null
    }

    console.log('[CompatibilityAdapter] getPhotoUrl 开始处理照片:', {
      id: photo.id,
      storage_type: photo.storage_type,
      storage_path: photo.storage_path,
      url: photo.url
    })

    const cacheKey = `photo_${photo.id}_${photo.storage_type || 'supabase'}`
    
    // 检查缓存
    const cached = this.getCachedUrl(cacheKey)
    if (cached) {
      console.log('[CompatibilityAdapter] 使用缓存URL:', cached)
      return cached
    }

    let url = null

    try {
      // 根据storage_type返回正确的URL
      console.log('[CompatibilityAdapter] 根据storage_type处理:', photo.storage_type)
      switch (photo.storage_type) {
        case '123pan':
          console.log('[CompatibilityAdapter] 使用123pan策略获取URL, path:', photo.storage_path)
          // 使用StorageManager获取123云盘URL
          url = await storageManager.getUrl(photo.storage_path, '123pan')
          console.log('[CompatibilityAdapter] 123pan URL获取结果:', url)
          break
        case 'binfen':
        case 'binfencloud':
          console.log('[CompatibilityAdapter] 使用缤纷云策略获取URL, path:', photo.storage_path)
          // 使用StorageManager获取缤纷云URL
          url = await storageManager.getUrl(photo.storage_path, 'binfen')
          console.log('[CompatibilityAdapter] 缤纷云URL获取结果:', url)
          break
        case 'supabase':
        default:
          console.log('[CompatibilityAdapter] 使用Supabase存储，直接返回原URL:', photo.url)
          // 对于Supabase存储，直接使用已有的URL
          url = photo.url
          break
      }

      console.log('[CompatibilityAdapter] 最终获取的URL:', url)
      // 缓存URL
      this.cacheUrl(cacheKey, url)
      return url

    } catch (error) {
      console.error('[CompatibilityAdapter] 获取图片URL失败:', error)
      console.log('[CompatibilityAdapter] 降级处理，返回原始URL:', photo.url)
      // 降级处理：返回原始URL
      return photo.url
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
      console.error('获取头像URL失败:', error)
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
      console.error(`删除${type === 'photo' ? '照片' : '头像'}失败:`, error)
      throw error
    }
  }

  /**
   * 批量获取图片URL
   * @param {Array} photos 照片数组
   * @returns {Promise<Array>} 包含URL的照片数组
   */
  async batchGetPhotoUrls(photos) {
    console.log('[CompatibilityAdapter] batchGetPhotoUrls 开始处理照片数组:', photos?.length || 0, '张照片')
    if (!photos || photos.length === 0) {
      console.log('[CompatibilityAdapter] 照片数组为空，返回空数组')
      return []
    }

    console.log('[CompatibilityAdapter] 照片详情:', photos.map(p => ({
      id: p.id,
      storage_type: p.storage_type,
      storage_path: p.storage_path,
      url: p.url
    })))

    const promises = photos.map(async (photo, index) => {
      console.log(`[CompatibilityAdapter] 处理第${index + 1}张照片:`, photo.id)
      const url = await this.getPhotoUrl(photo)
      console.log(`[CompatibilityAdapter] 第${index + 1}张照片URL获取完成:`, url)
      return { ...photo, displayUrl: url }
    })

    const results = await Promise.all(promises)
    console.log('[CompatibilityAdapter] batchGetPhotoUrls 完成，结果:', results.map(r => ({
      id: r.id,
      displayUrl: r.displayUrl
    })))
    return results
  }

  /**
   * 获取缓存的URL
   * @param {string} key 缓存键
   * @returns {string|null} 缓存的URL
   */
  getCachedUrl(key) {
    const cached = this.cache.get(key)
    if (cached && Date.now() - cached.timestamp < this.cacheTimeout) {
      return cached.url
    }
    return null
  }

  /**
   * 缓存URL
   * @param {string} key 缓存键
   * @param {string} url URL
   */
  cacheUrl(key, url) {
    this.cache.set(key, {
      url,
      timestamp: Date.now()
    })
  }

  /**
   * 清除缓存
   * @param {string} itemId 项目ID
   * @param {string} type 类型
   */
  clearCache(itemId, type = 'photo') {
    const prefix = type === 'photo' ? 'photo_' : 'avatar_'
    for (const key of this.cache.keys()) {
      if (key.startsWith(`${prefix}${itemId}_`)) {
        this.cache.delete(key)
      }
    }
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
      console.warn('文件访问检查失败:', error)
      return false
    }
  }
}

// 创建全局实例
export const compatibilityAdapter = new CompatibilityAdapter()

export default CompatibilityAdapter
