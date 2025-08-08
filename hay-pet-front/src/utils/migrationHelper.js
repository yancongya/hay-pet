import credentialManager from './credentialManager.js'
import { apiKeyStorage } from './apiKeyStorage.js'
import { ElMessage, ElMessageBox } from 'element-plus'

/**
 * 数据迁移助手
 * 帮助用户从旧的localStorage系统迁移到新的安全存储系统
 */
class MigrationHelper {
  constructor() {
    this.migrationKey = 'credential_migration_completed'
  }

  /**
   * 检查是否需要迁移
   */
  needsMigration() {
    // 检查是否已经完成迁移
    const migrationCompleted = localStorage.getItem(this.migrationKey)
    if (migrationCompleted) {
      return false
    }

    // 检查是否有旧的API密钥数据
    try {
      const oldStorage = new apiKeyStorage.constructor()
      const allKeys = oldStorage.getAllApiKeys()
      return Object.keys(allKeys).length > 0
    } catch (error) {
      console.error('检查迁移需求时出错:', error)
      return false
    }
  }

  /**
   * 执行迁移
   */
  async performMigration() {
    try {
      console.log('开始执行凭证迁移...')
      
      // 检查用户是否已登录
      await credentialManager.init()
      
      const oldStorage = new apiKeyStorage.constructor()
      const allKeys = oldStorage.getAllApiKeys()
      
      if (Object.keys(allKeys).length === 0) {
        console.log('没有发现需要迁移的数据')
        this.markMigrationCompleted()
        return { success: true, migrated: 0 }
      }

      const migrationResults = []
      let successCount = 0
      let failureCount = 0

      // 迁移123云盘凭证
      const clientId = oldStorage.getApiKey('123pan-client-id')
      const clientSecret = oldStorage.getApiKey('123pan-client-secret')
      
      if (clientId || clientSecret) {
        try {
          const credentials = {}
          if (clientId) credentials.clientId = clientId
          if (clientSecret) credentials.clientSecret = clientSecret
          
          await credentialManager.saveCredentials('123pan', credentials)
          
          // 删除旧数据
          if (clientId) oldStorage.removeApiKey('123pan-client-id')
          if (clientSecret) oldStorage.removeApiKey('123pan-client-secret')
          
          migrationResults.push({ provider: '123pan', success: true })
          successCount++
          console.log('123云盘凭证迁移成功')
        } catch (error) {
          migrationResults.push({ provider: '123pan', success: false, error: error.message })
          failureCount++
          console.error('123云盘凭证迁移失败:', error)
        }
      }

      // 迁移其他API密钥
      for (const [provider, keyData] of Object.entries(allKeys)) {
        // 跳过已处理的123云盘密钥
        if (provider === '123pan-client-id' || provider === '123pan-client-secret') {
          continue
        }

        try {
          // 解密旧数据
          const decryptedData = oldStorage.decrypt(keyData.encryptedKey)
          
          // 保存到新系统
          await credentialManager.saveCredentials(provider, { apiKey: decryptedData })
          
          // 删除旧数据
          oldStorage.removeApiKey(provider)
          
          migrationResults.push({ provider, success: true })
          successCount++
          console.log(`${provider} 凭证迁移成功`)
        } catch (error) {
          migrationResults.push({ provider, success: false, error: error.message })
          failureCount++
          console.error(`${provider} 凭证迁移失败:`, error)
        }
      }

      // 标记迁移完成
      this.markMigrationCompleted()

      const result = {
        success: true,
        migrated: successCount,
        failed: failureCount,
        results: migrationResults
      }

      console.log('迁移完成:', result)
      return result
    } catch (error) {
      console.error('迁移过程出错:', error)
      throw error
    }
  }

  /**
   * 显示迁移提示
   */
  async showMigrationPrompt() {
    try {
      await ElMessageBox.confirm(
        '检测到您有旧版本的API密钥数据。为了提高安全性，建议将这些数据迁移到新的安全存储系统。\n\n' +
        '迁移过程将：\n' +
        '• 将您的API密钥从本地存储迁移到加密的云端存储\n' +
        '• 使用更强的加密算法保护您的数据\n' +
        '• 删除本地存储中的旧数据\n\n' +
        '是否现在开始迁移？',
        '数据迁移提示',
        {
          confirmButtonText: '开始迁移',
          cancelButtonText: '稍后提醒',
          type: 'info',
          distinguishCancelAndClose: true
        }
      )
      return true
    } catch (action) {
      if (action === 'cancel') {
        // 用户选择稍后提醒，设置提醒时间
        localStorage.setItem('migration_remind_later', Date.now().toString())
      }
      return false
    }
  }

  /**
   * 执行自动迁移（带用户提示）
   */
  async autoMigrate() {
    if (!this.needsMigration()) {
      return { success: true, message: '无需迁移' }
    }

    // 检查是否需要显示提醒
    const remindLater = localStorage.getItem('migration_remind_later')
    if (remindLater) {
      const remindTime = parseInt(remindLater)
      const now = Date.now()
      // 24小时后再次提醒
      if (now - remindTime < 24 * 60 * 60 * 1000) {
        return { success: true, message: '用户选择稍后迁移' }
      } else {
        // 清除提醒标记
        localStorage.removeItem('migration_remind_later')
      }
    }

    try {
      const shouldMigrate = await this.showMigrationPrompt()
      if (!shouldMigrate) {
        return { success: true, message: '用户取消迁移' }
      }

      const result = await this.performMigration()
      
      if (result.success) {
        ElMessage.success(
          `迁移完成！成功迁移 ${result.migrated} 个凭证${result.failed > 0 ? `，${result.failed} 个失败` : ''}`
        )
      }

      return result
    } catch (error) {
      console.error('自动迁移失败:', error)
      ElMessage.error(`迁移失败: ${error.message}`)
      return { success: false, error: error.message }
    }
  }

  /**
   * 标记迁移已完成
   */
  markMigrationCompleted() {
    localStorage.setItem(this.migrationKey, 'true')
    localStorage.removeItem('migration_remind_later')
  }

  /**
   * 重置迁移状态（用于测试）
   */
  resetMigrationStatus() {
    localStorage.removeItem(this.migrationKey)
    localStorage.removeItem('migration_remind_later')
  }

  /**
   * 获取迁移状态
   */
  getMigrationStatus() {
    return {
      completed: !!localStorage.getItem(this.migrationKey),
      remindLater: localStorage.getItem('migration_remind_later'),
      needsMigration: this.needsMigration()
    }
  }
}

// 创建单例实例
const migrationHelper = new MigrationHelper()

export default migrationHelper
export { MigrationHelper }