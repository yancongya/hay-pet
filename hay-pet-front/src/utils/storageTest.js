/**
 * 存储功能测试工具
 * 用于测试存储管理器和各种存储策略
 */

import { storageManager, getCurrentStorageInfo, testAllStorageConnections } from '@/services/storage'
import { ElMessage } from 'element-plus'

/**
 * 测试存储管理器基本功能
 */
export const testStorageManager = async () => {
  console.log('=== 存储管理器测试开始 ===')
  
  try {
    // 1. 测试获取存储信息
    const storageInfo = getCurrentStorageInfo()
    console.log('存储信息:', storageInfo)
    
    // 2. 测试获取可用策略
    const availableStrategies = storageManager.getAvailableStrategies()
    console.log('可用存储策略:', availableStrategies)
    
    // 3. 测试获取默认策略
    const defaultStrategy = storageManager.getDefaultStrategy()
    console.log('默认存储策略:', defaultStrategy)
    
    // 4. 测试策略统计
    const stats = storageManager.getStrategyStats()
    console.log('策略统计:', stats)
    
    ElMessage.success('存储管理器基本功能测试通过')
    return true
  } catch (error) {
    console.error('存储管理器测试失败:', error)
    ElMessage.error(`存储管理器测试失败: ${error.message}`)
    return false
  }
}

/**
 * 测试所有存储策略连接
 */
export const testStorageConnections = async () => {
  console.log('=== 存储连接测试开始 ===')
  
  try {
    const results = await testAllStorageConnections()
    console.log('连接测试结果:', results)
    
    let successCount = 0
    let totalCount = 0
    
    for (const [strategy, result] of Object.entries(results)) {
      totalCount++
      if (result.success) {
        successCount++
        console.log(`✅ ${strategy}: ${result.message}`)
      } else {
        console.log(`❌ ${strategy}: ${result.message}`)
      }
    }
    
    const message = `连接测试完成: ${successCount}/${totalCount} 个策略连接成功`
    console.log(message)
    
    if (successCount > 0) {
      ElMessage.success(message)
    } else {
      ElMessage.warning('所有存储策略连接失败，请检查配置')
    }
    
    return results
  } catch (error) {
    console.error('连接测试失败:', error)
    ElMessage.error(`连接测试失败: ${error.message}`)
    return {}
  }
}

/**
 * 测试文件上传功能（使用模拟文件）
 */
export const testFileUpload = async () => {
  console.log('=== 文件上传测试开始 ===')
  
  try {
    // 创建一个模拟的小文件用于测试
    const testContent = 'This is a test file for storage testing'
    const testFile = new File([testContent], 'test.txt', { type: 'text/plain' })
    
    console.log('创建测试文件:', {
      name: testFile.name,
      size: testFile.size,
      type: testFile.type
    })
    
    // 注意：这里只是测试上传逻辑，不会真正上传文件
    // 因为我们没有真实的123云盘配置
    console.log('模拟上传测试文件...')
    
    // 测试路径生成
    const strategy = storageManager.getStrategy()
    const testPath = strategy.generatePath(testFile, { petId: 'test-pet-id' })
    console.log('生成的文件路径:', testPath)
    
    // 测试文件验证
    const isValidType = strategy.validateFileType(testFile, ['text/plain'])
    const isValidSize = strategy.validateFileSize(testFile, 1024 * 1024) // 1MB
    
    console.log('文件验证结果:', {
      validType: isValidType,
      validSize: isValidSize
    })
    
    ElMessage.success('文件上传逻辑测试通过')
    return true
  } catch (error) {
    console.error('文件上传测试失败:', error)
    ElMessage.error(`文件上传测试失败: ${error.message}`)
    return false
  }
}

/**
 * 测试存储策略切换
 */
export const testStorageSwitch = async () => {
  console.log('=== 存储策略切换测试开始 ===')
  
  try {
    const availableStrategies = storageManager.getAvailableStrategies()
    console.log('可用策略:', availableStrategies)
    
    if (availableStrategies.length < 2) {
      console.log('只有一个存储策略，跳过切换测试')
      ElMessage.info('只有一个存储策略，跳过切换测试')
      return true
    }
    
    const originalStrategy = storageManager.getDefaultStrategy()
    console.log('原始默认策略:', originalStrategy)
    
    // 切换到另一个策略
    const targetStrategy = availableStrategies.find(s => s !== originalStrategy)
    if (targetStrategy) {
      storageManager.setDefaultStrategy(targetStrategy)
      const newDefault = storageManager.getDefaultStrategy()
      console.log('切换后的默认策略:', newDefault)
      
      // 切换回原始策略
      storageManager.setDefaultStrategy(originalStrategy)
      const restoredDefault = storageManager.getDefaultStrategy()
      console.log('恢复后的默认策略:', restoredDefault)
      
      if (restoredDefault === originalStrategy) {
        ElMessage.success('存储策略切换测试通过')
        return true
      } else {
        throw new Error('策略切换后未能正确恢复')
      }
    }
    
    return true
  } catch (error) {
    console.error('存储策略切换测试失败:', error)
    ElMessage.error(`存储策略切换测试失败: ${error.message}`)
    return false
  }
}

/**
 * 运行完整的存储测试套件
 */
export const runFullStorageTest = async () => {
  console.log('🚀 开始运行完整的存储测试套件')
  
  const results = {
    managerTest: false,
    connectionTest: false,
    uploadTest: false,
    switchTest: false
  }
  
  try {
    // 1. 测试存储管理器
    results.managerTest = await testStorageManager()
    
    // 2. 测试连接
    results.connectionTest = await testStorageConnections()
    
    // 3. 测试上传逻辑
    results.uploadTest = await testFileUpload()
    
    // 4. 测试策略切换
    results.switchTest = await testStorageSwitch()
    
    // 统计结果
    const passedTests = Object.values(results).filter(Boolean).length
    const totalTests = Object.keys(results).length
    
    console.log('=== 测试结果汇总 ===')
    console.log(`通过测试: ${passedTests}/${totalTests}`)
    console.log('详细结果:', results)
    
    if (passedTests === totalTests) {
      ElMessage.success(`🎉 所有测试通过! (${passedTests}/${totalTests})`)
    } else {
      ElMessage.warning(`⚠️ 部分测试失败: ${passedTests}/${totalTests}`)
    }
    
    return results
  } catch (error) {
    console.error('测试套件执行失败:', error)
    ElMessage.error(`测试套件执行失败: ${error.message}`)
    return results
  }
}

/**
 * 在浏览器控制台中暴露测试函数
 */
export const exposeTestFunctions = () => {
  if (typeof window !== 'undefined') {
    window.storageTest = {
      testManager: testStorageManager,
      testConnections: testStorageConnections,
      testUpload: testFileUpload,
      testSwitch: testStorageSwitch,
      runFull: runFullStorageTest
    }
    
    console.log('存储测试函数已暴露到 window.storageTest')
    console.log('可用方法:')
    console.log('- window.storageTest.testManager() - 测试存储管理器')
    console.log('- window.storageTest.testConnections() - 测试连接')
    console.log('- window.storageTest.testUpload() - 测试上传逻辑')
    console.log('- window.storageTest.testSwitch() - 测试策略切换')
    console.log('- window.storageTest.runFull() - 运行完整测试')
  }
}

export default {
  testStorageManager,
  testStorageConnections,
  testFileUpload,
  testStorageSwitch,
  runFullStorageTest,
  exposeTestFunctions
}
