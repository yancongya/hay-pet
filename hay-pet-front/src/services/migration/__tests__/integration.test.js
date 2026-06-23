/**
 * 集成测试：验证花费记录图片迁移模块的统一接口改造
 */

import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { ExpenseImageMigrationService } from '../ExpenseImageMigrationService.js'

// Mock dependencies
vi.mock('@/utils/settings.js', () => ({
  globalSettings: {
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
}))

vi.mock('@/services/storage/BinfenCloudS3Storage.js', () => ({
  BinfenCloudS3Storage: vi.fn().mockImplementation(() => ({
    uploadFile: vi.fn().mockResolvedValue({
      success: true,
      path: 'test/path',
      key: 'test/path'
    })
  }))
}))

vi.mock('@/utils/userFolderManager.js', () => ({
  default: {
    generateUserFolder: vi.fn().mockReturnValue('test-user-folder')
  }
}))

// Mock Supabase
const mockSupabase = {
  from: vi.fn().mockReturnThis(),
  select: vi.fn().mockReturnThis(),
  eq: vi.fn().mockReturnThis(),
  limit: vi.fn().mockReturnThis(),
  order: vi.fn().mockResolvedValue({ data: [], error: null }),
  insert: vi.fn().mockResolvedValue({ data: [], error: null }),
  update: vi.fn().mockResolvedValue({ data: [], error: null })
}

describe('ExpenseImageMigrationService Integration Test', () => {
  let service
  let logMessages = []

  beforeEach(() => {
    service = new ExpenseImageMigrationService(mockSupabase)
    logMessages = []
    
    // 设置日志回调
    service.onLog = (message, level) => {
      logMessages.push({ message, level })
    }
  })

  afterEach(() => {
    vi.clearAllMocks()
  })

  describe('初始化测试', () => {
    it('应该成功初始化统一存储门面', () => {
      const result = service.initBinfenStorage()
      
      expect(result).toBe(true)
      expect(service.migrationFacade).toBeDefined()
      expect(service.binfenStorage).toBeDefined() // 向后兼容
      
      // 检查日志
      const successLog = logMessages.find(log => log.message.includes('统一接口'))
      expect(successLog).toBeDefined()
      expect(successLog.level).toBe('success')
    })

    it('应该在配置不完整时失败', async () => {
      // Mock 配置不完整
      const { isBinfenConfigured } = await import('../ConfigReader.js')
      vi.mocked(isBinfenConfigured).mockReturnValue(false)

      const result = service.initBinfenStorage()
      
      expect(result).toBe(false)
      expect(service.migrationFacade).toBeNull()
      
      // 检查错误日志
      const errorLog = logMessages.find(log => log.level === 'error')
      expect(errorLog).toBeDefined()
    })
  })

  describe('上传功能测试', () => {
    beforeEach(() => {
      service.initBinfenStorage()
    })

    it('应该使用统一接口成功上传图片', async () => {
      // Mock 数据
      const recordData = {
        recordId: 'test-record-1',
        record: {
          id: 'test-record-1',
          user_email: 'test@example.com',
          pet_name: 'TestPet',
          created_at: '2024-01-01T00:00:00Z'
        },
        images: [{
          type: 'receipt',
          index: 0,
          originalUrl: 'https://old.url/image.jpg',
          originalPath: 'old/path/image.jpg',
          data: new Blob(['test image data'], { type: 'image/jpeg' }),
          size: 1024
        }]
      }

      // Mock 统一接口返回成功
      const mockUploadResult = {
        success: true,
        data: { key: 'expenses/test-user-folder/TestPet/2024/01/receipt_0.jpg' },
        message: '上传成功',
        meta: { strategy: 'storageManager' }
      }

      vi.spyOn(service.migrationFacade, 'upload').mockResolvedValue(mockUploadResult)

      const result = await service.uploadSingleRecordToS3(recordData)

      expect(result.recordId).toBe('test-record-1')
      expect(result.uploadedImages).toHaveLength(1)
      expect(result.uploadedImages[0]).toMatchObject({
        type: 'receipt',
        index: 0,
        s3Path: 'expenses/test-user-folder/TestPet/2024/01/receipt_0.jpg',
        s3Key: 'expenses/test-user-folder/TestPet/2024/01/receipt_0.jpg',
        size: 1024
      })

      // 验证调用了统一接口
      expect(service.migrationFacade.upload).toHaveBeenCalledWith(
        recordData.images[0].data,
        expect.stringContaining('expenses/')
      )

      // 检查成功日志
      const successLog = logMessages.find(log => 
        log.message.includes('图片上传成功') && log.message.includes('策略: storageManager')
      )
      expect(successLog).toBeDefined()
      expect(successLog.level).toBe('success')
    })

    it('应该正确处理上传失败', async () => {
      const recordData = {
        recordId: 'test-record-1',
        record: {
          id: 'test-record-1',
          user_email: 'test@example.com',
          pet_name: 'TestPet',
          created_at: '2024-01-01T00:00:00Z'
        },
        images: [{
          type: 'receipt',
          index: 0,
          originalUrl: 'https://old.url/image.jpg',
          originalPath: 'old/path/image.jpg',
          data: new Blob(['test image data'], { type: 'image/jpeg' }),
          size: 1024
        }]
      }

      // Mock 统一接口返回失败
      const mockUploadResult = {
        success: false,
        errorCode: 'MIG.UPLOAD.FAIL',
        message: '上传失败：网络错误'
      }

      vi.spyOn(service.migrationFacade, 'upload').mockResolvedValue(mockUploadResult)

      await expect(service.uploadSingleRecordToS3(recordData)).rejects.toThrow(
        '[MIG.UPLOAD.FAIL] 上传失败：网络错误'
      )
    })

    it('应该支持重试机制', async () => {
      const recordData = {
        recordId: 'test-record-1',
        record: {
          id: 'test-record-1',
          user_email: 'test@example.com',
          pet_name: 'TestPet',
          created_at: '2024-01-01T00:00:00Z'
        },
        images: [{
          type: 'receipt',
          index: 0,
          originalUrl: 'https://old.url/image.jpg',
          originalPath: 'old/path/image.jpg',
          data: new Blob(['test image data'], { type: 'image/jpeg' }),
          size: 1024
        }]
      }

      // Mock 第一次失败，第二次成功
      const mockUpload = vi.spyOn(service.migrationFacade, 'upload')
        .mockRejectedValueOnce(new Error('network error'))
        .mockResolvedValueOnce({
          success: true,
          data: { key: 'test/path' },
          message: '重试成功',
          meta: { strategy: 'binfenStorage' }
        })

      const result = await service.uploadSingleRecordToS3(recordData)

      expect(result.recordId).toBe('test-record-1')
      expect(mockUpload).toHaveBeenCalledTimes(2) // 第一次失败，重试一次成功
    })
  })

  describe('向后兼容性测试', () => {
    it('应该保持原有的回调机制', () => {
      let progressCalled = false
      let statsCalled = false

      service.onProgress = () => { progressCalled = true }
      service.onStatsUpdate = () => { statsCalled = true }

      // 模拟调用原有方法
      service.updateProgress(50, '测试进度')
      service.updateStats({ success: 1 })

      expect(progressCalled).toBe(true)
      expect(statsCalled).toBe(true)
    })

    it('应该保持原有的错误处理格式', () => {
      const errorMessage = '测试错误'
      service.log(errorMessage, 'error')

      const errorLog = logMessages.find(log => log.message === errorMessage)
      expect(errorLog).toBeDefined()
      expect(errorLog.level).toBe('error')
    })
  })
})
