/**
 * 用户文件夹管理器
 * 负责生成基于用户邮箱的多级文件夹结构
 */

import { getSupabase } from '@/utils/settings.js'

/**
 * 用户文件夹配置
 */
const USER_FOLDER_CONFIG = {
  // 命名规则
  NAMING_RULES: {
    EMAIL: 'email',        // 完整邮箱
    USERNAME: 'username',  // 邮箱用户名
    HASH: 'hash'          // 邮箱哈希值
  },
  
  // 功能文件夹配置
  FUNCTIONAL_FOLDERS: {
    PHOTOS: 'photos',              // 相册图片
    EXPENSE_RECORDS: 'expense_records',  // 花费记录
    HEALTH_RECORDS: 'health_records',    // 健康记录
    EVENT_RECORDS: 'event_records',      // 事件记录
    AVATARS: 'avatars',                 // 宠物头像
    DOCUMENTS: 'documents'              // 文档资料
  },

  // 功能文件夹描述
  FOLDER_DESCRIPTIONS: {
    photos: '相册图片',
    expense_records: '花费记录',
    health_records: '健康记录',
    event_records: '事件记录',
    avatars: '宠物头像',
    documents: '文档资料'
  }
}

/**
 * 用户文件夹管理器类
 */
class UserFolderManager {
  constructor() {
    this.config = this.loadConfig()
    // 确保用户文件夹功能已启用
    this.ensureEnabled()
  }

  /**
   * 确保用户文件夹功能已启用
   */
  ensureEnabled() {
    if (!this.config.enabled) {
      this.config.enabled = true
      this.saveConfig(this.config)
      console.log('[UserFolderManager] 已启用用户文件夹功能')
    }
  }

  /**
   * 加载用户文件夹配置
   */
  loadConfig() {
    try {
      const saved = localStorage.getItem('userFolderConfig')
      if (saved) {
        return {
          enabled: true,
          autoCreateFolders: true,
          namingRule: USER_FOLDER_CONFIG.NAMING_RULES.EMAIL,
          ...JSON.parse(saved)
        }
      }
    } catch (error) {
      console.error('加载用户文件夹配置失败:', error)
    }
    
    return {
      enabled: true,
      autoCreateFolders: true,
      namingRule: USER_FOLDER_CONFIG.NAMING_RULES.EMAIL
    }
  }

  /**
   * 保存用户文件夹配置
   */
  saveConfig(config) {
    try {
      this.config = { ...this.config, ...config }
      localStorage.setItem('userFolderConfig', JSON.stringify(this.config))
      return true
    } catch (error) {
      console.error('保存用户文件夹配置失败:', error)
      return false
    }
  }

  /**
   * 检查用户文件夹功能是否启用
   */
  isEnabled() {
    return this.config.enabled === true
  }

  /**
   * 获取当前登录用户信息
   */
  async getCurrentUser() {
    try {
      const supabase = await getSupabase()
      if (!supabase) {
        console.warn('Supabase 未初始化')
        return null
      }
      const { data: { user } } = await supabase.auth.getUser()
      return user
    } catch (error) {
      console.error('获取用户信息失败:', error)
      return null
    }
  }

  /**
   * 生成邮箱哈希值
   */
  generateEmailHash(email) {
    let hash = 0
    for (let i = 0; i < email.length; i++) {
      const char = email.charCodeAt(i)
      hash = ((hash << 5) - hash) + char
      hash = hash & hash // 转换为32位整数
    }
    return Math.abs(hash).toString(16).substring(0, 8)
  }

  /**
   * 根据命名规则生成用户文件夹名称
   */
  generateUserFolderName(email, namingRule = null) {
    if (!email) return null

    // 确保email是字符串类型
    const emailStr = String(email)

    const rule = namingRule || this.config.namingRule

    switch (rule) {
      case USER_FOLDER_CONFIG.NAMING_RULES.USERNAME:
        // 检查是否包含@符号，如果不包含则直接返回
        if (!emailStr.includes('@')) {
          return emailStr
        }
        return emailStr.split('@')[0]
      case USER_FOLDER_CONFIG.NAMING_RULES.HASH:
        return this.generateEmailHash(emailStr)
      case USER_FOLDER_CONFIG.NAMING_RULES.EMAIL:
      default:
        return emailStr
    }
  }

