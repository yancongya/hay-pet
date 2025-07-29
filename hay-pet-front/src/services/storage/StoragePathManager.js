/**
 * 存储路径管理器
 * 负责生成结构化的存储路径和文件名
 * 与FolderStructureManager配合使用
 */

import { FolderStructureManager } from './FolderStructureManager.js'

export class StoragePathManager {
  constructor(config) {
    this.folderManager = new FolderStructureManager(config)
  }

  /**
   * 为文件生成存储路径信息
   * @param {Object} options 选项
   * @param {string} options.petID 宠物ID
   * @param {string} options.petName 宠物名称
   * @param {string} options.dataTable 数据表名称
   * @param {string} options.fileName 原始文件名
   * @param {string} options.fileType 文件类型
   * @returns {Promise<Object>} 存储路径信息
   */
  async generateStoragePath(options) {
    const { petID, petName, dataTable, fileName, fileType } = options

    try {
      // 获取目标文件夹ID（可能是虚拟的）
      const folderID = await this.folderManager.getFolderIDForDataType(petID, petName, dataTable)

      if (!folderID) {
        throw new Error(`无法获取数据类型 "${dataTable}" 的文件夹ID`)
      }

      // 生成唯一文件名
      const uniqueFileName = this.generateUniqueFileName(fileName, fileType)

      // 生成存储路径
      const storagePath = this.buildStoragePath(petName, dataTable, uniqueFileName)

      return {
        success: true,
        data: {
          folderID: folderID,
          fileName: uniqueFileName,
          storagePath: storagePath,
          dataTable: dataTable,
          petID: petID,
          petName: petName
        }
      }

    } catch (error) {
      console.error('生成存储路径失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 生成唯一文件名
   * @param {string} originalFileName 原始文件名
   * @param {string} fileType 文件类型
   * @returns {string} 唯一文件名
   */
  generateUniqueFileName(originalFileName, fileType) {
    const timestamp = Date.now()
    const randomSuffix = Math.random().toString(36).substring(2, 8)

    // 提取文件扩展名
    const extension = this.getFileExtension(originalFileName) || this.getExtensionFromMimeType(fileType)

    // 清理原始文件名
    const baseName = this.sanitizeFileName(originalFileName)
    const cleanBaseName = baseName.replace(/\.[^/.]+$/, '') // 移除扩展名

    // 生成格式：时间戳_随机字符_原始名称.扩展名
    return `${timestamp}_${randomSuffix}_${cleanBaseName}${extension}`
  }

  /**
   * 生成结构化文件名（包含路径信息）
   * @param {string} petName 宠物名称
   * @param {string} dataTable 数据表名称
   * @param {string} originalFileName 原始文件名
   * @param {string} fileType 文件类型
   * @returns {string} 结构化文件名
   */
  generateStructuredFileName(petName, dataTable, originalFileName, fileType) {
    const timestamp = Date.now()
    const randomSuffix = Math.random().toString(36).substring(2, 8)

    // 提取文件扩展名
    const extension = this.getFileExtension(originalFileName) || this.getExtensionFromMimeType(fileType)

    // 清理名称
    const sanitizedPetName = this.folderManager.sanitizeFolderName(petName)
    const folderName = this.folderManager.dataTableFolderMap[dataTable] || dataTable
    const baseName = this.sanitizeFileName(originalFileName)
    const cleanBaseName = baseName.replace(/\.[^/.]+$/, '') // 移除扩展名

    // 生成结构化文件名：宠物名_文件夹类型_时间戳_随机字符_原始名称.扩展名
    return `${sanitizedPetName}_${folderName}_${timestamp}_${randomSuffix}_${cleanBaseName}${extension}`
  }

  /**
   * 构建存储路径
   * @param {string} petName 宠物名称
   * @param {string} dataTable 数据表名称
   * @param {string} fileName 文件名
   * @returns {string} 存储路径
   */
  buildStoragePath(petName, dataTable, fileName) {
    const sanitizedPetName = this.folderManager.sanitizeFolderName(petName)
    const folderName = this.folderManager.dataTableFolderMap[dataTable] || dataTable
    
    return `${sanitizedPetName}/${folderName}/${fileName}`
  }

  /**
   * 从文件名提取扩展名
   * @param {string} fileName 文件名
   * @returns {string} 扩展名（包含点）
   */
  getFileExtension(fileName) {
    if (!fileName || typeof fileName !== 'string') {
      return ''
    }
    
    const lastDot = fileName.lastIndexOf('.')
    return lastDot > -1 ? fileName.substring(lastDot) : ''
  }

  /**
   * 从MIME类型获取扩展名
   * @param {string} mimeType MIME类型
   * @returns {string} 扩展名（包含点）
   */
  getExtensionFromMimeType(mimeType) {
    const mimeToExt = {
      'image/jpeg': '.jpg',
      'image/jpg': '.jpg',
      'image/png': '.png',
      'image/gif': '.gif',
      'image/webp': '.webp',
      'image/bmp': '.bmp',
      'image/tiff': '.tiff',
      'application/pdf': '.pdf',
      'text/plain': '.txt',
      'application/msword': '.doc',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document': '.docx'
    }
    
    return mimeToExt[mimeType] || ''
  }

  /**
   * 清理文件名，移除不合法字符
   * @param {string} fileName 原始文件名
   * @returns {string} 清理后的文件名
   */
  sanitizeFileName(fileName) {
    if (!fileName || typeof fileName !== 'string') {
      return 'unnamed_file'
    }
    
    return fileName
      .replace(/[<>:"/\\|?*]/g, '_') // 替换不合法字符
      .replace(/\s+/g, '_') // 替换空格
      .replace(/_{2,}/g, '_') // 合并多个下划线
      .replace(/^_|_$/g, '') // 移除首尾下划线
      .substring(0, 100) // 限制长度
      || 'unnamed_file'
  }

  /**
   * 解析存储路径，提取信息
   * @param {string} storagePath 存储路径
   * @returns {Object} 解析结果
   */
  parseStoragePath(storagePath) {
    if (!storagePath || typeof storagePath !== 'string') {
      return {
        valid: false,
        error: '无效的存储路径'
      }
    }
    
    const parts = storagePath.split('/')
    
    if (parts.length !== 3) {
      return {
        valid: false,
        error: '存储路径格式不正确'
      }
    }
    
    const [petName, folderName, fileName] = parts
    
    // 查找对应的数据表
    const dataTable = Object.keys(this.folderManager.dataTableFolderMap).find(
      key => this.folderManager.dataTableFolderMap[key] === folderName
    )
    
    return {
      valid: true,
      petName: petName,
      folderName: folderName,
      fileName: fileName,
      dataTable: dataTable || 'unknown'
    }
  }

  /**
   * 批量生成存储路径
   * @param {Array} files 文件列表
   * @param {Object} commonOptions 公共选项
   * @returns {Promise<Array>} 存储路径信息列表
   */
  async batchGenerateStoragePaths(files, commonOptions) {
    const results = []
    
    for (const file of files) {
      try {
        const options = {
          ...commonOptions,
          fileName: file.name,
          fileType: file.type
        }
        
        const pathInfo = await this.generateStoragePath(options)
        
        results.push({
          file: file,
          pathInfo: pathInfo,
          success: pathInfo.success
        })
        
      } catch (error) {
        results.push({
          file: file,
          pathInfo: null,
          success: false,
          error: error.message
        })
      }
    }
    
    return results
  }

  /**
   * 验证存储路径的有效性
   * @param {string} storagePath 存储路径
   * @returns {Object} 验证结果
   */
  validateStoragePath(storagePath) {
    const parseResult = this.parseStoragePath(storagePath)
    
    if (!parseResult.valid) {
      return parseResult
    }
    
    // 检查数据表是否支持
    const supportedDataTables = Object.keys(this.folderManager.dataTableFolderMap)
    const isDataTableSupported = supportedDataTables.includes(parseResult.dataTable)
    
    return {
      valid: isDataTableSupported,
      ...parseResult,
      supportedDataTables: supportedDataTables,
      error: isDataTableSupported ? null : `不支持的数据表类型: ${parseResult.dataTable}`
    }
  }

  /**
   * 获取支持的数据表类型
   * @returns {Array} 支持的数据表类型列表
   */
  getSupportedDataTables() {
    return Object.keys(this.folderManager.dataTableFolderMap).map(key => ({
      key: key,
      name: this.folderManager.dataTableFolderMap[key],
      description: this.getDataTableDescription(key)
    }))
  }

  /**
   * 获取数据表描述
   * @param {string} dataTable 数据表名称
   * @returns {string} 描述
   */
  getDataTableDescription(dataTable) {
    const descriptions = {
      'photos': '宠物相册中的照片',
      'expense_records': '花费记录相关的文件',
      'health_records': '健康记录相关的文件',
      'event_records': '事件记录相关的文件',
      'pets': '宠物头像图片',
      'documents': '文档资料文件'
    }
    
    return descriptions[dataTable] || '其他类型文件'
  }

  /**
   * 清理缓存
   */
  clearCache() {
    this.folderManager.clearCache()
  }
}
