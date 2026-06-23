/**
 * MigrationStorageFacade 单元测试
 */

import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import {
  MigrationStorageFacade,
  Result,
  tryWithRetry,
  shouldRetryError
} from '../MigrationStorageFacade.js'

// Mock dependencies
vi.mock('../ConfigReader.js', () => ({
  getBinfenS3Config: vi.fn().mockReturnValue({
    accessKeyId: 'test-key',
    secretAccessKey: 'test-secret',
    endpoint: 'https://test.com',
    bucket: 'test-bucket',
    region: 'us-east-1'
  }),
  isBinfenConfigured: vi.fn().mockReturnValue(true),
  createBinfenStorage: vi.fn().mockReturnValue({
    uploadFile: vi.fn().mockResolvedValue({ success: true, path: 'test/path' }),
    getDownloadUrl: vi.fn().mockResolvedValue({ success: true, downloadUrl: 'https://test.com/url' }),
    getFileContent: vi.fn().mockResolvedValue({ success: true, content: new Blob(['test']) }),
    deleteObject: vi.fn().mockResolvedValue({ success: true })
  })
}))

vi.mock('@/services/storage/BinfenS3Client.js', () => ({
  BinfenS3Client: vi.fn().mockImplementation(() => ({
    uploadFile: vi.fn().mockResolvedValue({ success: true, key: 'test/key' }),
    headObject: vi.fn().mockResolvedValue({ success: true })
  }))
}))

describe('Result', () => {
  it('应该创建成功结果', () => {
    const result = Result.ok({ test: 'data' }, '操作成功')
    
    expect(result.success).toBe(true)
    expect(result.data).toEqual({ test: 'data' })
    expect(result.message).toBe('操作成功')
    expect(result.errorCode).toBeNull()
  })

  it('应该创建失败结果', () => {
    const result = Result.fail('TEST.ERROR', '操作失败')
    
    expect(result.success).toBe(false)
    expect(result.data).toBeNull()
    expect(result.errorCode).toBe('TEST.ERROR')
    expect(result.message).toBe('操作失败')
  })
})

