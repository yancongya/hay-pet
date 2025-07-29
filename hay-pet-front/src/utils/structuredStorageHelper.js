/**
 * 结构化存储辅助工具
 * 简化结构化存储的使用，提供统一的接口
 */

import { StructuredStorageManager } from '@/services/storage/StructuredStorageManager.js'
import { storageManager } from '@/services/storage/StorageManager.js'
import { globalSettings } from '@/utils/settings.js'

/**
 * 检查是否应该使用结构化存储
 * @returns {boolean} 是否使用结构化存储
 */
export function shouldUseStructuredStorage() {
  return globalSettings?.storage?.provider === '123pan' && 
         globalSettings?.storage?.cloudPan123?.useStructuredStorage !== false
}

/**
 * 获取结构化存储管理器实例
 * @returns {StructuredStorageManager|null} 结构化存储管理器
 */
export function getStructuredStorageManager() {
  if (!shouldUseStructuredStorage()) {
    return null
  }
  
  const config = globalSettings.storage?.cloudPan123
  if (!config?.clientId || !config?.clientSecret) {
    console.warn('123云盘配置不完整，无法使用结构化存储')
    return null
  }
  
  return new StructuredStorageManager(config)
}

/**
 * 统一的文件上传接口
 * 自动选择使用结构化存储或传统存储
 * @param {File} file 文件对象
 * @param {Object} options 上传选项
 * @param {string} options.petID 宠物ID
 * @param {string} options.petName 宠物名称
 * @param {string} options.dataTable 数据表名称
 * @param {string} options.userId 用户ID（传统存储使用）
 * @param {Function} options.onProgress 进度回调
 * @returns {Promise<Object>} 上传结果
 */
export async function uploadFile(file, options) {
  const { petID, petName, dataTable, userId, onProgress } = options
  
  if (shouldUseStructuredStorage()) {
    // 使用结构化存储
    const structuredManager = getStructuredStorageManager()
    
    if (!structuredManager) {
      throw new Error('结构化存储管理器初始化失败')
    }
    
    const result = await structuredManager.uploadFile(file, {
      petID: petID,
      petName: petName,
      dataTable: dataTable,
      onProgress: onProgress
    })
    
    if (!result.success) {
      throw new Error(result.message)
    }
    
    // 转换为统一格式
    return {
      url: result.data.downloadUrl,
      path: result.data.storagePath,
      storage_type: '123pan',
      fileId: result.data.fileID,
      strategy: '123pan',
      structured: true,
      folderID: result.data.folderID
    }
  } else {
    // 使用传统存储
    const uploadOptions = {
      petId: petID,
      userId: userId,
      strategy: globalSettings?.storage?.provider || 'supabase'
    }
    
    const result = await storageManager.upload(file, uploadOptions)
    
    return {
      ...result,
      structured: false
    }
  }
}

/**
 * 批量上传文件
 * @param {Array} files 文件列表
 * @param {Object} options 上传选项
 * @returns {Promise<Object>} 批量上传结果
 */
export async function batchUploadFiles(files, options) {
  const { petID, petName, dataTable, userId, onProgress, onFileComplete } = options
  
  if (shouldUseStructuredStorage()) {
    // 使用结构化存储的批量上传
    const structuredManager = getStructuredStorageManager()
    
    if (!structuredManager) {
      throw new Error('结构化存储管理器初始化失败')
    }
    
    return await structuredManager.batchUploadFiles(files, {
      petID: petID,
      petName: petName,
      dataTable: dataTable,
      onProgress: onProgress,
      onFileComplete: onFileComplete
    })
  } else {
    // 使用传统存储的批量上传
    const results = []
    let completedCount = 0
    
    for (const file of files) {
      try {
        const uploadResult = await uploadFile(file, {
          petID: petID,
          petName: petName,
          dataTable: dataTable,
          userId: userId,
          onProgress: (progress) => {
            if (onProgress) {
              onProgress({
                fileIndex: completedCount,
                totalFiles: files.length,
                fileProgress: progress,
                fileName: file.name
              })
            }
          }
        })
        
        results.push({
          file: file,
          result: { success: true, data: uploadResult },
          success: true
        })
        
        if (onFileComplete) {
          onFileComplete({
            file: file,
            result: { success: true, data: uploadResult },
            completedCount: completedCount + 1,
            totalFiles: files.length
          })
        }
        
      } catch (error) {
        results.push({
          file: file,
          result: { success: false, message: error.message },
          success: false
        })
      }
      
      completedCount++
    }
    
    const successCount = results.filter(r => r.success).length
    const failedCount = results.length - successCount
    
    return {
      success: failedCount === 0,
      data: {
        results: results,
        summary: {
          total: files.length,
          success: successCount,
          failed: failedCount
        }
      },
      message: `批量上传完成: ${successCount} 成功, ${failedCount} 失败`
    }
  }
}

