/**
 * 数据迁移统一接口使用示例
 * 展示如何使用 ConfigReader 和 MigrationStorageFacade
 */

import { 
  getBinfenS3Config, 
  isBinfenConfigured, 
  testBinfenConnection,
  getStrategyInfo,
  createBinfenStorage
} from './ConfigReader.js'

import { 
  MigrationStorageFacade, 
  Result, 
  tryWithRetry, 
  shouldRetryError 
} from './MigrationStorageFacade.js'

/**
 * 示例：检查配置和连接
 */
export async function checkConfiguration() {
  console.log('=== 配置检查示例 ===')
  
  // 1. 检查配置完整性
  const isConfigured = isBinfenConfigured()
  console.log('配置完整性:', isConfigured)
  
  if (!isConfigured) {
    console.log('配置不完整，请检查设置')
    return false
  }
  
  // 2. 获取配置详情
  const config = getBinfenS3Config()
  console.log('配置详情:', {
    endpoint: config.endpoint,
    bucket: config.bucket,
    region: config.region,
    hasAccessKey: !!config.accessKeyId,
    hasSecretKey: !!config.secretAccessKey
  })
  
  // 3. 测试连接
  const connectionResult = await testBinfenConnection()
  console.log('连接测试:', connectionResult)
  
  return connectionResult.success
}

/**
 * 示例：文件上传
 */
export async function uploadFileExample(file, fileName, storageManager = null) {
  console.log('=== 文件上传示例 ===')
  
  try {
    // 1. 创建存储门面
    const facade = new MigrationStorageFacade({ storageManager })
    
    // 2. 生成文件路径（这里使用简单示例）
    const filePath = `examples/${Date.now()}_${fileName}`
    
    // 3. 上传文件（带重试）
    const uploadResult = await tryWithRetry(
      () => facade.upload(file, filePath),
      {
        retries: 2,
        baseDelay: 1000,
        retryOn: shouldRetryError
      }
    )
    
    if (!uploadResult.success) {
      console.error('上传失败:', uploadResult.errorCode, uploadResult.message)
      return null
    }
    
    console.log('上传成功:', {
      key: uploadResult.data.key,
      strategy: uploadResult.meta?.strategy
    })
    
    // 4. 获取访问URL
    const urlResult = await facade.getUrl(uploadResult.data.key)
    if (urlResult.success) {
      console.log('文件URL:', urlResult.data.url)
      return {
        key: uploadResult.data.key,
        url: urlResult.data.url
      }
    } else {
      console.warn('获取URL失败:', urlResult.message)
      return { key: uploadResult.data.key }
    }
    
  } catch (error) {
    console.error('上传过程异常:', error.message)
    return null
  }
}

/**
 * 示例：批量文件处理
 */
export async function batchProcessFiles(files, storageManager = null) {
  console.log('=== 批量文件处理示例 ===')
  
  const facade = new MigrationStorageFacade({ storageManager })
  const results = []
  
  for (let i = 0; i < files.length; i++) {
    const file = files[i]
    console.log(`处理文件 ${i + 1}/${files.length}: ${file.name}`)
    
    try {
      const filePath = `batch/${Date.now()}_${i}_${file.name}`
      
      // 上传文件
      const uploadResult = await facade.upload(file, filePath)
      
      if (uploadResult.success) {
        // 获取URL
        const urlResult = await facade.getUrl(uploadResult.data.key)
        
        results.push({
          fileName: file.name,
          success: true,
          key: uploadResult.data.key,
          url: urlResult.success ? urlResult.data.url : null,
          strategy: uploadResult.meta?.strategy
        })
        
        console.log(`✓ ${file.name} 处理成功`)
      } else {
        results.push({
          fileName: file.name,
          success: false,
          error: uploadResult.errorCode,
          message: uploadResult.message
        })
        
        console.log(`✗ ${file.name} 处理失败: [${uploadResult.errorCode}] ${uploadResult.message}`)
      }
      
    } catch (error) {
      results.push({
        fileName: file.name,
        success: false,
        error: 'EXCEPTION',
        message: error.message
      })
      
      console.log(`✗ ${file.name} 处理异常: ${error.message}`)
    }
    
    // 简单的延迟，避免请求过于频繁
    if (i < files.length - 1) {
      await new Promise(resolve => setTimeout(resolve, 100))
    }
  }
  
  // 统计结果
  const successful = results.filter(r => r.success).length
  const failed = results.length - successful
  
  console.log(`批量处理完成: 成功 ${successful}, 失败 ${failed}`)
  
  return results
}

/**
 * 示例：存储策略信息
 */
export function getStorageInfo(storageManager = null) {
  console.log('=== 存储策略信息示例 ===')
  
  const strategyInfo = getStrategyInfo(storageManager)
  console.log('可用策略:', strategyInfo.available)
  console.log('默认策略:', strategyInfo.default)
  
  const configInfo = {
    configured: isBinfenConfigured(),
    config: getBinfenS3Config()
  }
  
  console.log('缤纷云配置:', configInfo.configured ? '已配置' : '未配置')
  
  return {
    strategies: strategyInfo,
    binfenConfig: configInfo
  }
}

/**
 * 示例：错误处理演示
 */
export async function errorHandlingExample() {
  console.log('=== 错误处理示例 ===')
  
  const facade = new MigrationStorageFacade()
  
  // 1. 无效文件测试
  const invalidFileResult = await facade.upload(null, 'test.jpg')
  console.log('无效文件测试:', invalidFileResult.errorCode, invalidFileResult.message)
  
  // 2. 无效路径测试
  const invalidPathResult = await facade.upload(new Blob(['test']), '')
  console.log('无效路径测试:', invalidPathResult.errorCode, invalidPathResult.message)
  
  // 3. 路径过长测试
  const longPath = 'a'.repeat(1001)
  const longPathResult = await facade.upload(new Blob(['test']), longPath)
  console.log('路径过长测试:', longPathResult.errorCode, longPathResult.message)
  
  // 4. 文件过大测试
  const largeFile = { size: 60 * 1024 * 1024, name: 'large.jpg' } // 60MB
  const largeFileResult = await facade.upload(largeFile, 'large.jpg')
  console.log('文件过大测试:', largeFileResult.errorCode, largeFileResult.message)
}

/**
 * 完整的使用示例
 */
export async function fullExample(storageManager = null) {
  console.log('=== 完整使用示例 ===')
  
  // 1. 检查配置
  const configOk = await checkConfiguration()
  if (!configOk) {
    console.log('配置检查失败，停止示例')
    return
  }
  
  // 2. 获取存储信息
  getStorageInfo(storageManager)
  
  // 3. 创建测试文件
  const testFile = new File(['Hello, Migration!'], 'test.txt', { type: 'text/plain' })
  
  // 4. 上传文件
  const uploadResult = await uploadFileExample(testFile, 'test.txt', storageManager)
  if (uploadResult) {
    console.log('文件上传成功:', uploadResult)
  }
  
  // 5. 错误处理演示
  await errorHandlingExample()
  
  console.log('=== 示例完成 ===')
}