describe('MigrationStorageFacade', () => {
  let facade
  let mockStorageManager
  let mockS3Client

  beforeEach(() => {
    mockStorageManager = {
      getStrategy: vi.fn().mockReturnValue({
        upload: vi.fn().mockResolvedValue({ success: true, path: 'storage/path' })
      })
    }

    mockS3Client = {
      uploadFile: vi.fn().mockResolvedValue({ success: true, key: 's3/key' }),
      headObject: vi.fn().mockResolvedValue({ success: true })
    }

    facade = new MigrationStorageFacade({
      storageManager: mockStorageManager,
      s3Client: mockS3Client
    })
  })

  afterEach(() => {
    vi.clearAllMocks()
  })

  describe('upload', () => {
    const mockFile = new File(['test content'], 'test.jpg', { type: 'image/jpeg' })

    it('应该通过 StorageManager 成功上传', async () => {
      const result = await facade.upload(mockFile, 'test/path.jpg')
      
      expect(result.success).toBe(true)
      expect(result.data.key).toBe('storage/path')
      expect(result.message).toContain('StorageManager上传成功')
      expect(mockStorageManager.getStrategy).toHaveBeenCalledWith('binfen')
    })

    it('应该降级到 BinfenCloudS3Storage', async () => {
      // Mock StorageManager 失败
      mockStorageManager.getStrategy.mockImplementation(() => {
        throw new Error('StorageManager 失败')
      })

      const result = await facade.upload(mockFile, 'test/path.jpg')
      
      expect(result.success).toBe(true)
      expect(result.data.key).toBe('test/path')
      expect(result.message).toContain('BinfenCloudS3Storage上传成功')
    })

    it('应该降级到 S3Client 直连', async () => {
      // Mock 前两个策略都失败
      mockStorageManager.getStrategy.mockImplementation(() => {
        throw new Error('StorageManager 失败')
      })

      const { createBinfenStorage } = await import('../ConfigReader.js')
      createBinfenStorage.mockReturnValue({
        uploadFile: vi.fn().mockRejectedValue(new Error('BinfenStorage 失败'))
      })

      const result = await facade.upload(mockFile, 'test/path.jpg')
      
      expect(result.success).toBe(true)
      expect(result.data.key).toBe('s3/key')
      expect(result.message).toContain('S3Client直连上传成功')
    })

    it('应该验证文件参数', async () => {
      const result = await facade.upload(null, 'test/path.jpg')
      
      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.UPLOAD.INVALID_FILE')
    })

    it('应该验证路径参数', async () => {
      const result = await facade.upload(mockFile, '')
      
      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.PATH.INVALID')
    })

    it('应该检查路径长度', async () => {
      const longPath = 'a'.repeat(1001)
      const result = await facade.upload(mockFile, longPath)
      
      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.PATH.TOO_LONG')
    })

    it('应该检查文件大小', async () => {
      // 创建一个大文件 mock
      const largeFile = {
        size: 60 * 1024 * 1024, // 60MB
        name: 'large.jpg',
        type: 'image/jpeg'
      }

      const result = await facade.upload(largeFile, 'test/path.jpg')
      
      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.UPLOAD.TOO_LARGE')
    })

    it('应该处理权限错误', async () => {
      // 让所有策略都抛出权限错误
      mockStorageManager.getStrategy.mockImplementation(() => {
        throw new Error('401 Unauthorized')
      })

      const { createBinfenStorage } = await import('../ConfigReader.js')
      createBinfenStorage.mockReturnValue({
        uploadFile: vi.fn().mockRejectedValue(new Error('401 Unauthorized'))
      })

      mockS3Client.uploadFile.mockResolvedValue({ success: false, error: '401 Unauthorized' })

      const result = await facade.upload(mockFile, 'test/path.jpg')

      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.UPLOAD.FAIL')
      expect(result.message).toContain('401 Unauthorized')
    })
  })

  describe('getUrl', () => {
    it('应该通过 StorageManager 获取URL', async () => {
      const mockUrl = 'https://test.com/file.jpg'
      facade.storageManager = {
        getUrl: vi.fn().mockResolvedValue(mockUrl)
      }

      const result = await facade.getUrl('test/path.jpg')
      
      expect(result.success).toBe(true)
      expect(result.data.url).toBe(mockUrl)
      expect(result.message).toContain('StorageManager获取URL成功')
    })

    it('应该降级到 BinfenCloudS3Storage', async () => {
      facade.storageManager = {
        getUrl: vi.fn().mockRejectedValue(new Error('StorageManager 失败'))
      }

      // 确保 binfenStorage mock 正确
      const { createBinfenStorage } = await import('../ConfigReader.js')
      createBinfenStorage.mockReturnValue({
        getDownloadUrl: vi.fn().mockResolvedValue({ success: true, downloadUrl: 'https://test.com/url' })
      })

      // 重新初始化 facade
      await facade.initialize()

      const result = await facade.getUrl('test/path.jpg')

      expect(result.success).toBe(true)
      expect(result.data.url).toBe('https://test.com/url')
      expect(result.message).toContain('BinfenCloudS3Storage获取URL成功')
    })

    it('应该手动拼接URL作为最后降级', async () => {
      facade.storageManager = {
        getUrl: vi.fn().mockRejectedValue(new Error('StorageManager 失败'))
      }

      const { createBinfenStorage } = await import('../ConfigReader.js')
      createBinfenStorage.mockReturnValue({
        getDownloadUrl: vi.fn().mockRejectedValue(new Error('BinfenStorage 失败'))
      })

      const result = await facade.getUrl('test/path.jpg')
      
      expect(result.success).toBe(true)
      expect(result.data.url).toBe('https://test.com/test-bucket/test/path.jpg')
      expect(result.message).toContain('手动拼接获取URL')
    })

    it('应该验证路径参数', async () => {
      const result = await facade.getUrl('')
      
      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.PATH.INVALID')
    })
  })

  describe('exists', () => {
    it('应该检查文件存在性', async () => {
      const result = await facade.exists('test/path.jpg')
      
      expect(result.success).toBe(true)
      expect(result.data.exists).toBe(true)
    })

    it('应该处理文件不存在', async () => {
      mockS3Client.headObject.mockRejectedValue(new Error('404 NotFound'))

      const result = await facade.exists('test/nonexistent.jpg')
      
      expect(result.success).toBe(true)
      expect(result.data.exists).toBe(false)
    })

    it('应该验证路径参数', async () => {
      const result = await facade.exists('')
      
      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.PATH.INVALID')
    })
  })

  describe('download', () => {
    it('应该成功下载文件', async () => {
      // 确保 binfenStorage mock 正确
      const { createBinfenStorage } = await import('../ConfigReader.js')
      createBinfenStorage.mockReturnValue({
        getFileContent: vi.fn().mockResolvedValue({ success: true, content: new Blob(['test']) })
      })

      // 重新初始化 facade
      await facade.initialize()

      const result = await facade.download('test/path.jpg')

      expect(result.success).toBe(true)
      expect(result.data.blob).toBeInstanceOf(Blob)
    })

    it('应该处理文件不存在', async () => {
      const { createBinfenStorage } = await import('../ConfigReader.js')
      createBinfenStorage.mockReturnValue({
        getFileContent: vi.fn().mockResolvedValue({ success: false })
      })

      const result = await facade.download('test/nonexistent.jpg')
      
      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.READ.NOT_FOUND')
    })
  })

  describe('remove', () => {
    it('应该成功删除文件', async () => {
      // 确保 binfenStorage mock 正确
      const { createBinfenStorage } = await import('../ConfigReader.js')
      createBinfenStorage.mockReturnValue({
        deleteObject: vi.fn().mockResolvedValue({ success: true })
      })

      // 重新初始化 facade
      await facade.initialize()

      const result = await facade.remove('test/path.jpg')

      expect(result.success).toBe(true)
      expect(result.data.removed).toBe(true)
    })

    it('应该验证路径参数', async () => {
      const result = await facade.remove('')
      
      expect(result.success).toBe(false)
      expect(result.errorCode).toBe('MIG.PATH.INVALID')
    })
  })
})