/**
 * 初始化宠物存储结构
 * @param {Object} pet 宠物信息
 * @returns {Promise<Object>} 初始化结果
 */
export async function initializePetStorage(pet) {
  if (!shouldUseStructuredStorage()) {
    return {
      success: true,
      message: '当前不使用结构化存储，无需初始化'
    }
  }
  
  const structuredManager = getStructuredStorageManager()
  
  if (!structuredManager) {
    return {
      success: false,
      message: '结构化存储管理器初始化失败'
    }
  }
  
  return await structuredManager.initializePetStorage(pet)
}

/**
 * 获取宠物存储统计信息
 * @param {string} petID 宠物ID
 * @param {string} petName 宠物名称
 * @returns {Promise<Object>} 统计信息
 */
export async function getPetStorageStats(petID, petName) {
  if (!shouldUseStructuredStorage()) {
    return {
      success: false,
      message: '当前不使用结构化存储'
    }
  }
  
  const structuredManager = getStructuredStorageManager()
  
  if (!structuredManager) {
    return {
      success: false,
      message: '结构化存储管理器初始化失败'
    }
  }
  
  return await structuredManager.getPetStorageStats(petID, petName)
}

/**
 * 获取支持的数据表类型
 * @returns {Array} 数据表类型列表
 */
export function getSupportedDataTables() {
  const structuredManager = getStructuredStorageManager()
  
  if (!structuredManager) {
    return []
  }
  
  return structuredManager.getSupportedDataTables()
}

/**
 * 根据上下文自动推断数据表类型
 * @param {string} context 上下文（如页面路径、组件名等）
 * @returns {string} 数据表名称
 */
export function inferDataTableFromContext(context) {
  const contextMap = {
    'photo': 'photos',
    'gallery': 'photos',
    'album': 'photos',
    'expense': 'expense_records',
    'cost': 'expense_records',
    'health': 'health_records',
    'medical': 'health_records',
    'event': 'event_records',
    'avatar': 'pets',
    'profile': 'pets',
    'document': 'documents'
  }
  
  const lowerContext = context.toLowerCase()
  
  for (const [key, dataTable] of Object.entries(contextMap)) {
    if (lowerContext.includes(key)) {
      return dataTable
    }
  }
  
  // 默认返回photos
  return 'photos'
}

/**
 * 验证存储配置
 * @returns {Promise<Object>} 验证结果
 */
export async function validateStorageConfig() {
  if (!shouldUseStructuredStorage()) {
    return {
      success: true,
      message: '当前使用传统存储，无需验证结构化存储配置'
    }
  }
  
  const structuredManager = getStructuredStorageManager()
  
  if (!structuredManager) {
    return {
      success: false,
      message: '结构化存储管理器初始化失败'
    }
  }
  
  return await structuredManager.validateStorageConfig()
}

/**
 * 清除所有缓存
 */
export function clearAllCache() {
  const structuredManager = getStructuredStorageManager()
  
  if (structuredManager) {
    structuredManager.clearAllCache()
  }
}

/**
 * 获取存储类型显示名称
 * @param {string} storageType 存储类型
 * @returns {string} 显示名称
 */
export function getStorageTypeDisplayName(storageType) {
  const typeMap = {
    '123pan': '123云盘存储',
    'structured': '结构化存储'
  }

  return typeMap[storageType] || '123云盘存储'
}
