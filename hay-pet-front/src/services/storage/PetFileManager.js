/**
 * 宠物文件管理服务
 * 提供统一的宠物文件夹操作接口
 */

import { CloudPan123Client } from './CloudPan123Client.js'
import { supabase } from '@/utils/supabase.js'

export class PetFileManager {
  constructor(config) {
    this.client = new CloudPan123Client(config)
    this.config = config
    
    // 标准文件夹结构
    this.folderStructure = {
      '相册图片': 'photos',
      '花费记录': 'expenses', 
      '健康记录': 'health',
      '文档资料': 'documents',
      '事件记录': 'events'
    }
  }

  /**
   * 获取当前用户的所有宠物
   */
  async getUserPets() {
    try {
      const { data: { user } } = await supabase.auth.getUser()
      if (!user) {
        throw new Error('用户未登录')
      }

      const { data, error } = await supabase
        .from('pets')
        .select('*')
        .eq('user_id', user.id)
        .order('created_at', { ascending: true })
      
      if (error) throw error
      return data || []
    } catch (error) {
      console.error('获取宠物列表失败:', error)
      throw error
    }
  }

  /**
   * 获取宠物的文件夹结构
   * @param {string} petName 宠物名称
   * @returns {Promise<Object>} 文件夹结构信息
   */
  async getPetFolderStructure(petName) {
    try {
      // 检查宠物主文件夹是否存在
      const mainFolder = await this.client.checkFolderExists(petName)
      if (!mainFolder) {
        return null
      }

      const structure = {
        mainFolder: {
          id: mainFolder.fileID,
          name: petName
        },
        subFolders: {}
      }

      // 添加延迟避免频率限制
      await this.delay(1000)

      // 获取子文件夹
      const subFolderList = await this.client.listFiles('/', {
        parentFileID: mainFolder.fileID,
        limit: 100
      })

      if (subFolderList.success && subFolderList.data?.fileList) {
        for (const item of subFolderList.data.fileList) {
          if (item.type === 1) { // 文件夹
            const folderKey = Object.keys(this.folderStructure).find(
              key => key === item.filename
            )
            if (folderKey) {
              structure.subFolders[this.folderStructure[folderKey]] = {
                id: item.fileID,
                name: item.filename,
                displayName: folderKey
              }
            }
          }
        }
      }

      return structure
    } catch (error) {
      console.error('获取宠物文件夹结构失败:', error)
      throw error
    }
  }

  /**
   * 初始化宠物的文件夹结构
   * @param {Object} pet 宠物信息
   * @returns {Promise<Object>} 创建结果
   */
  async initializePetFolders(pet) {
    try {
      console.log(`初始化宠物 "${pet.name}" 的文件夹结构...`)

      // 检查主文件夹是否存在
      const existingFolder = await this.client.checkFolderExists(pet.name)
      let mainFolderId = null
      let mainFolderExisted = false

      if (existingFolder) {
        console.log(`宠物 "${pet.name}" 的主文件夹已存在`)
        mainFolderId = existingFolder.fileID
        mainFolderExisted = true
      } else {
        // 创建主文件夹
        const mainFolderResult = await this.client.createFolder(pet.name)
        if (!mainFolderResult.success) {
          throw new Error(`创建主文件夹失败: ${mainFolderResult.message}`)
        }

        mainFolderId = mainFolderResult.data.dirID
        console.log(`宠物 "${pet.name}" 主文件夹创建成功，ID: ${mainFolderId}`)
      }

      // 延迟避免频率限制
      await this.delay(1000)

      // 获取现有的子文件夹结构
      const existingStructure = await this.getPetFolderStructure(pet.name)
      const existingSubFolders = existingStructure?.subFolders || {}

      // 创建缺失的子文件夹
      const subFolders = { ...existingSubFolders }
      let createdSubFolders = 0
      let existingSubFoldersCount = 0

      for (const [displayName, key] of Object.entries(this.folderStructure)) {
        try {
          // 检查子文件夹是否已存在
          if (existingSubFolders[key]) {
            console.log(`子文件夹 "${displayName}" 已存在，跳过创建`)
            existingSubFoldersCount++
            continue
          }

          console.log(`创建子文件夹: ${displayName}`)
          
          const subFolderResult = await this.client.createFolder(displayName, mainFolderId)
          if (subFolderResult.success) {
            subFolders[key] = {
              id: subFolderResult.data.dirID,
              name: displayName,
              displayName: displayName
            }
            createdSubFolders++
            console.log(`子文件夹 "${displayName}" 创建成功`)
          } else {
            console.warn(`子文件夹 "${displayName}" 创建失败: ${subFolderResult.message}`)
          }
          
          // 子文件夹间延迟
          await this.delay(800)
        } catch (error) {
          console.error(`创建子文件夹 "${displayName}" 异常:`, error)
        }
      }

      const allExisted = mainFolderExisted && existingSubFoldersCount === Object.keys(this.folderStructure).length

      return {
        success: true,
        existed: allExisted,
        mainFolderExisted: mainFolderExisted,
        subFoldersCreated: createdSubFolders,
        subFoldersExisted: existingSubFoldersCount,
        data: {
          mainFolder: {
            id: mainFolderId,
            name: pet.name
          },
          subFolders: subFolders
        }
      }
    } catch (error) {
      console.error(`初始化宠物 "${pet.name}" 文件夹失败:`, error)
      throw error
    }
  }

