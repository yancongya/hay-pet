/**
 * 图床功能测试工具
 * 用于验证图床功能是否正常工作
 */

import { CloudPan123ImageBed } from '@/services/storage/CloudPan123ImageBed.js'
import { CloudPan123Storage } from '@/services/storage/CloudPan123Storage.js'

/**
 * 测试图床功能
 * @param {Object} config 123云盘配置
 * @returns {Promise<Object>} 测试结果
 */
export async function testImageBedFunction(config) {
  const testResults = {
    success: false,
    tests: [],
    errors: []
  }

  try {
    console.log('开始图床功能测试...')
    
    // 1. 测试CloudPan123ImageBed类初始化
    testResults.tests.push({
      name: '图床类初始化',
      status: 'running'
    })
    
    const imageBed = new CloudPan123ImageBed(config)
    
    testResults.tests[0].status = 'success'
    testResults.tests[0].message = '图床类初始化成功'
    
    // 2. 测试图片文件类型检查
    testResults.tests.push({
      name: '图片文件类型检查',
      status: 'running'
    })
    
    // 创建模拟图片文件
    const mockImageFile = new File([''], 'test.jpg', { type: 'image/jpeg' })
    const mockNonImageFile = new File([''], 'test.txt', { type: 'text/plain' })
    
    const isImageResult = imageBed.isImageFile(mockImageFile)
    const isNotImageResult = !imageBed.isImageFile(mockNonImageFile)
    
    if (isImageResult && isNotImageResult) {
      testResults.tests[1].status = 'success'
      testResults.tests[1].message = '图片文件类型检查正常'
    } else {
      testResults.tests[1].status = 'failed'
      testResults.tests[1].message = '图片文件类型检查失败'
    }
    
    // 3. 测试CloudPan123Storage集成
    testResults.tests.push({
      name: '存储策略集成',
      status: 'running'
    })
    
    const storage = new CloudPan123Storage({
      ...config,
      useImageBed: true
    })
    
    if (storage.imageBed && typeof storage.setImageBedEnabled === 'function') {
      testResults.tests[2].status = 'success'
      testResults.tests[2].message = '存储策略集成成功'
    } else {
      testResults.tests[2].status = 'failed'
      testResults.tests[2].message = '存储策略集成失败'
    }
    
    // 4. 测试图床功能开关
    testResults.tests.push({
      name: '图床功能开关',
      status: 'running'
    })
    
    storage.setImageBedEnabled(true)
    const isEnabled = storage.isImageBedEnabled()
    
    storage.setImageBedEnabled(false)
    const isDisabled = !storage.isImageBedEnabled()
    
    if (isEnabled && isDisabled) {
      testResults.tests[3].status = 'success'
      testResults.tests[3].message = '图床功能开关正常'
    } else {
      testResults.tests[3].status = 'failed'
      testResults.tests[3].message = '图床功能开关异常'
    }
    
    // 5. 测试缓存功能
    testResults.tests.push({
      name: '缓存功能',
      status: 'running'
    })
    
    const cacheStats = imageBed.getCacheStats()
    if (cacheStats && typeof cacheStats.directLinkCacheSize === 'number') {
      testResults.tests[4].status = 'success'
      testResults.tests[4].message = '缓存功能正常'
    } else {
      testResults.tests[4].status = 'failed'
      testResults.tests[4].message = '缓存功能异常'
    }
    
    // 检查所有测试是否通过
    const allTestsPassed = testResults.tests.every(test => test.status === 'success')
    
    if (allTestsPassed) {
      testResults.success = true
      testResults.message = '所有图床功能测试通过'
    } else {
      testResults.success = false
      testResults.message = '部分图床功能测试失败'
    }
    
  } catch (error) {
    console.error('图床功能测试失败:', error)
    testResults.success = false
    testResults.message = `测试失败: ${error.message}`
    testResults.errors.push(error.message)
  }
  
  return testResults
}

/**
 * 测试图床API连接
 * @param {Object} config 123云盘配置
 * @returns {Promise<Object>} 连接测试结果
 */
export async function testImageBedConnection(config) {
  const testResults = {
    success: false,
    message: '',
    details: []
  }
  
  try {
    console.log('开始图床API连接测试...')
    
    const imageBed = new CloudPan123ImageBed(config)
    const folderId = config.basePath || 0
    
    // 测试直链空间状态检查
    testResults.details.push({
      test: '检查直链空间状态',
      status: 'running'
    })
    
    try {
      const isEnabled = await imageBed.isDirectLinkEnabled(folderId)
      testResults.details[0].status = 'success'
      testResults.details[0].result = `直链空间状态: ${isEnabled ? '已启用' : '未启用'}`
    } catch (error) {
      testResults.details[0].status = 'failed'
      testResults.details[0].error = error.message
    }
    
    testResults.success = testResults.details.every(detail => detail.status === 'success')
    testResults.message = testResults.success ? '图床API连接测试通过' : '图床API连接测试失败'
    
  } catch (error) {
    console.error('图床API连接测试失败:', error)
    testResults.success = false
    testResults.message = `连接测试失败: ${error.message}`
  }
  
  return testResults
}

/**
 * 生成图床功能测试报告
 * @param {Object} testResults 测试结果
 * @returns {string} 测试报告
 */
export function generateImageBedTestReport(testResults) {
  let report = '# 图床功能测试报告\n\n'
  
  report += `## 总体结果: ${testResults.success ? '✅ 通过' : '❌ 失败'}\n\n`
  report += `消息: ${testResults.message}\n\n`
  
  if (testResults.tests && testResults.tests.length > 0) {
    report += '## 详细测试结果\n\n'
    
    testResults.tests.forEach((test, index) => {
      const statusIcon = test.status === 'success' ? '✅' : 
                        test.status === 'failed' ? '❌' : '⏳'
      report += `${index + 1}. ${test.name}: ${statusIcon} ${test.status}\n`
      if (test.message) {
        report += `   - ${test.message}\n`
      }
      report += '\n'
    })
  }
  
  if (testResults.errors && testResults.errors.length > 0) {
    report += '## 错误信息\n\n'
    testResults.errors.forEach((error, index) => {
      report += `${index + 1}. ${error}\n`
    })
    report += '\n'
  }
  
  report += '## 建议\n\n'
  if (testResults.success) {
    report += '- 图床功能已准备就绪，可以开始使用\n'
    report += '- 建议在实际使用前进行小规模测试\n'
  } else {
    report += '- 请检查123云盘API配置是否正确\n'
    report += '- 确认文件夹ID是否有效\n'
    report += '- 检查网络连接是否正常\n'
  }
  
  return report
}

export default {
  testImageBedFunction,
  testImageBedConnection,
  generateImageBedTestReport
}