  /**
   * 生成完整的文件路径
   * @param {string} petName - 宠物名称
   * @param {string} functionalFolder - 功能文件夹类型
   * @param {string} fileName - 文件名（可选）
   * @param {string} userEmail - 用户邮箱（可选，默认使用当前用户）
   */
  async generateFilePath(petName, functionalFolder, fileName = '', userEmail = null) {
    // 如果用户文件夹功能未启用，返回原有路径结构
    if (!this.isEnabled()) {
      if (fileName) {
        return `${petName}/${functionalFolder}/${fileName}`
      }
      return `${petName}/${functionalFolder}`
    }

    // 获取用户邮箱
    let email = userEmail
    if (!email) {
      const user = await this.getCurrentUser()
      if (!user || !user.email) {
        throw new Error('无法获取用户邮箱信息')
      }
      email = user.email
    }

    // 生成用户文件夹名称
    const userFolderName = this.generateUserFolderName(email)
    if (!userFolderName) {
      throw new Error('无法生成用户文件夹名称')
    }

    // 构建完整路径
    const pathParts = [userFolderName, petName, functionalFolder]
    if (fileName) {
      pathParts.push(fileName)
    }

    return pathParts.join('/')
  }

  /**
   * 生成用户根目录路径
   */
  async generateUserRootPath(userEmail = null) {
    if (!this.isEnabled()) {
      return ''
    }

    let email = userEmail
    if (!email) {
      const user = await this.getCurrentUser()
      if (!user || !user.email) {
        throw new Error('无法获取用户邮箱信息')
      }
      email = user.email
    }

    return this.generateUserFolderName(email)
  }

  /**
   * 生成宠物文件夹路径
   */
  async generatePetFolderPath(petName, userEmail = null) {
    if (!this.isEnabled()) {
      return petName
    }

    const userRootPath = await this.generateUserRootPath(userEmail)
    return `${userRootPath}/${petName}`
  }

  /**
   * 获取所有功能文件夹列表
   */
  getFunctionalFolders() {
    return Object.entries(USER_FOLDER_CONFIG.FUNCTIONAL_FOLDERS).map(([key, value]) => ({
      key,
      name: value,
      description: USER_FOLDER_CONFIG.FOLDER_DESCRIPTIONS[value] || value
    }))
  }

  /**
   * 生成完整的文件夹结构
   */
  async generateFolderStructure(petName, userEmail = null) {
    const functionalFolders = this.getFunctionalFolders()
    const structure = {
      userFolder: await this.generateUserRootPath(userEmail),
      petFolder: await this.generatePetFolderPath(petName, userEmail),
      functionalFolders: []
    }

    for (const folder of functionalFolders) {
      const folderPath = await this.generateFilePath(petName, folder.name, '', userEmail)
      structure.functionalFolders.push({
        ...folder,
        path: folderPath
      })
    }

    return structure
  }

  /**
   * 解析文件路径，提取用户、宠物和功能文件夹信息
   */
  parseFilePath(filePath) {
    if (!filePath) return null

    const parts = filePath.split('/')
    
    if (!this.isEnabled()) {
      // 原有路径结构：宠物名/功能文件夹/文件名
      return {
        userFolder: null,
        petName: parts[0] || null,
        functionalFolder: parts[1] || null,
        fileName: parts.slice(2).join('/') || null
      }
    }

    // 新路径结构：用户文件夹/宠物名/功能文件夹/文件名
    return {
      userFolder: parts[0] || null,
      petName: parts[1] || null,
      functionalFolder: parts[2] || null,
      fileName: parts.slice(3).join('/') || null
    }
  }

  /**
   * 检查路径是否属于当前用户
   */
  async isUserPath(filePath, userEmail = null) {
    if (!this.isEnabled()) {
      return true // 如果未启用用户文件夹，所有路径都有效
    }

    const parsed = this.parseFilePath(filePath)
    if (!parsed || !parsed.userFolder) {
      return false
    }

    let email = userEmail
    if (!email) {
      const user = await this.getCurrentUser()
      if (!user || !user.email) {
        return false
      }
      email = user.email
    }

    const expectedUserFolder = this.generateUserFolderName(email)
    return parsed.userFolder === expectedUserFolder
  }

  /**
   * 获取用户的所有宠物文件夹
   */
  async getUserPetFolders(userEmail = null) {
    // 这个方法需要与存储服务配合实现
    // 返回用户文件夹下的所有宠物子文件夹
    const userRootPath = await this.generateUserRootPath(userEmail)
    return {
      userRootPath,
      // 实际的文件夹列表需要通过存储服务获取
      petFolders: []
    }
  }

  /**
   * 迁移现有文件到用户文件夹结构
   */
  async migrateToUserFolders(storageService, userEmail = null) {
    if (!storageService) {
      throw new Error('需要提供存储服务实例')
    }

    // 这是一个复杂的迁移过程，需要：
    // 1. 列出所有现有文件
    // 2. 按照新的路径结构重新组织
    // 3. 移动文件到新位置
    // 4. 更新数据库中的文件路径引用
    
    console.log('文件迁移功能需要根据具体的存储服务实现')
    throw new Error('文件迁移功能尚未实现')
  }
}

// 创建单例实例
const userFolderManager = new UserFolderManager()

export default userFolderManager
export { USER_FOLDER_CONFIG, UserFolderManager }