/**
 * 存储服务初始化
 * 统一使用123云盘作为存储后端
 */

import { storageManager } from './StorageManager.js'
import CloudPan123Storage from './CloudPan123Storage.js'
import { globalSettings } from '@/utils/settings.js'

// 存储管理器实例
export { storageManager }

// 存储策略类
export { CloudPan123Storage }

/**
 * 初始化存储管理器
 * 统一使用123云盘作为存储后端
 */
export const initializeStorageManager = () => {
  try {
    // 注册123云盘存储策略
    const cloudPan123Config = globalSettings.storage?.cloudPan123
    if (cloudPan123Config?.clientId && cloudPan123Config?.clientSecret) {
      const cloudPan123Storage = new CloudPan123Storage(cloudPan123Config)
      storageManager.registerStrategy('123pan', cloudPan123Storage)
      storageManager.setDefaultStrategy('123pan')

      console.log('123云盘存储管理器初始化成功')
      console.log('存储配置:', cloudPan123Config)
      return true
    } else {
      console.warn('123云盘配置不完整，请先配置API凭证')
      return false
    }
  } catch (error) {
    console.error('存储管理器初始化失败:', error)
    return false
  }
}

/**
 * 重新配置存储管理器
 * 当123云盘设置发生变化时调用
 */
export const reconfigureStorageManager = () => {
  try {
    // 清除现有策略
    storageManager.clearCache()

    // 重新注册123云盘策略
    const cloudPan123Config = globalSettings.storage?.cloudPan123
    if (cloudPan123Config?.clientId && cloudPan123Config?.clientSecret) {
      const cloudPan123Storage = new CloudPan123Storage(cloudPan123Config)
      storageManager.registerStrategy('123pan', cloudPan123Storage)
      storageManager.setDefaultStrategy('123pan')

      console.log('123云盘存储管理器重新配置成功')
      return true
    } else {
      console.warn('123云盘配置不完整，无法重新配置')
      return false
    }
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
