/**
 * 性能对比测试
 * 对比新旧实现的性能差异
 */

import { ExpenseImageMigrationService } from './ExpenseImageMigrationService.js'
import { MigrationStorageFacade } from './MigrationStorageFacade.js'
import { BinfenCloudS3Storage } from '@/services/storage/BinfenCloudS3Storage.js'
import { globalSettings } from '@/utils/settings.js'

/**
 * 创建测试数据
 */
function createTestData(count = 5) {
  const testFiles = []
  for (let i = 0; i < count; i++) {
    testFiles.push({
      name: `test-image-${i}.jpg`,
      data: new Blob([`test image data ${i}`.repeat(100)], { type: 'image/jpeg' }),
      path: `test/performance/image-${i}.jpg`
    })
  }
  return testFiles
}

/**
 * 测试原有实现性能
 */
async function testOriginalImplementation(testFiles) {
  console.log('📊 测试原有实现性能...')
  
  const config = globalSettings.storage?.binfenS3
  if (!config) {
    console.log('❌ 缤纷云S3配置不完整，跳过原有实现测试')
    return null
  }
  
  const storage = new BinfenCloudS3Storage(config)
  const results = {
    totalTime: 0,
    successCount: 0,
    failCount: 0,
    errors: []
  }
  
  const startTime = Date.now()
  
  for (const file of testFiles) {
    try {
      const fileStartTime = Date.now()
      const result = await storage.uploadFile(file.path, file.data)
      const fileEndTime = Date.now()
      
      if (result.success) {
        results.successCount++
        console.log(`✅ 原有实现上传成功: ${file.name} (${fileEndTime - fileStartTime}ms)`)
      } else {
        results.failCount++
        results.errors.push(`${file.name}: ${result.message}`)
        console.log(`❌ 原有实现上传失败: ${file.name} - ${result.message}`)
      }
    } catch (error) {
      results.failCount++
      results.errors.push(`${file.name}: ${error.message}`)
      console.log(`❌ 原有实现上传异常: ${file.name} - ${error.message}`)
    }
  }
  
  results.totalTime = Date.now() - startTime
  results.avgTime = results.totalTime / testFiles.length
  results.successRate = (results.successCount / testFiles.length) * 100
  
  return results
}

/**
 * 测试新统一接口性能
 */
async function testUnifiedImplementation(testFiles) {
  console.log('📊 测试统一接口性能...')
  
  const facade = new MigrationStorageFacade()
  const results = {
    totalTime: 0,
    successCount: 0,
    failCount: 0,
    errors: [],
    strategies: {}
  }
  
  const startTime = Date.now()
  
  for (const file of testFiles) {
    try {
      const fileStartTime = Date.now()
      const result = await facade.upload(file.data, file.path)
      const fileEndTime = Date.now()
      
      if (result.success) {
        results.successCount++
        const strategy = result.meta?.strategy || 'unknown'
        results.strategies[strategy] = (results.strategies[strategy] || 0) + 1
        console.log(`✅ 统一接口上传成功: ${file.name} (${fileEndTime - fileStartTime}ms, 策略: ${strategy})`)
      } else {
        results.failCount++
        results.errors.push(`${file.name}: [${result.errorCode}] ${result.message}`)
        console.log(`❌ 统一接口上传失败: ${file.name} - [${result.errorCode}] ${result.message}`)
      }
    } catch (error) {
      results.failCount++
      results.errors.push(`${file.name}: ${error.message}`)
      console.log(`❌ 统一接口上传异常: ${file.name} - ${error.message}`)
    }
  }
  
  results.totalTime = Date.now() - startTime
  results.avgTime = results.totalTime / testFiles.length
  results.successRate = (results.successCount / testFiles.length) * 100
  
  return results
}

/**
 * 测试错误处理性能
 */
async function testErrorHandlingPerformance() {
  console.log('📊 测试错误处理性能...')
  
  const facade = new MigrationStorageFacade()
  const errorTests = [
    { name: '无效文件', test: () => facade.upload(null, 'test.jpg') },
    { name: '无效路径', test: () => facade.upload(new Blob(['test']), '') },
    { name: '路径过长', test: () => facade.upload(new Blob(['test']), 'a'.repeat(1001)) },
    { name: '文件过大', test: () => facade.upload({ size: 60 * 1024 * 1024 }, 'large.jpg') }
  ]
  
  const results = {
    totalTime: 0,
    tests: []
  }
  
  const startTime = Date.now()
  
  for (const errorTest of errorTests) {
    const testStartTime = Date.now()
    try {
      const result = await errorTest.test()
      const testEndTime = Date.now()
      const testTime = testEndTime - testStartTime
      
      results.tests.push({
        name: errorTest.name,
        time: testTime,
        handled: !result.success,
        errorCode: result.errorCode
      })
      
      console.log(`${result.success ? '❌' : '✅'} ${errorTest.name}: ${testTime}ms (${result.errorCode || 'no error code'})`)
    } catch (error) {
      const testEndTime = Date.now()
      const testTime = testEndTime - testStartTime
      
      results.tests.push({
        name: errorTest.name,
        time: testTime,
        handled: false,
        error: error.message
      })
      
      console.log(`❌ ${errorTest.name}: ${testTime}ms (异常: ${error.message})`)
    }
  }
  
  results.totalTime = Date.now() - startTime
  results.avgTime = results.totalTime / errorTests.length
  results.allHandled = results.tests.every(test => test.handled)
  
  return results
}

