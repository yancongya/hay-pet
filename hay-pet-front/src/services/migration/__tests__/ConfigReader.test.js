/**
 * ConfigReader 单元测试
 */

import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import {
  getBinfenS3Config,
  isBinfenConfigured,
  testBinfenConnection,
  getStrategyInfo,
  getConfigSource,
  validateConfig,
  createBinfenStorage
} from '../ConfigReader.js'

// Mock dependencies
vi.mock('@/utils/settings.js', () => {
  const mockGlobalSettings = {
    storage: {
      binfenS3: {
        accessKeyId: 'test-access-key',
        secretAccessKey: 'test-secret-key',
        endpoint: 'https://test.endpoint.com',
        bucket: 'test-bucket',
        region: 'us-east-1'
      }
    }
  }
  return {
    globalSettings: mockGlobalSettings
  }
})

vi.mock('@/services/storage/BinfenS3Client.js', () => ({
  BinfenS3Client: vi.fn().mockImplementation(() => ({
    testConnection: vi.fn().mockResolvedValue({
      success: true,
      message: '连接测试成功'
    })
  }))
}))

vi.mock('@/services/storage/BinfenCloudS3Storage.js', () => ({
  BinfenCloudS3Storage: vi.fn().mockImplementation(() => ({
    name: 'binfen'
  }))
}))