describe('tryWithRetry', () => {
  it('应该在第一次尝试成功时返回结果', async () => {
    const operation = vi.fn().mockResolvedValue('success')
    
    const result = await tryWithRetry(operation)
    
    expect(result).toBe('success')
    expect(operation).toHaveBeenCalledTimes(1)
  })

  it('应该重试失败的操作', async () => {
    const operation = vi.fn()
      .mockRejectedValueOnce(new Error('network error'))
      .mockResolvedValue('success')

    const result = await tryWithRetry(operation, {
      retries: 2,
      baseDelay: 10,
      retryOn: shouldRetryError
    })

    expect(result).toBe('success')
    expect(operation).toHaveBeenCalledTimes(2)
  })

  it('应该在重试次数用完后抛出错误', async () => {
    const operation = vi.fn().mockRejectedValue(new Error('network error'))

    await expect(tryWithRetry(operation, {
      retries: 1,
      baseDelay: 10,
      retryOn: shouldRetryError
    })).rejects.toThrow('network error')

    expect(operation).toHaveBeenCalledTimes(2)
  })
})

describe('shouldRetryError', () => {
  it('应该重试网络错误', () => {
    expect(shouldRetryError(new Error('Network error'))).toBe(true)
    expect(shouldRetryError(new Error('timeout'))).toBe(true)
    expect(shouldRetryError(new Error('ECONNRESET'))).toBe(true)
  })

  it('应该重试5xx错误', () => {
    expect(shouldRetryError(new Error('500 Internal Server Error'))).toBe(true)
    expect(shouldRetryError(new Error('502 Bad Gateway'))).toBe(true)
    expect(shouldRetryError(new Error('503 Service Unavailable'))).toBe(true)
  })

  it('应该重试429限流错误', () => {
    expect(shouldRetryError(new Error('429 Too Many Requests'))).toBe(true)
    expect(shouldRetryError(new Error('Rate limit exceeded'))).toBe(true)
  })

  it('不应该重试其他错误', () => {
    expect(shouldRetryError(new Error('401 Unauthorized'))).toBe(false)
    expect(shouldRetryError(new Error('404 Not Found'))).toBe(false)
    expect(shouldRetryError(new Error('400 Bad Request'))).toBe(false)
  })
})