/**
 * 运行完整的性能对比测试
 */
export async function runPerformanceComparison(fileCount = 5) {
  console.log('🚀 开始性能对比测试')
  console.log('=' .repeat(60))
  console.log(`测试文件数量: ${fileCount}`)
  console.log('')
  
  const testFiles = createTestData(fileCount)
  
  try {
    // 1. 测试原有实现
    const originalResults = await testOriginalImplementation(testFiles)
    console.log('')
    
    // 2. 测试统一接口
    const unifiedResults = await testUnifiedImplementation(testFiles)
    console.log('')
    
    // 3. 测试错误处理
    const errorResults = await testErrorHandlingPerformance()
    console.log('')
    
    // 4. 生成对比报告
    console.log('📈 性能对比报告')
    console.log('=' .repeat(60))
    
    if (originalResults && unifiedResults) {
      console.log('上传性能对比:')
      console.log(`原有实现 - 总时间: ${originalResults.totalTime}ms, 平均: ${originalResults.avgTime.toFixed(2)}ms, 成功率: ${originalResults.successRate.toFixed(1)}%`)
      console.log(`统一接口 - 总时间: ${unifiedResults.totalTime}ms, 平均: ${unifiedResults.avgTime.toFixed(2)}ms, 成功率: ${unifiedResults.successRate.toFixed(1)}%`)
      
      const timeDiff = unifiedResults.totalTime - originalResults.totalTime
      const timeDiffPercent = ((timeDiff / originalResults.totalTime) * 100).toFixed(1)
      console.log(`时间差异: ${timeDiff > 0 ? '+' : ''}${timeDiff}ms (${timeDiff > 0 ? '+' : ''}${timeDiffPercent}%)`)
      
      const successDiff = unifiedResults.successRate - originalResults.successRate
      console.log(`成功率差异: ${successDiff > 0 ? '+' : ''}${successDiff.toFixed(1)}%`)
      
      if (unifiedResults.strategies) {
        console.log('策略使用分布:', unifiedResults.strategies)
      }
    } else if (unifiedResults) {
      console.log('统一接口性能:')
      console.log(`总时间: ${unifiedResults.totalTime}ms, 平均: ${unifiedResults.avgTime.toFixed(2)}ms, 成功率: ${unifiedResults.successRate.toFixed(1)}%`)
      if (unifiedResults.strategies) {
        console.log('策略使用分布:', unifiedResults.strategies)
      }
    }
    
    console.log('')
    console.log('错误处理性能:')
    console.log(`总时间: ${errorResults.totalTime}ms, 平均: ${errorResults.avgTime.toFixed(2)}ms`)
    console.log(`错误处理完整性: ${errorResults.allHandled ? '✅ 完整' : '❌ 不完整'}`)
    
    errorResults.tests.forEach(test => {
      console.log(`  ${test.name}: ${test.time}ms ${test.handled ? '✅' : '❌'}`)
    })
    
    // 5. 总体评估
    console.log('')
    console.log('📊 总体评估:')
    console.log('=' .repeat(60))
    
    const assessment = {
      functionalityOk: unifiedResults && unifiedResults.successRate > 0,
      errorHandlingOk: errorResults.allHandled,
      performanceOk: !originalResults || (unifiedResults.totalTime <= originalResults.totalTime * 1.2), // 允许20%的性能损失
      overall: false
    }
    
    assessment.overall = assessment.functionalityOk && assessment.errorHandlingOk && assessment.performanceOk
    
    console.log(`功能正确性: ${assessment.functionalityOk ? '✅ 通过' : '❌ 失败'}`)
    console.log(`错误处理: ${assessment.errorHandlingOk ? '✅ 通过' : '❌ 失败'}`)
    console.log(`性能表现: ${assessment.performanceOk ? '✅ 通过' : '❌ 失败'}`)
    console.log(`总体评估: ${assessment.overall ? '🎉 性能测试通过' : '⚠️ 需要优化'}`)
    
    return {
      original: originalResults,
      unified: unifiedResults,
      errorHandling: errorResults,
      assessment
    }
    
  } catch (error) {
    console.error('性能测试异常:', error)
    return { error: error.message }
  }
}

// 如果直接运行此脚本
if (import.meta.url === `file://${process.argv[1]}`) {
  runPerformanceComparison(3).then(results => {
    process.exit(results.assessment?.overall ? 0 : 1)
  })
}
