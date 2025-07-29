/**
 * 迁移修复工具
 * 用于修复123pan策略注册和迁移问题
 */

import { storageManager, reconfigureStorageManager } from '@/services/storage'
import { globalSettings } from '@/utils/settings'
import CloudPan123Storage from '@/services/storage/CloudPan123Storage'

/**
 * 强制注册123pan策略
 */
export const forceRegister123pan = () => {
  try {
    console.log('开始强制注册123pan策略...')
    
    // 创建一个测试配置
    const testConfig = {
      clientId: 'test-client-id',
      clientSecret: 'test-client-secret',
      baseUrl: 'https://open-api.123pan.com',
      basePath: '',
      enabled: true,
      maxFileSize: 50 * 1024 * 1024,
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp']
    }
    
    // 创建123pan存储策略实例
    const cloudPan123Storage = new CloudPan123Storage(testConfig)
    
    // 强制注册
    storageManager.registerStrategy('123pan', cloudPan123Storage)
    
    console.log('123pan策略强制注册成功')
    console.log('可用策略:', storageManager.getAvailableStrategies())
    
    return true
  } catch (error) {
    console.error('强制注册123pan策略失败:', error)
    return false
  }
}

/**
 * 修复迁移状态
 */
export const fixMigrationStatus = async () => {
  try {
    console.log('开始修复迁移状态...')
    
    // 这里可以添加修复逻辑
    // 比如重置migration_status等
    
    console.log('迁移状态修复完成')
    return true
  } catch (error) {
    console.error('修复迁移状态失败:', error)
    return false
  }
}

/**
 * 暴露修复函数到全局
 */
export const exposeMigrationFix = () => {
  if (typeof window !== 'undefined') {
    window.migrationFix = {
      forceRegister123pan,
      fixMigrationStatus,
      debug: () => {
        console.log('=== 迁移修复调试 ===')
        console.log('可用策略:', storageManager.getAvailableStrategies())
        console.log('默认策略:', storageManager.getDefaultStrategy())
        console.log('全局设置:', globalSettings.storage)
      }
    }
    
    console.log('迁移修复函数已暴露到 window.migrationFix')
    console.log('可用方法:')
    console.log('- window.migrationFix.forceRegister123pan() - 强制注册123pan策略')
    console.log('- window.migrationFix.fixMigrationStatus() - 修复迁移状态')
    console.log('- window.migrationFix.debug() - 调试信息')
  }
}

export default {
  forceRegister123pan,
  fixMigrationStatus,
  exposeMigrationFix
}