describe('ConfigReader', () => {
  let mockGlobalSettings

  beforeEach(async () => {
    // 获取 mock 的 globalSettings
    const { globalSettings } = await import('@/utils/settings.js')
    mockGlobalSettings = globalSettings

    // 重置 mock 配置
    mockGlobalSettings.storage.binfenS3 = {
      accessKeyId: 'test-access-key',
      secretAccessKey: 'test-secret-key',
      endpoint: 'https://test.endpoint.com',
      bucket: 'test-bucket',
      region: 'us-east-1'
    }

    // 清理环境变量
    delete import.meta.env.VITE_BINFEN_S3_ACCESS_KEY_ID
    delete import.meta.env.VITE_BINFEN_S3_SECRET_ACCESS_KEY
    delete import.meta.env.VITE_BINFEN_S3_ENDPOINT
    delete import.meta.env.VITE_BINFEN_S3_BUCKET
    delete import.meta.env.VITE_BINFEN_S3_REGION
  })

  afterEach(() => {
    vi.clearAllMocks()
  })

  describe('getBinfenS3Config', () => {
    it('应该从 globalSettings 读取配置', () => {
      const config = getBinfenS3Config()
      
      expect(config).toEqual({
        accessKeyId: 'test-access-key',
        secretAccessKey: 'test-secret-key',
        endpoint: 'https://test.endpoint.com',
        bucket: 'test-bucket',
        region: 'us-east-1'
      })
    })

    it('应该从环境变量读取配置当 globalSettings 不完整时', async () => {
      // Mock globalSettings 为空
      mockGlobalSettings.storage.binfenS3 = {}

      // 设置环境变量
      import.meta.env.VITE_BINFEN_S3_ACCESS_KEY_ID = 'env-access-key'
      import.meta.env.VITE_BINFEN_S3_SECRET_ACCESS_KEY = 'env-secret-key'
      import.meta.env.VITE_BINFEN_S3_ENDPOINT = 'https://env.endpoint.com'
      import.meta.env.VITE_BINFEN_S3_BUCKET = 'env-bucket'

      const config = getBinfenS3Config()

      expect(config).toEqual({
        accessKeyId: 'env-access-key',
        secretAccessKey: 'env-secret-key',
        endpoint: 'https://env.endpoint.com',
        bucket: 'env-bucket',
        region: 'us-east-1'
      })
    })

    it('应该返回空配置当没有有效配置时', async () => {
      // Mock globalSettings 为空
      mockGlobalSettings.storage.binfenS3 = {}

      const config = getBinfenS3Config()

      expect(config).toEqual({
        accessKeyId: '',
        secretAccessKey: '',
        endpoint: '',
        bucket: '',
        region: 'us-east-1'
      })
    })
  })

  describe('isBinfenConfigured', () => {
    it('应该返回 true 当配置完整时', () => {
      expect(isBinfenConfigured()).toBe(true)
    })

    it('应该返回 false 当配置不完整时', async () => {
      mockGlobalSettings.storage.binfenS3 = {
        accessKeyId: 'test-key',
        // 缺少其他必需字段
      }

      expect(isBinfenConfigured()).toBe(false)
    })
  })

  describe('testBinfenConnection', () => {
    it('应该成功测试连接', async () => {
      const result = await testBinfenConnection()
      
      expect(result).toEqual({
        success: true,
        message: '连接测试成功'
      })
    })

    it('应该返回配置不完整错误', async () => {
      mockGlobalSettings.storage.binfenS3 = {}

      const result = await testBinfenConnection()

      expect(result).toEqual({
        success: false,
        message: '缤纷云S3配置不完整，请检查AccessKey、SecretKey、Endpoint和Bucket配置'
      })
    })

    it('应该处理连接异常', async () => {
      // 确保配置完整，但连接失败
      const { BinfenS3Client } = await import('@/services/storage/BinfenS3Client.js')
      BinfenS3Client.mockImplementation(() => ({
        testConnection: vi.fn().mockRejectedValue(new Error('网络错误'))
      }))

      const result = await testBinfenConnection()

      expect(result.success).toBe(false)
      expect(result.message).toContain('连接测试异常')
    })
  })

  describe('getStrategyInfo', () => {
    it('应该返回存储策略信息', () => {
      const mockStorageManager = {
        getAvailableStrategies: vi.fn().mockReturnValue(['supabase', 'binfen']),
        getDefaultStrategy: vi.fn().mockReturnValue('binfen')
      }

      const info = getStrategyInfo(mockStorageManager)
      
      expect(info).toEqual({
        available: ['supabase', 'binfen'],
        default: 'binfen'
      })
    })

    it('应该处理空的 storageManager', () => {
      const info = getStrategyInfo(null)
      
      expect(info).toEqual({
        available: [],
        default: 'supabase'
      })
    })

    it('应该处理 storageManager 方法调用异常', () => {
      const mockStorageManager = {
        getAvailableStrategies: vi.fn().mockImplementation(() => {
          throw new Error('方法调用失败')
        })
      }

      const info = getStrategyInfo(mockStorageManager)
      
      expect(info).toEqual({
        available: [],
        default: 'supabase'
      })
    })
  })

  describe('getConfigSource', () => {
    it('应该识别 globalSettings 作为配置来源', () => {
      const source = getConfigSource()
      
      expect(source.source).toBe('globalSettings')
      expect(source.hasGlobalConfig).toBe(true)
      expect(source.hasEnvConfig).toBe(false)
    })

    it('应该识别环境变量作为配置来源', async () => {
      mockGlobalSettings.storage.binfenS3 = {}

      import.meta.env.VITE_BINFEN_S3_ACCESS_KEY_ID = 'env-key'
      import.meta.env.VITE_BINFEN_S3_SECRET_ACCESS_KEY = 'env-secret'
      import.meta.env.VITE_BINFEN_S3_ENDPOINT = 'https://env.com'
      import.meta.env.VITE_BINFEN_S3_BUCKET = 'env-bucket'

      const source = getConfigSource()

      expect(source.source).toBe('environment')
      expect(source.hasGlobalConfig).toBe(false)
      expect(source.hasEnvConfig).toBe(true)
    })
  })

  describe('validateConfig', () => {
    it('应该验证有效配置', () => {
      const config = {
        accessKeyId: 'valid-access-key-123',
        secretAccessKey: 'valid-secret-key-with-enough-length',
        endpoint: 'https://valid.endpoint.com',
        bucket: 'valid-bucket'
      }

      const result = validateConfig(config)
      
      expect(result.valid).toBe(true)
      expect(result.errors).toHaveLength(0)
    })

    it('应该检测缺少必需字段', () => {
      const config = {
        accessKeyId: 'test-key'
        // 缺少其他必需字段
      }

      const result = validateConfig(config)
      
      expect(result.valid).toBe(false)
      expect(result.errors).toContain('缺少必需字段: secretAccessKey')
      expect(result.errors).toContain('缺少必需字段: endpoint')
      expect(result.errors).toContain('缺少必需字段: bucket')
    })

    it('应该生成格式警告', () => {
      const config = {
        accessKeyId: 'short',
        secretAccessKey: 'short',
        endpoint: 'invalid-endpoint',
        bucket: 'test-bucket'
      }

      const result = validateConfig(config)
      
      expect(result.warnings).toContain('endpoint应该以http://或https://开头')
      expect(result.warnings).toContain('accessKeyId长度可能过短')
      expect(result.warnings).toContain('secretAccessKey长度可能过短')
    })

    it('应该处理空配置', () => {
      const result = validateConfig(null)
      
      expect(result.valid).toBe(false)
      expect(result.errors).toContain('配置对象为空')
    })
  })

  describe('createBinfenStorage', () => {
    it('应该创建 BinfenCloudS3Storage 实例', () => {
      const storage = createBinfenStorage()
      
      expect(storage).toBeDefined()
      expect(storage.name).toBe('binfen')
    })

    it('应该返回 null 当配置不完整时', async () => {
      mockGlobalSettings.storage.binfenS3 = {}

      const storage = createBinfenStorage()

      expect(storage).toBeNull()
    })
  })
})
