/**
 * 数据迁移统一配置读取器
 * 负责统一读取和校验缤纷云S3配置，支持从globalSettings和环境变量读取
 */

import { globalSettings } from '@/utils/settings.js'
import { BinfenS3Client } from '@/services/storage/BinfenS3Client.js'
import { BinfenCloudS3Storage } from '@/services/storage/BinfenCloudS3Storage.js'

/**
 * 统一读取缤纷云S3配置
 * 优先级：1) globalSettings.storage.binfenS3 2) 环境变量 3) 空配置
 * @returns {Object} S3配置对象
 */
export function getBinfenS3Config() {
  // 1. 优先从 globalSettings 读取
  const globalConfig = globalSettings.storage?.binfenS3
  if (globalConfig && globalConfig.accessKeyId && globalConfig.secretAccessKey && globalConfig.endpoint && globalConfig.bucket) {
    return {
      accessKeyId: globalConfig.accessKeyId,
      secretAccessKey: globalConfig.secretAccessKey,
      endpoint: globalConfig.endpoint,
      bucket: globalConfig.bucket,
      region: globalConfig.region || 'us-east-1'
    }
  }

  // 2. 从环境变量读取
  const envConfig = {
    accessKeyId: import.meta.env.VITE_BINFEN_S3_ACCESS_KEY_ID || '',
    secretAccessKey: import.meta.env.VITE_BINFEN_S3_SECRET_ACCESS_KEY || '',
    endpoint: import.meta.env.VITE_BINFEN_S3_ENDPOINT || '',
    bucket: import.meta.env.VITE_BINFEN_S3_BUCKET || '',
    region: import.meta.env.VITE_BINFEN_S3_REGION || 'us-east-1'
  }

  if (envConfig.accessKeyId && envConfig.secretAccessKey && envConfig.endpoint && envConfig.bucket) {
    return envConfig
  }

  // 3. 返回空配置
  return {
    accessKeyId: '',
    secretAccessKey: '',
    endpoint: '',
    bucket: '',
    region: 'us-east-1'
  }
}

/**
 * 快速判断缤纷云S3配置完整性
 * @returns {boolean} 配置是否完整
 */
export function isBinfenConfigured() {
  const config = getBinfenS3Config()
  return !!(config.accessKeyId && config.secretAccessKey && config.endpoint && config.bucket)
}

/**
 * 测试缤纷云S3连接
 * 复用现有的BinfenS3Client连接测试逻辑
 * @returns {Promise<{success: boolean, message: string}>} 连接测试结果
 */
export async function testBinfenConnection() {
  try {
    const config = getBinfenS3Config()
    
    if (!isBinfenConfigured()) {
      return {
        success: false,
        message: '缤纷云S3配置不完整，请检查AccessKey、SecretKey、Endpoint和Bucket配置'
      }
    }

    // 使用BinfenS3Client进行连接测试
    const client = new BinfenS3Client(config)
    const result = await client.testConnection()
    
    return {
      success: result.success,
      message: result.message || (result.success ? '连接测试成功' : '连接测试失败')
    }
  } catch (error) {
    return {
      success: false,
      message: `连接测试异常: ${error.message}`
    }
  }
}

/**
 * 获取存储策略信息
 * @param {StorageManager} storageManager 存储管理器实例
 * @returns {Object} 策略信息
 */
export function getStrategyInfo(storageManager) {
  if (!storageManager) {
    return {
      available: [],
      default: 'supabase'
    }
  }

  try {
    const available = storageManager.getAvailableStrategies?.() || []
    const defaultStrategy = storageManager.getDefaultStrategy?.() || 'supabase'
    
    return {
      available,
      default: defaultStrategy
    }
  } catch (error) {
    console.warn('[ConfigReader] 获取存储策略信息失败:', error)
    return {
      available: [],
      default: 'supabase'
    }
  }
}

/**
 * 获取配置来源信息（用于调试）
 * @returns {Object} 配置来源信息
 */
export function getConfigSource() {
  const globalConfig = globalSettings.storage?.binfenS3
  const hasGlobalConfig = !!(globalConfig && globalConfig.accessKeyId && globalConfig.secretAccessKey && globalConfig.endpoint && globalConfig.bucket)
  
  const envConfig = {
    accessKeyId: import.meta.env.VITE_BINFEN_S3_ACCESS_KEY_ID || '',
    secretAccessKey: import.meta.env.VITE_BINFEN_S3_SECRET_ACCESS_KEY || '',
    endpoint: import.meta.env.VITE_BINFEN_S3_ENDPOINT || '',
    bucket: import.meta.env.VITE_BINFEN_S3_BUCKET || ''
  }
  const hasEnvConfig = !!(envConfig.accessKeyId && envConfig.secretAccessKey && envConfig.endpoint && envConfig.bucket)

  return {
    source: hasGlobalConfig ? 'globalSettings' : (hasEnvConfig ? 'environment' : 'none'),
    hasGlobalConfig,
    hasEnvConfig,
    globalConfigKeys: hasGlobalConfig ? Object.keys(globalConfig).filter(k => globalConfig[k]) : [],
    envConfigKeys: hasEnvConfig ? Object.keys(envConfig).filter(k => envConfig[k]) : []
  }
}

/**
 * 验证配置格式
 * @param {Object} config 配置对象
 * @returns {Object} 验证结果
 */
export function validateConfig(config) {
  const errors = []
  const warnings = []

  if (!config) {
    errors.push('配置对象为空')
    return { valid: false, errors, warnings }
  }

  // 必需字段检查
  const requiredFields = ['accessKeyId', 'secretAccessKey', 'endpoint', 'bucket']
  for (const field of requiredFields) {
    if (!config[field] || typeof config[field] !== 'string' || config[field].trim() === '') {
      errors.push(`缺少必需字段: ${field}`)
    }
  }

  // 格式检查
  if (config.endpoint && !config.endpoint.startsWith('http')) {
    warnings.push('endpoint应该以http://或https://开头')
  }

  if (config.accessKeyId && config.accessKeyId.length < 10) {
    warnings.push('accessKeyId长度可能过短')
  }

  if (config.secretAccessKey && config.secretAccessKey.length < 20) {
    warnings.push('secretAccessKey长度可能过短')
  }

  return {
    valid: errors.length === 0,
    errors,
    warnings
  }
}

/**
 * 创建BinfenCloudS3Storage实例
 * 使用统一配置创建存储实例
 * @returns {BinfenCloudS3Storage|null} 存储实例或null
 */
export function createBinfenStorage() {
  try {
    const config = getBinfenS3Config()
    
    if (!isBinfenConfigured()) {
      return null
    }

    return new BinfenCloudS3Storage(config)
  } catch (error) {
    console.error('[ConfigReader] 创建BinfenCloudS3Storage失败:', error)
    return null
  }
}
