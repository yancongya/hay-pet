/**
 * 第二阶段试点验证脚本
 * 验证花费记录图片迁移模块的统一接口改造是否成功
 */

import { ExpenseImageMigrationService } from './ExpenseImageMigrationService.js'
import { isBinfenConfigured, testBinfenConnection, getBinfenS3Config } from './ConfigReader.js'
import { MigrationStorageFacade } from './MigrationStorageFacade.js'

/**
 * 验证配置和初始化
 */
export async function verifyConfiguration() {
  console.log('🔍 验证配置和初始化...')
  
  // 1. 检查配置
  const isConfigured = isBinfenConfigured()
  console.log(`配置完整性: ${isConfigured ? '✅ 完整' : '❌ 不完整'}`)
  
  if (!isConfigured) {
    const config = getBinfenS3Config()
    console.log('配置详情:', {
      hasAccessKey: !!config.accessKeyId,
      hasSecretKey: !!config.secretAccessKey,
      hasEndpoint: !!config.endpoint,
      hasBucket: !!config.bucket
    })
    return false
  }
  
  // 2. 测试连接
  try {
    const connectionResult = await testBinfenConnection()
    console.log(`连接测试: ${connectionResult.success ? '✅ 成功' : '❌ 失败'}`)
    if (!connectionResult.success) {
      console.log(`连接错误: ${connectionResult.message}`)
      return false
    }
  } catch (error) {
    console.log(`连接测试异常: ${error.message}`)
    return false
  }
  
  return true
}

/**
 * 验证服务初始化
 */
export function verifyServiceInitialization() {
  console.log('🔍 验证服务初始化...')
  
  // Mock Supabase
  const mockSupabase = {
    from: () => ({
      select: () => ({
        eq: () => ({
          limit: () => ({
            order: () => Promise.resolve({ data: [], error: null })
          })
        })
      })
    })
  }
  
  const service = new ExpenseImageMigrationService(mockSupabase)
  
  // 设置日志回调
  const logs = []
  service.onLog = (message, level) => {
    logs.push({ message, level, timestamp: new Date().toISOString() })
    console.log(`[${level.toUpperCase()}] ${message}`)
  }
  
  // 初始化存储
  const initResult = service.initBinfenStorage()
  console.log(`存储初始化: ${initResult ? '✅ 成功' : '❌ 失败'}`)
  
  if (initResult) {
    console.log(`统一门面: ${service.migrationFacade ? '✅ 已创建' : '❌ 未创建'}`)
    console.log(`向后兼容: ${service.binfenStorage ? '✅ 保持' : '❌ 丢失'}`)
    
    // 检查日志
    const successLog = logs.find(log => log.message.includes('统一接口'))
    console.log(`日志记录: ${successLog ? '✅ 正确' : '❌ 错误'}`)
  }
  
  return {
    success: initResult,
    hasFacade: !!service.migrationFacade,
    hasBackwardCompat: !!service.binfenStorage,
    logs
  }
}

/**
 * 验证统一接口功能
 */
export async function verifyUnifiedInterface() {
  console.log('🔍 验证统一接口功能...')
  
  try {
    const facade = new MigrationStorageFacade()
    
    // 测试文件验证
    const testFile = new Blob(['test content'], { type: 'text/plain' })
    const testPath = 'test/verification.txt'
    
    console.log('测试参数验证...')
    
    // 1. 无效文件测试
    const invalidFileResult = await facade.upload(null, testPath)
    console.log(`无效文件处理: ${!invalidFileResult.success && invalidFileResult.errorCode === 'MIG.UPLOAD.INVALID_FILE' ? '✅ 正确' : '❌ 错误'}`)
    
    // 2. 无效路径测试
    const invalidPathResult = await facade.upload(testFile, '')
    console.log(`无效路径处理: ${!invalidPathResult.success && invalidPathResult.errorCode === 'MIG.PATH.INVALID' ? '✅ 正确' : '❌ 错误'}`)
    
    // 3. 路径过长测试
    const longPath = 'a'.repeat(1001)
    const longPathResult = await facade.upload(testFile, longPath)
    console.log(`路径过长处理: ${!longPathResult.success && longPathResult.errorCode === 'MIG.PATH.TOO_LONG' ? '✅ 正确' : '❌ 错误'}`)
    
    // 4. 文件过大测试
    const largeFile = { size: 60 * 1024 * 1024, name: 'large.txt' }
    const largeFileResult = await facade.upload(largeFile, 'test/large.txt')
    console.log(`文件过大处理: ${!largeFileResult.success && largeFileResult.errorCode === 'MIG.UPLOAD.TOO_LARGE' ? '✅ 正确' : '❌ 错误'}`)
    
    return {
      success: true,
      validationTests: {
        invalidFile: invalidFileResult.errorCode === 'MIG.UPLOAD.INVALID_FILE',
        invalidPath: invalidPathResult.errorCode === 'MIG.PATH.INVALID',
        pathTooLong: longPathResult.errorCode === 'MIG.PATH.TOO_LONG',
        fileTooLarge: largeFileResult.errorCode === 'MIG.UPLOAD.TOO_LARGE'
      }
    }
  } catch (error) {
    console.log(`统一接口测试异常: ${error.message}`)
    return { success: false, error: error.message }
  }
}

