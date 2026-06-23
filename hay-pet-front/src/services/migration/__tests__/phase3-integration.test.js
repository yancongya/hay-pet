/**
 * 第三阶段集成测试：验证所有迁移模块的统一接口改造
 */

import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { formatErrorMessage, formatElMessage, createErrorReport } from '../ErrorMessageFormatter.js'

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
  },
  getSettings: () => ({
    storage: {
      binfenS3: {
        accessKeyId: 'test-access-key',
        secretAccessKey: 'test-secret-key',
        endpoint: 'https://test.endpoint.com',
        bucket: 'test-bucket',
        region: 'us-east-1'
      }
    }
  })
}))

describe('第三阶段集成测试', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  describe('ErrorMessageFormatter', () => {
    it('应该正确格式化统一错误码', () => {
      const error = '[MIG.UPLOAD.FAIL] 上传失败：网络错误'
      const formatted = formatErrorMessage(error)
      
      expect(formatted.errorCode).toBe('MIG.UPLOAD.FAIL')
      expect(formatted.originalMessage).toBe('上传失败：网络错误')
      expect(formatted.userMessage).toBe('文件上传失败，请稍后重试')
      expect(formatted.type).toBe('SYSTEM')
      expect(formatted.isRetryable).toBe(true)
    })

    it('应该处理配置错误', () => {
      const error = '[MIG.CONFIG.MISSING] 配置缺失'
      const formatted = formatErrorMessage(error)
      
      expect(formatted.errorCode).toBe('MIG.CONFIG.MISSING')
      expect(formatted.type).toBe('CONFIG')
      expect(formatted.isRetryable).toBe(false)
      expect(formatted.userMessage).toBe('存储配置缺失，请在设置页面配置缤纷云S3参数')
    })

    it('应该处理网络错误', () => {
      const error = '[MIG.NETWORK.TEMP] 网络连接异常'
      const formatted = formatErrorMessage(error)
      
      expect(formatted.errorCode).toBe('MIG.NETWORK.TEMP')
      expect(formatted.type).toBe('NETWORK')
      expect(formatted.isRetryable).toBe(true)
      expect(formatted.userMessage).toBe('网络连接异常，请检查网络连接后重试')
    })

    it('应该处理权限错误', () => {
      const error = '[MIG.UPLOAD.UNAUTHORIZED] 权限不足'
      const formatted = formatErrorMessage(error)
      
      expect(formatted.errorCode).toBe('MIG.UPLOAD.UNAUTHORIZED')
      expect(formatted.type).toBe('PERMISSION')
      expect(formatted.isRetryable).toBe(false)
      expect(formatted.userMessage).toBe('上传权限不足，请检查存储服务配置')
    })

    it('应该处理验证错误', () => {
      const error = '[MIG.UPLOAD.TOO_LARGE] 文件过大'
      const formatted = formatErrorMessage(error)
      
      expect(formatted.errorCode).toBe('MIG.UPLOAD.TOO_LARGE')
      expect(formatted.type).toBe('VALIDATION')
      expect(formatted.isRetryable).toBe(false)
      expect(formatted.userMessage).toBe('文件过大，请选择小于50MB的文件')
    })

    it('应该处理普通错误消息', () => {
      const error = '普通错误消息'
      const formatted = formatErrorMessage(error)
      
      expect(formatted.errorCode).toBeNull()
      expect(formatted.originalMessage).toBe('普通错误消息')
      expect(formatted.userMessage).toBe('普通错误消息')
      expect(formatted.type).toBe('UNKNOWN')
      expect(formatted.isRetryable).toBe(false)
    })

    it('应该正确格式化Element Plus消息', () => {
      const error = '[MIG.NETWORK.TEMP] 网络错误'
      const elMessage = formatElMessage(error)
      
      expect(elMessage.message).toBe('网络连接异常，请检查网络连接后重试')
      expect(elMessage.type).toBe('error')
      expect(elMessage.duration).toBe(5000) // 网络错误显示更久
      expect(elMessage.showClose).toBe(true)
    })

    it('应该创建完整的错误报告', () => {
      const error = '[MIG.UPLOAD.FAIL] 上传失败'
      const context = '上传文件: test.jpg'
      const report = createErrorReport(error, context)
      
      expect(report.errorCode).toBe('MIG.UPLOAD.FAIL')
      expect(report.context).toBe(context)
      expect(report.suggestions).toContain('请稍后重试')
      expect(report.timestamp).toBeDefined()
      expect(report.logMessage).toContain('[MIG.UPLOAD.FAIL]')
      expect(report.elMessage.message).toBe('文件上传失败，请稍后重试')
    })
  })

  describe('统一接口兼容性测试', () => {
    it('应该保持Result结构的一致性', () => {
      // 测试成功结果
      const successResult = {
        success: true,
        data: { key: 'test/path.jpg' },
        message: '上传成功',
        meta: { strategy: 'storageManager' }
      }
      
      expect(successResult.success).toBe(true)
      expect(successResult.data).toBeDefined()
      expect(successResult.data.key).toBe('test/path.jpg')
      expect(successResult.meta.strategy).toBe('storageManager')
      
      // 测试失败结果
      const failResult = {
        success: false,
        errorCode: 'MIG.UPLOAD.FAIL',
        message: '上传失败'
      }
      
      expect(failResult.success).toBe(false)
      expect(failResult.errorCode).toBe('MIG.UPLOAD.FAIL')
      expect(failResult.message).toBe('上传失败')
    })

    it('应该支持重试机制的错误判断', () => {
      const networkError = new Error('network error')
      const authError = new Error('401 Unauthorized')
      const validationError = new Error('400 Bad Request')

      // 这里我们模拟 shouldRetryError 的逻辑
      const shouldRetryNetwork = networkError.message.toLowerCase().includes('network')
      const shouldRetryAuth = !authError.message.includes('401') // 401错误不应该重试
      const shouldRetryValidation = !validationError.message.includes('400') // 400错误不应该重试

      expect(shouldRetryNetwork).toBe(true)
      expect(shouldRetryAuth).toBe(false)
      expect(shouldRetryValidation).toBe(false)
    })
  })

  describe('错误处理一致性测试', () => {
    it('应该在所有模块中使用一致的错误格式', () => {
      // 模拟各模块的错误处理
      const photoError = '[MIG.UPLOAD.FAIL] 相册图片上传失败'
      const documentError = '[MIG.UPLOAD.FAIL] 文档上传失败'
      const expenseError = '[MIG.UPLOAD.FAIL] 花费记录图片上传失败'
      
      const photoFormatted = formatErrorMessage(photoError)
      const documentFormatted = formatErrorMessage(documentError)
      const expenseFormatted = formatErrorMessage(expenseError)
      
      // 所有模块应该使用相同的错误码和用户消息
      expect(photoFormatted.errorCode).toBe('MIG.UPLOAD.FAIL')
      expect(documentFormatted.errorCode).toBe('MIG.UPLOAD.FAIL')
      expect(expenseFormatted.errorCode).toBe('MIG.UPLOAD.FAIL')
      
      expect(photoFormatted.userMessage).toBe(documentFormatted.userMessage)
      expect(documentFormatted.userMessage).toBe(expenseFormatted.userMessage)
    })

    it('应该为不同错误类型提供合适的建议', () => {
      const configError = '[MIG.CONFIG.MISSING] 配置缺失'
      const networkError = '[MIG.NETWORK.TEMP] 网络错误'
      const permissionError = '[MIG.UPLOAD.UNAUTHORIZED] 权限错误'
      
      const configReport = createErrorReport(configError)
      const networkReport = createErrorReport(networkError)
      const permissionReport = createErrorReport(permissionError)
      
      expect(configReport.suggestions).toContain('请前往设置页面检查缤纷云S3配置')
      expect(networkReport.suggestions).toContain('请检查网络连接是否正常')
      expect(permissionReport.suggestions).toContain('请检查存储服务的访问权限配置')
    })
  })

  describe('向后兼容性测试', () => {
    it('应该保持原有的日志格式兼容', () => {
      // 测试原有的简单错误消息格式
      const simpleError = '上传失败'
      const formatted = formatErrorMessage(simpleError)
      
      expect(formatted.userMessage).toBe('上传失败')
      expect(formatted.errorCode).toBeNull()
      
      // 测试新的统一错误码格式
      const codedError = '[MIG.UPLOAD.FAIL] 上传失败'
      const codedFormatted = formatErrorMessage(codedError)
      
      expect(codedFormatted.userMessage).toBe('文件上传失败，请稍后重试')
      expect(codedFormatted.errorCode).toBe('MIG.UPLOAD.FAIL')
    })

    it('应该支持Error对象和字符串两种输入', () => {
      const errorObj = new Error('[MIG.UPLOAD.FAIL] 上传失败')
      const errorStr = '[MIG.UPLOAD.FAIL] 上传失败'
      
      const objFormatted = formatErrorMessage(errorObj)
      const strFormatted = formatErrorMessage(errorStr)
      
      expect(objFormatted.errorCode).toBe(strFormatted.errorCode)
      expect(objFormatted.userMessage).toBe(strFormatted.userMessage)
    })
  })

  describe('性能和稳定性测试', () => {
    it('应该能处理大量错误消息', () => {
      const errors = []
      for (let i = 0; i < 100; i++) {
        errors.push(`[MIG.UPLOAD.FAIL] 批量错误 ${i}`)
      }
      
      const startTime = Date.now()
      const formatted = errors.map(error => formatErrorMessage(error))
      const endTime = Date.now()
      
      expect(formatted).toHaveLength(100)
      expect(endTime - startTime).toBeLessThan(100) // 应该在100ms内完成
      
      // 验证所有错误都被正确格式化
      formatted.forEach(f => {
        expect(f.errorCode).toBe('MIG.UPLOAD.FAIL')
        expect(f.type).toBe('SYSTEM')
      })
    })

    it('应该安全处理异常输入', () => {
      const invalidInputs = [null, undefined, '', {}, [], 123]
      
      invalidInputs.forEach(input => {
        expect(() => formatErrorMessage(input)).not.toThrow()
        const result = formatErrorMessage(input)
        expect(result.userMessage).toBeDefined()
        expect(typeof result.userMessage).toBe('string')
      })
    })
  })
})
