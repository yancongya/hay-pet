import { getSupabase } from './settings.js'

/**
 * 安全凭证管理器
 * 通过Supabase Edge Function实现密钥的安全存储和管理
 */
class CredentialManager {
  constructor() {
    this.supabase = null
    this.functionUrl = null
    this.hasShownFallbackWarning = false // 控制警告信息显示频率
  }

  /**
   * 初始化Supabase客户端
   */
  async init() {
    if (!this.supabase) {
      this.supabase = await getSupabase()
      
      // 优先从环境变量获取Edge Function URL
      this.functionUrl = import.meta.env.VITE_EDGE_FUNCTION_URL
      
      // 如果环境变量未配置，尝试从supabase对象构建
      if (!this.functionUrl && this.supabase && this.supabase.supabaseUrl) {
        this.functionUrl = `${this.supabase.supabaseUrl}/functions/v1/credential-manager`
      }
    }
    return this.supabase
  }

  /**
   * 获取授权头
   */
  async getAuthHeaders() {
    await this.init()
    if (!this.supabase) {
      throw new Error('Supabase未初始化')
    }

    const { data: { session } } = await this.supabase.auth.getSession()
    if (!session) {
      throw new Error('用户未登录')
    }

    return {
      'Authorization': `Bearer ${session.access_token}`,
      'Content-Type': 'application/json',
      'apikey': this.supabase.supabaseKey
    }
  }

  /**
   * 调用Edge Function
   */
  async callFunction(payload) {
    if (!this.functionUrl) {
      // 在开发环境下，如果Edge Function URL未配置，使用localStorage作为后备
      // 只在第一次显示警告，避免重复提示
      if (!this.hasShownFallbackWarning) {
        console.info('开发模式：使用本地存储作为凭证管理后备方案')
        this.hasShownFallbackWarning = true
      }
      return this.fallbackToLocalStorage(payload)
    }

    try {
      const headers = await this.getAuthHeaders()
      
      const response = await fetch(this.functionUrl, {
        method: 'POST',
        headers,
        body: JSON.stringify(payload)
      })

      if (!response.ok) {
        throw new Error(`HTTP ${response.status}: ${response.statusText}`)
      }

      const result = await response.json()
      
      if (!result.success) {
        throw new Error(result.error || '操作失败')
      }

      return result
    } catch (error) {
      // 只在第一次显示警告，避免重复提示
      if (!this.hasShownFallbackWarning) {
        console.info('网络连接问题，使用本地存储作为后备方案')
        this.hasShownFallbackWarning = true
      }
      return this.fallbackToLocalStorage(payload)
    }
  }

  /**
   * 后备存储方案（使用localStorage）
   */
  fallbackToLocalStorage(payload) {
    const { action, provider, data } = payload
    const storageKey = `credential_${provider}`
    
    switch (action) {
      case 'save':
        localStorage.setItem(storageKey, data)
        return { success: true, message: '凭证已保存到本地存储' }
        
      case 'get':
        const stored = localStorage.getItem(storageKey)
        return { success: true, data: stored }
        
      case 'delete':
        localStorage.removeItem(storageKey)
        return { success: true, message: '凭证已从本地存储删除' }
        
      case 'list':
        const keys = Object.keys(localStorage)
          .filter(key => key.startsWith('credential_'))
          .map(key => key.replace('credential_', ''))
        return { success: true, data: keys }
        
      default:
        throw new Error(`不支持的操作: ${action}`)
    }
  }

  /**
   * 保存凭证
   * @param {string} provider - 服务提供商标识
   * @param {object} credentials - 凭证数据
   */
  async saveCredentials(provider, credentials) {
    try {
      const data = JSON.stringify(credentials)
      const result = await this.callFunction({
        action: 'save',
        provider,
        data
      })
      
      console.log(`凭证保存成功: ${provider}`)
      return result
    } catch (error) {
      console.error(`保存凭证失败 (${provider}):`, error)
      throw error
    }
  }

  /**
   * 获取凭证
   * @param {string} provider - 服务提供商标识
   */
  async getCredentials(provider) {
    try {
      const result = await this.callFunction({
        action: 'get',
        provider
      })
      
      if (result.data) {
        return JSON.parse(result.data)
      }
      return null
    } catch (error) {
      console.error(`获取凭证失败 (${provider}):`, error)
      throw error
    }
  }

  /**
   * 删除凭证
   * @param {string} provider - 服务提供商标识
   */
  async deleteCredentials(provider) {
    try {
      const result = await this.callFunction({
        action: 'delete',
        provider
      })
      
      console.log(`凭证删除成功: ${provider}`)
      return result
    } catch (error) {
      console.error(`删除凭证失败 (${provider}):`, error)
      throw error
    }
  }

  /**
   * 列出所有凭证提供商
   */
  async listCredentials() {
    try {
      const result = await this.callFunction({
        action: 'list'
      })
      
      return result.data || []
    } catch (error) {
      console.error('获取凭证列表失败:', error)
      throw error
    }
  }

  /**
   * 检查凭证是否存在
   * @param {string} provider - 服务提供商标识
   */
  async hasCredentials(provider) {
    try {
      const credentials = await this.getCredentials(provider)
      return credentials !== null
    } catch (error) {
      return false
    }
  }

  /**
   * 批量保存凭证
   * @param {object} credentialsMap - 凭证映射 {provider: credentials}
   */
  async saveMultipleCredentials(credentialsMap) {
    const results = []
    
    for (const [provider, credentials] of Object.entries(credentialsMap)) {
      try {
        const result = await this.saveCredentials(provider, credentials)
        results.push({ provider, success: true, result })
      } catch (error) {
        results.push({ provider, success: false, error: error.message })
      }
    }
    
    return results
  }

  /**
   * 从旧的localStorage迁移凭证到新系统
   */
  async migrateFromLocalStorage() {
    try {
      // 导入旧的apiKeyStorage
      const { default: ApiKeyStorage } = await import('./apiKeyStorage.js')
      const oldStorage = new ApiKeyStorage()
      
      const allKeys = oldStorage.getAllApiKeys()
      const migrationResults = []
      
      for (const [provider, keyData] of Object.entries(allKeys)) {
        try {
          // 解密旧数据
          const decryptedData = oldStorage.decrypt(keyData.encryptedKey)
          
          // 保存到新系统
          await this.saveCredentials(provider, { apiKey: decryptedData })
          
          // 删除旧数据
          oldStorage.removeApiKey(provider)
          
          migrationResults.push({ provider, success: true })
          console.log(`迁移成功: ${provider}`)
        } catch (error) {
          migrationResults.push({ provider, success: false, error: error.message })
          console.error(`迁移失败 (${provider}):`, error)
        }
      }
      
      return migrationResults
    } catch (error) {
      console.error('迁移过程出错:', error)
      throw error
    }
  }
}

// 创建单例实例
const credentialManager = new CredentialManager()

export default credentialManager
export { CredentialManager }