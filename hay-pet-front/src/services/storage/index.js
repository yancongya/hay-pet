/**
 * 存储服务初始化
 * 统一使用123云盘作为存储后端
 */

import { storageManager } from './StorageManager.js'
import CloudPan123Storage from './CloudPan123Storage.js'
import { BinfenCloudS3Storage } from './BinfenCloudS3Storage.js'
import { globalSettings } from '@/utils/settings.js'

// 存储管理器实例
export { storageManager }

// 存储策略类
export { CloudPan123Storage, BinfenCloudS3Storage }

/**
 * 初始化存储管理器
 * 支持多种存储后端
 */
export const initializeStorageManager = () => {
  try {
    console.log('[StorageInit] 开始初始化存储管理器')
    console.log('[StorageInit] 全局设置:', globalSettings.storage)
    
    let hasValidStrategy = false
    
    // 注册123云盘存储策略
    const cloudPan123Config = globalSettings.storage?.cloudPan123
    console.log('[StorageInit] 123云盘配置:', cloudPan123Config)
    if (cloudPan123Config?.clientId && cloudPan123Config?.clientSecret) {
      const cloudPan123Storage = new CloudPan123Storage(cloudPan123Config)
      storageManager.registerStrategy('123pan', cloudPan123Storage)
      console.log('[StorageInit] 123云盘存储策略注册成功')
      hasValidStrategy = true
    } else {
      console.warn('[StorageInit] 123云盘配置不完整，跳过注册')
    }
    
    // 注册缤纷云存储策略
    const binfenS3Config = globalSettings.storage?.binfenS3
    console.log('[StorageInit] 缤纷云配置:', binfenS3Config)
    if (binfenS3Config?.accessKeyId && binfenS3Config?.secretAccessKey && binfenS3Config?.endpoint && binfenS3Config?.bucket) {
      const binfenStorage = new BinfenCloudS3Storage(binfenS3Config)
      storageManager.registerStrategy('binfen', binfenStorage)
      storageManager.registerStrategy('binfencloud', binfenStorage) // 兼容性别名
      console.log('[StorageInit] 缤纷云存储策略注册成功')
      hasValidStrategy = true
    } else {
      console.warn('[StorageInit] 缤纷云配置不完整，跳过注册')
    }
    
    // 设置默认策略
    const configuredProvider = globalSettings.storage?.provider
    console.log('[StorageInit] 配置的默认提供商:', configuredProvider)
    if (configuredProvider && storageManager.getAvailableStrategies().includes(configuredProvider)) {
      storageManager.setDefaultStrategy(configuredProvider)
      console.log(`[StorageInit] 设置默认存储策略: ${configuredProvider}`)
    } else if (hasValidStrategy) {
      // 如果没有配置默认策略，优先使用缤纷云，其次123云盘
      const strategies = storageManager.getAvailableStrategies()
      console.log('[StorageInit] 自动选择默认策略，可用策略:', strategies)
      if (strategies.includes('binfen')) {
        storageManager.setDefaultStrategy('binfen')
        console.log('[StorageInit] 自动设置默认存储策略: binfen')
      } else if (strategies.includes('123pan')) {
        storageManager.setDefaultStrategy('123pan')
        console.log('[StorageInit] 自动设置默认存储策略: 123pan')
      }
    }
    
    console.log('[StorageInit] 最终默认策略:', storageManager.getDefaultStrategy())
    console.log('[StorageInit] 所有注册的策略:', storageManager.getAvailableStrategies())
    
    if (hasValidStrategy) {
      console.log('[StorageInit] 存储管理器初始化成功')
      console.log('[StorageInit] 可用策略:', storageManager.getAvailableStrategies())
      console.log('[StorageInit] 默认策略:', storageManager.getDefaultStrategy())
      return true
    } else {
      console.warn('[StorageInit] 没有可用的存储策略，请先配置存储凭证')
      return false
    }
  } catch (error) {
    console.error('[StorageInit] 存储管理器初始化失败:', error)
    return false
  }
}

/**
 * 重新配置存储管理器
 * 当存储设置发生变化时调用
 */
export const reconfigureStorageManager = () => {
  try {
    // 清除现有策略和缓存
    storageManager.clearCache()
    
    // 重新初始化所有策略
    return initializeStorageManager()
  } catch (error) {
    console.error('存储管理器重新配置失败:', error)
    return false
  }
}

/**
 * 获取当前存储策略信息
 */
export const getCurrentStorageInfo = () => {
  try {
    const defaultStrategy = storageManager.getDefaultStrategy()
    const availableStrategies = storageManager.getAvailableStrategies()
    const strategyStats = storageManager.getStrategyStats()

    return {
      current: defaultStrategy || '123pan',
      available: availableStrategies,
      stats: strategyStats,
      isConfigured: availableStrategies.includes('123pan')
    }
  } catch (error) {
    console.error('获取存储策略信息失败:', error)
    return {
      current: '123pan',
      available: [],
      stats: {},
      isConfigured: false
    }
  }
}

/**
 * 测试所有存储策略连接
 */
export const testAllStorageConnections = async () => {
  try {
    const results = await storageManager.testAllConnections()
    return results
  } catch (error) {
    console.error('测试存储连接失败:', error)
    return {}
  }
}

/**
 * 上传文件的便捷方法
 * @param {File} file 文件对象
 * @param {Object} options 上传选项
 */
export const uploadFile = async (file, options = {}) => {
  try {
    const result = await storageManager.upload(file, options)
    return result
  } catch (error) {
    console.error('文件上传失败:', error)
    throw error
  }
}

/**
 * 删除文件的便捷方法
 * @param {string} path 文件路径
 * @param {string} storageType 存储类型
 */
export const deleteFile = async (path, storageType = null) => {
  try {
    const result = await storageManager.delete(path, storageType)
    return result
  } catch (error) {
    console.error('文件删除失败:', error)
    throw error
  }
}

/**
 * 获取文件URL的便捷方法
 * @param {string} path 文件路径
 * @param {string} storageType 存储类型
 */
export const getFileUrl = async (path, storageType = null) => {
  try {
    const url = await storageManager.getUrl(path, storageType)
    return url
  } catch (error) {
    console.error('获取文件URL失败:', error)
    throw error
  }
}

/**
 * 存储策略常量
 */
export const STORAGE_TYPE = '123pan'

/**
 * 存储策略标签
 */
export const STORAGE_LABEL = '123云盘'

/**
 * 默认配置
 */
export const DEFAULT_STORAGE_CONFIG = {
  maxFileSize: 50 * 1024 * 1024, // 50MB
  allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp'],
  retryTimes: 3,
  retryDelay: 1000
}

// 导出默认实例
export default storageManager