  /**
   * 获取宠物特定类型文件夹的ID
   * @param {string} petName 宠物名称
   * @param {string} folderType 文件夹类型 (photos, expenses, health, documents, events)
   * @returns {Promise<number|null>} 文件夹ID
   */
  async getPetFolderID(petName, folderType) {
    try {
      const structure = await this.getPetFolderStructure(petName)
      if (!structure) {
        throw new Error(`宠物 "${petName}" 的文件夹不存在`)
      }

      if (folderType === 'main') {
        return structure.mainFolder.id
      }

      const folder = structure.subFolders[folderType]
      if (!folder) {
        throw new Error(`宠物 "${petName}" 的 "${folderType}" 文件夹不存在`)
      }

      return folder.id
    } catch (error) {
      console.error('获取宠物文件夹ID失败:', error)
      throw error
    }
  }

  /**
   * 上传文件到宠物的特定文件夹
   * @param {string} petName 宠物名称
   * @param {string} folderType 文件夹类型
   * @param {File} file 要上传的文件
   * @returns {Promise<Object>} 上传结果
   */
  async uploadFileToPetFolder(petName, folderType, file) {
    try {
      const folderId = await this.getPetFolderID(petName, folderType)
      console.log(`上传文件 "${file.name}" 到宠物 "${petName}" 的 "${folderType}" 文件夹 (ID: ${folderId})`)

      // 正确的参数传递：第二个参数是path，第三个参数是options对象
      const result = await this.client.uploadFile(file, file.name, {
        parentFileID: folderId
      })

      if (result.success) {
        console.log(`文件上传成功: ${file.name}`)
        return {
          success: true,
          data: {
            fileId: result.fileId || result.data?.fileID,
            fileName: file.name,
            petName: petName,
            folderType: folderType,
            folderId: folderId
          }
        }
      } else {
        throw new Error(result.message || '上传失败')
      }
    } catch (error) {
      console.error('上传文件到宠物文件夹失败:', error)
      throw error
    }
  }

  /**
   * 获取宠物文件夹中的文件列表
   * @param {string} petName 宠物名称
   * @param {string} folderType 文件夹类型
   * @returns {Promise<Array>} 文件列表
   */
  async getPetFolderFiles(petName, folderType) {
    try {
      const folderId = await this.getPetFolderID(petName, folderType)
      
      const result = await this.client.listFiles('/', {
        parentFileID: folderId,
        limit: 1000
      })

      if (result.success && result.data?.fileList) {
        return result.data.fileList.filter(item => item.type === 0) // 只返回文件
      }

      return []
    } catch (error) {
      console.error('获取宠物文件夹文件列表失败:', error)
      throw error
    }
  }

  /**
   * 删除宠物文件夹中的文件
   * @param {string} petName 宠物名称
   * @param {string} folderType 文件夹类型
   * @param {number} fileId 文件ID
   * @returns {Promise<Object>} 删除结果
   */
  async deletePetFile(petName, folderType, fileId) {
    try {
      console.log(`删除宠物 "${petName}" 的 "${folderType}" 文件夹中的文件 (ID: ${fileId})`)
      
      const result = await this.client.deleteFile(fileId)
      
      if (result.success) {
        console.log(`文件删除成功: ${fileId}`)
        return {
          success: true,
          data: {
            fileId: fileId,
            petName: petName,
            folderType: folderType
          }
        }
      } else {
        throw new Error(result.message)
      }
    } catch (error) {
      console.error('删除宠物文件失败:', error)
      throw error
    }
  }

  /**
   * 更新宠物文件夹中的文件
   * @param {string} petName 宠物名称
   * @param {string} folderType 文件夹类型
   * @param {number} fileId 文件ID
   * @param {File} newFile 新文件
   * @returns {Promise<Object>} 更新结果
   */
  async updatePetFile(petName, folderType, fileId, newFile) {
    try {
      console.log(`更新宠物 "${petName}" 的 "${folderType}" 文件夹中的文件 (ID: ${fileId})`)
      
      // 使用新的更新策略：先上传新文件，再删除旧文件
      const result = await this.client.updateFile(fileId, newFile)
      
      if (result.success) {
        console.log(`文件更新成功: ${fileId}`)
        return {
          success: true,
          data: {
            oldFile: result.data.oldFile,
            newFile: result.data.newFile,
            petName: petName,
            folderType: folderType,
            strategy: result.data.strategy
          }
        }
      } else {
        throw new Error(result.message)
      }
    } catch (error) {
      console.error('更新宠物文件失败:', error)
      throw error
    }
  }

  /**
   * 延迟函数
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * 获取文件夹类型的显示名称
   */
  getFolderDisplayName(folderType) {
    const entry = Object.entries(this.folderStructure).find(([, value]) => value === folderType)
    return entry ? entry[0] : folderType
  }

  /**
   * 获取所有支持的文件夹类型
   */
  getSupportedFolderTypes() {
    return Object.values(this.folderStructure)
  }

  /**
   * 获取所有宠物的文件夹列表（用于上传选择）
   * @returns {Promise<Array>} 文件夹列表，格式：[{label: '宠物名/文件夹名', value: fileID, petName: '', folderType: ''}]
   */
  async getAllPetFolders() {
    try {
      const pets = await this.getUserPets()
      const folders = []

      for (const pet of pets) {
        try {
          const structure = await this.getPetFolderStructure(pet.name)
          if (structure && structure.subFolders) {
            // 添加各个子文件夹
            for (const [folderType, folderInfo] of Object.entries(structure.subFolders)) {
              folders.push({
                label: `${pet.name}/${folderInfo.displayName}`,
                value: folderInfo.id,
                petName: pet.name,
                folderType: folderType,
                displayName: folderInfo.displayName
              })
            }
          }
        } catch (error) {
          console.warn(`获取宠物 "${pet.name}" 文件夹结构失败:`, error)
          // 继续处理其他宠物
        }
      }

      return folders
    } catch (error) {
      console.error('获取所有宠物文件夹失败:', error)
      throw error
    }
  }
}