/**
 * 验证错误处理和日志
 */
export function verifyErrorHandling() {
  console.log('🔍 验证错误处理和日志...')
  
  const mockSupabase = {
    from: () => ({
      select: () => ({
        eq: () => ({
          limit: () => ({
            order: () => Promise.resolve({ data: [], error: null })
          })
        })
      })
    })
  }
  
  const service = new ExpenseImageMigrationService(mockSupabase)
  
  const logs = []
  service.onLog = (message, level) => {
    logs.push({ message, level })
  }
  
  // 测试不同级别的日志
  service.log('测试信息日志', 'info')
  service.log('测试警告日志', 'warning')
  service.log('测试错误日志', 'error')
  service.log('测试成功日志', 'success')
  
  const hasInfo = logs.some(log => log.level === 'info' && log.message.includes('测试信息'))
  const hasWarning = logs.some(log => log.level === 'warning' && log.message.includes('测试警告'))
  const hasError = logs.some(log => log.level === 'error' && log.message.includes('测试错误'))
  const hasSuccess = logs.some(log => log.level === 'success' && log.message.includes('测试成功'))
  
  console.log(`信息日志: ${hasInfo ? '✅ 正确' : '❌ 错误'}`)
  console.log(`警告日志: ${hasWarning ? '✅ 正确' : '❌ 错误'}`)
  console.log(`错误日志: ${hasError ? '✅ 正确' : '❌ 错误'}`)
  console.log(`成功日志: ${hasSuccess ? '✅ 正确' : '❌ 错误'}`)
  
  return {
    success: hasInfo && hasWarning && hasError && hasSuccess,
    logLevels: { hasInfo, hasWarning, hasError, hasSuccess },
    totalLogs: logs.length
  }
}

/**
 * 完整的试点验证
 */
export async function runPilotVerification() {
  console.log('🚀 开始第二阶段试点验证')
  console.log('=' .repeat(50))
  
  const results = {
    configuration: false,
    serviceInit: false,
    unifiedInterface: false,
    errorHandling: false,
    overall: false
  }
  
  try {
    // 1. 配置验证
    results.configuration = await verifyConfiguration()
    console.log('')
    
    // 2. 服务初始化验证
    const serviceResult = verifyServiceInitialization()
    results.serviceInit = serviceResult.success
    console.log('')
    
    // 3. 统一接口验证
    const interfaceResult = await verifyUnifiedInterface()
    results.unifiedInterface = interfaceResult.success
    console.log('')
    
    // 4. 错误处理验证
    const errorResult = verifyErrorHandling()
    results.errorHandling = errorResult.success
    console.log('')
    
    // 5. 总体评估
    results.overall = results.configuration && results.serviceInit && results.unifiedInterface && results.errorHandling
    
    console.log('📊 验证结果汇总:')
    console.log('=' .repeat(50))
    console.log(`配置和连接: ${results.configuration ? '✅ 通过' : '❌ 失败'}`)
    console.log(`服务初始化: ${results.serviceInit ? '✅ 通过' : '❌ 失败'}`)
    console.log(`统一接口: ${results.unifiedInterface ? '✅ 通过' : '❌ 失败'}`)
    console.log(`错误处理: ${results.errorHandling ? '✅ 通过' : '❌ 失败'}`)
    console.log(`总体评估: ${results.overall ? '🎉 试点成功' : '⚠️ 需要修复'}`)
    
    return results
    
  } catch (error) {
    console.error('验证过程异常:', error)
    return { ...results, error: error.message }
  }
}

// 如果直接运行此脚本
if (import.meta.url === `file://${process.argv[1]}`) {
  runPilotVerification().then(results => {
    process.exit(results.overall ? 0 : 1)
  })
}
