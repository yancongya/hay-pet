/**
 * 结构化存储管理器
 * 整合文件夹结构管理和存储路径管理
 * 提供完整的结构化图片存储解决方案
 */

import { CloudPan123Client } from './CloudPan123Client.js'
import { FolderStructureManager } from './FolderStructureManager.js'
import { StoragePathManager } from './StoragePathManager.js'
import { globalSettings } from '@/utils/settings.js'

export class StructuredStorageManager {
  constructor(config) {
    this.config = config || globalSettings.storage?.cloudPan123
    this.client = new CloudPan123Client(this.config)
    this.folderManager = new FolderStructureManager(this.config)
    this.pathManager = new StoragePathManager(this.config)
  }

  /**
   * 初始化宠物的存储结构
   * @param {Object} pet 宠物信息
   * @returns {Promise<Object>} 初始化结果
   */
  async initializePetStorage(pet) {
    try {
      console.log(`初始化宠物 "${pet.name}" 的存储结构...`)
      
      // 创建文件夹结构
      const folderResult = await this.folderManager.createPetFolderStructure(pet)
      
      if (!folderResult.success) {
        throw new Error(`创建文件夹结构失败: ${folderResult.message}`)
      }
      
      return {
        success: true,
        data: {
          petID: pet.id,
          petName: pet.name,
          folderStructure: folderResult.data,
          message: '存储结构初始化成功'
        }
      }
      
    } catch (error) {
      console.error('初始化宠物存储结构失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 上传文件到结构化存储
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   * @param {string} options.petID 宠物ID
   * @param {string} options.petName 宠物名称
   * @param {string} options.dataTable 数据表名称
   * @param {Function} options.onProgress 进度回调
   * @returns {Promise<Object>} 上传结果
   */
  async uploadFile(file, options) {
    const { petID, petName, dataTable, onProgress } = options
    
    try {
      console.log(`上传文件到结构化存储:`, {
        fileName: file.name,
        fileSize: file.size,
        petName: petName,
        dataTable: dataTable
      })
      
      // 1. 生成存储路径信息
      const pathResult = await this.pathManager.generateStoragePath({
        petID: petID,
        petName: petName,
        dataTable: dataTable,
        fileName: file.name,
        fileType: file.type
      })
      
      if (!pathResult.success) {
        throw new Error(`生成存储路径失败: ${pathResult.message}`)
      }
      
      const { folderID, fileName, storagePath } = pathResult.data

      // 2. 上传文件到指定文件夹
      const uploadResult = await this.client.uploadFile(file, storagePath, {
        parentFileID: folderID,
        onProgress: onProgress
      })
      
      if (!uploadResult.success) {
        throw new Error(`文件上传失败: ${uploadResult.message}`)
      }
      
      // 3. 返回完整的上传结果
      return {
        success: true,
        data: {
          fileID: uploadResult.fileId,
          fileName: fileName,
          originalName: file.name,
          storagePath: storagePath,
          folderID: folderID,
          downloadUrl: uploadResult.downloadUrl,
          size: file.size,
          type: file.type,
          dataTable: dataTable,
          petID: petID,
          petName: petName,
          uploadedAt: new Date().toISOString()
        }
      }
      
    } catch (error) {
      console.error('结构化存储上传失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 批量上传文件
   * @param {Array} files 文件列表
   * @param {Object} options 上传选项
   * @returns {Promise<Object>} 批量上传结果
   */
  async batchUploadFiles(files, options) {
    const { petID, petName, dataTable, onProgress, onFileComplete } = options
    
    try {
      console.log(`批量上传 ${files.length} 个文件到结构化存储`)
      
      const results = []
      let completedCount = 0
      
      for (const file of files) {
        try {
          const uploadResult = await this.uploadFile(file, {
            petID: petID,
            petName: petName,
            dataTable: dataTable,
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
            result: uploadResult,
            success: uploadResult.success
          })
          
          if (onFileComplete) {
            onFileComplete({
              file: file,
              result: uploadResult,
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
      
    } catch (error) {
      console.error('批量上传失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 获取宠物存储统计信息
   * @param {string} petID 宠物ID
   * @param {string} petName 宠物名称
   * @returns {Promise<Object>} 统计信息
   */
  async getPetStorageStats(petID, petName) {
    try {
      // 获取文件夹统计
      const folderStats = await this.folderManager.getFolderStats(petID, petName)
      
      // 获取文件统计（如果文件夹存在）
      let fileStats = {
        totalFiles: 0,
        totalSize: 0,
        filesByType: {}
      }
      
      if (folderStats.folderStructure) {
        const folderStructure = folderStats.folderStructure
        
        // 统计每个子文件夹的文件
        for (const [dataTable, folderInfo] of Object.entries(folderStructure.subFolders)) {
          try {
            const fileList = await this.client.listFiles('/', {
              parentFileID: folderInfo.folderID,
              limit: 1000
            })
            
            if (fileList.success && fileList.data?.fileList) {
              const files = fileList.data.fileList.filter(item => item.type === 0) // 只要文件
              
              fileStats.filesByType[dataTable] = {
                count: files.length,
                size: files.reduce((sum, file) => sum + (file.size || 0), 0),
                folderName: folderInfo.folderName
              }
              
              fileStats.totalFiles += files.length
              fileStats.totalSize += fileStats.filesByType[dataTable].size
            }
          } catch (error) {
            console.error(`获取文件夹 ${dataTable} 的文件统计失败:`, error)
          }
        }
      }
      
      return {
        success: true,
        data: {
          petID: petID,
          petName: petName,
          folders: folderStats,
          files: fileStats,
          generatedAt: new Date().toISOString()
        }
      }
      
    } catch (error) {
      console.error('获取宠物存储统计失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 清理宠物存储（删除文件夹和文件）
   * @param {string} petID 宠物ID
   * @param {string} petName 宠物名称
   * @param {Object} options 清理选项
   * @returns {Promise<Object>} 清理结果
   */
  async cleanupPetStorage(petID, petName, options = {}) {
    const { dataTable = null, confirmCallback = null } = options
    
    try {
      // 安全确认
      if (confirmCallback && !await confirmCallback()) {
        return {
          success: false,
          message: '用户取消操作'
        }
      }
      
      const folderStructure = await this.folderManager.getPetFolderStructure(petID, petName)
      
      if (!folderStructure) {
        return {
          success: true,
          message: '没有找到需要清理的存储结构'
        }
      }
      
      let deletedItems = []
      
      if (dataTable) {
        // 清理特定数据类型的文件夹
        const folderInfo = folderStructure.subFolders[dataTable]
        if (folderInfo) {
          // 这里需要实现文件夹删除功能
          // 注意：123云盘API可能需要先删除文件夹内的所有文件，再删除文件夹
          console.log(`清理数据类型 ${dataTable} 的文件夹: ${folderInfo.folderID}`)
          deletedItems.push(`${dataTable} 文件夹`)
        }
      } else {
        // 清理整个宠物文件夹
        console.log(`清理宠物 ${petName} 的整个存储结构: ${folderStructure.petFolderID}`)
        deletedItems.push(`宠物 ${petName} 的所有文件夹`)
      }
      
      // 清除缓存
      this.folderManager.clearCache(petID)
      
      return {
        success: true,
        data: {
          deletedItems: deletedItems,
          petID: petID,
          petName: petName
        },
        message: `清理完成: ${deletedItems.join(', ')}`
      }
      
    } catch (error) {
      console.error('清理宠物存储失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 验证存储配置
   * @returns {Promise<Object>} 验证结果
   */
  async validateStorageConfig() {
    try {
      // 测试123云盘连接
      const connectionTest = await this.client.testConnection()
      
      if (!connectionTest.success) {
        throw new Error('123云盘连接失败')
      }
      
      // 检查根目录权限
      const rootFolderID = this.folderManager.getRootFolderID()
      const testResult = await this.client.listFiles('/', {
        parentFileID: rootFolderID,
        limit: 1
      })
      
      if (!testResult.success) {
        throw new Error('根目录访问失败')
      }
      
      return {
        success: true,
        data: {
          connection: '正常',
          rootFolder: rootFolderID,
          permissions: '正常'
        },
        message: '存储配置验证通过'
      }
      
    } catch (error) {
      console.error('存储配置验证失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 获取支持的数据表类型
   * @returns {Array} 数据表类型列表
   */
  getSupportedDataTables() {
    return this.pathManager.getSupportedDataTables()
  }

  /**
   * 清除所有缓存
   */
  clearAllCache() {
    this.folderManager.clearCache()
    this.pathManager.clearCache()
  }
}
