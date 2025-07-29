/**
 * 文件夹结构管理器
 * 基于123云盘官方API实现结构化的图片存储管理
 * 与Supabase数据库表结构保持同步映射关系
 */

import { CloudPan123Client } from './CloudPan123Client.js'
import { globalSettings } from '@/utils/settings.js'

export class FolderStructureManager {
  constructor(config) {
    this.config = config || globalSettings.storage?.cloudPan123
    this.client = new CloudPan123Client(this.config)
    
    // 数据表与文件夹的映射关系 - 优化为核心功能
    this.dataTableFolderMap = {
      'photos': '相册图片',
      'expense_records': '花费记录',
      'health_records': '健康记录',
      'event_records': '事件记录',
      'pets': '宠物头像',
      'documents': '文档资料'
    }
    
    // 缓存文件夹ID映射
    this.folderCache = new Map()
  }

  /**
   * 获取根目录ID
   * @returns {number} 根目录ID
   */
  getRootFolderID() {
    return parseInt(this.config?.basePath || 0)
  }

  /**
   * 为宠物创建完整的文件夹结构
   * @param {Object} pet 宠物信息对象
   * @returns {Promise<Object>} 创建结果
   */
  async createPetFolderStructure(pet) {
    try {
      console.log(`为宠物 "${pet.name}" 创建文件夹结构...`)

      const rootFolderID = this.getRootFolderID()
      const petName = this.sanitizeFolderName(pet.name)

      // 1. 创建或获取宠物主文件夹
      const petFolderResult = await this.client.ensureFolder(petName, rootFolderID)

      if (!petFolderResult.success) {
        throw new Error(`创建宠物文件夹失败: ${petFolderResult.message}`)
      }

      const petFolderID = petFolderResult.data.fileID
      console.log(`宠物文件夹 "${petName}" ID: ${petFolderID}`)

      // 2. 创建数据类型子文件夹
      const subFolders = {}
      const creationPromises = []

      for (const [dataTable, folderName] of Object.entries(this.dataTableFolderMap)) {
        // 三级目录：在宠物文件夹下创建功能分类文件夹
        const promise = this.client.ensureFolder(folderName, petFolderID)
          .then(result => {
            if (result.success) {
              subFolders[dataTable] = {
                folderID: result.data.fileID,
                folderName: folderName,
                existed: result.existed
              }
              console.log(`三级文件夹 "${folderName}" ID: ${result.data.fileID}`)
            } else {
              console.error(`创建三级文件夹 "${folderName}" 失败:`, result.message)
            }
            return result
          })

        creationPromises.push(promise)
      }

      // 等待所有子文件夹创建完成
      await Promise.all(creationPromises)

      // 3. 缓存文件夹结构
      const folderStructure = {
        petID: pet.id,
        petName: petName,
        petFolderID: petFolderID,
        subFolders: subFolders,
        createdAt: new Date().toISOString()
      }

      this.cacheFolderStructure(pet.id, folderStructure)

      console.log(`宠物 "${pet.name}" 文件夹结构创建完成:`, folderStructure)

      return {
        success: true,
        data: folderStructure
      }

    } catch (error) {
      console.error('创建宠物文件夹结构失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 获取宠物的文件夹结构
   * @param {string} petID 宠物ID
   * @param {string} petName 宠物名称
   * @returns {Promise<Object>} 文件夹结构
   */
  async getPetFolderStructure(petID, petName) {
    // 先从缓存获取
    const cached = this.getFolderStructureFromCache(petID)
    if (cached) {
      console.log(`从缓存获取宠物 "${petName}" 的文件夹结构`)
      return cached
    }
    
    // 缓存中没有，尝试从云盘查找
    try {
      const rootFolderID = this.getRootFolderID()
      const sanitizedPetName = this.sanitizeFolderName(petName)
      
      // 检查宠物文件夹是否存在
      const petFolder = await this.client.checkFolderExists(sanitizedPetName, rootFolderID)
      
      if (!petFolder) {
        console.log(`宠物 "${petName}" 的文件夹不存在，需要创建`)
        return null
      }
      
      // 获取子文件夹结构
      const subFolders = {}
      const petFolderID = petFolder.fileID
      
      for (const [dataTable, folderName] of Object.entries(this.dataTableFolderMap)) {
        // 查找三级文件夹：在宠物文件夹下查找功能分类文件夹
        const subFolder = await this.client.checkFolderExists(folderName, petFolderID)

        if (subFolder) {
          subFolders[dataTable] = {
            folderID: subFolder.fileID,
            folderName: folderName,
            existed: true
          }
        }
      }
      
      const folderStructure = {
        petID: petID,
        petName: sanitizedPetName,
        petFolderID: petFolderID,
        subFolders: subFolders,
        createdAt: new Date().toISOString()
      }
      
      // 缓存结果
      this.cacheFolderStructure(petID, folderStructure)
      
      return folderStructure
      
    } catch (error) {
      console.error('获取宠物文件夹结构失败:', error)
      return null
    }
  }

  /**
   * 获取特定数据类型的文件夹ID
   * @param {string} petID 宠物ID
   * @param {string} petName 宠物名称
   * @param {string} dataTable 数据表名称
   * @returns {Promise<number|null>} 文件夹ID
   */
  async getFolderIDForDataType(petID, petName, dataTable) {
    try {
      // 获取宠物的文件夹结构
      let folderStructure = await this.getPetFolderStructure(petID, petName)

      // 如果文件夹结构不存在，创建它
      if (!folderStructure) {
        console.log(`为宠物 "${petName}" 创建文件夹结构...`)
        const createResult = await this.createPetFolderStructure({ id: petID, name: petName })

        if (!createResult.success) {
          throw new Error(`创建文件夹结构失败: ${createResult.message}`)
        }

        folderStructure = createResult.data
      }

      // 检查特定数据类型的文件夹是否存在
      if (folderStructure.subFolders[dataTable]) {
        return folderStructure.subFolders[dataTable].folderID
      }

      // 如果特定类型的文件夹不存在，创建它
      const folderName = this.dataTableFolderMap[dataTable]
      if (!folderName) {
        throw new Error(`未知的数据表类型: ${dataTable}`)
      }

      // 在宠物文件夹下创建三级功能分类文件夹
      console.log(`为数据类型 "${dataTable}" 创建三级文件夹 "${folderName}"`)
      const createResult = await this.client.ensureFolder(folderName, folderStructure.petFolderID)

      if (createResult.success) {
        // 更新缓存
        folderStructure.subFolders[dataTable] = {
          folderID: createResult.data.fileID,
          folderName: folderName,
          existed: false
        }
        this.cacheFolderStructure(petID, folderStructure)

        return createResult.data.fileID
      } else {
        throw new Error(`创建文件夹失败: ${createResult.message}`)
      }

    } catch (error) {
      console.error(`获取数据类型 "${dataTable}" 的文件夹ID失败:`, error)
      return null
    }
  }

  /**
   * 清理文件夹名称，移除不合法字符
   * @param {string} name 原始名称
   * @returns {string} 清理后的名称
   */
  sanitizeFolderName(name) {
    if (!name || typeof name !== 'string') {
      return '未命名'
    }
    
    // 移除或替换不合法字符
    return name
      .replace(/[<>:"/\\|?*]/g, '_') // 替换Windows不支持的字符
      .replace(/\s+/g, '_') // 替换空格为下划线
      .replace(/_{2,}/g, '_') // 合并多个下划线
      .replace(/^_|_$/g, '') // 移除首尾下划线
      .substring(0, 50) // 限制长度
      || '未命名'
  }

  /**
   * 缓存文件夹结构
   * @param {string} petID 宠物ID
   * @param {Object} structure 文件夹结构
   */
  cacheFolderStructure(petID, structure) {
    this.folderCache.set(petID, {
      ...structure,
      cachedAt: Date.now()
    })
  }

  /**
   * 从缓存获取文件夹结构
   * @param {string} petID 宠物ID
   * @returns {Object|null} 文件夹结构或null
   */
  getFolderStructureFromCache(petID) {
    const cached = this.folderCache.get(petID)
    
    if (!cached) {
      return null
    }
    
    // 检查缓存是否过期（30分钟）
    const cacheAge = Date.now() - cached.cachedAt
    const maxAge = 30 * 60 * 1000 // 30分钟
    
    if (cacheAge > maxAge) {
      this.folderCache.delete(petID)
      return null
    }
    
    return cached
  }

  /**
   * 清除缓存
   * @param {string} petID 可选，指定宠物ID清除特定缓存
   */
  clearCache(petID = null) {
    if (petID) {
      this.folderCache.delete(petID)
    } else {
      this.folderCache.clear()
    }
  }

  /**
   * 获取文件夹统计信息
   * @param {string} petID 宠物ID
   * @param {string} petName 宠物名称
   * @returns {Promise<Object>} 统计信息
   */
  async getFolderStats(petID, petName) {
    try {
      const folderStructure = await this.getPetFolderStructure(petID, petName)
      
      if (!folderStructure) {
        return {
          totalFolders: 0,
          dataTypeFolders: 0,
          missingFolders: Object.keys(this.dataTableFolderMap).length
        }
      }
      
      const existingFolders = Object.keys(folderStructure.subFolders).length
      const totalExpected = Object.keys(this.dataTableFolderMap).length
      
      return {
        totalFolders: existingFolders + 1, // +1 for pet main folder
        dataTypeFolders: existingFolders,
        missingFolders: totalExpected - existingFolders,
        folderStructure: folderStructure
      }
      
    } catch (error) {
      console.error('获取文件夹统计信息失败:', error)
      return {
        totalFolders: 0,
        dataTypeFolders: 0,
        missingFolders: 0,
        error: error.message
      }
    }
  }
}
