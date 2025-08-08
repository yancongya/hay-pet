/**
 * 安全凭证管理系统测试脚本
 * 用于验证凭证管理器的各项功能是否正常工作
 */

import credentialManager from '../src/utils/credentialManager.js'
import migrationHelper from '../src/utils/migrationHelper.js'

/**
 * 测试配置
 */
const TEST_CONFIG = {
  provider: 'test-provider',
  testCredentials: {
    apiKey: 'test-api-key-12345',
    secret: 'test-secret-67890',
    endpoint: 'https://api.example.com'
  }
}

/**
 * 测试结果收集器
 */
class TestRunner {
  constructor() {
    this.results = []
    this.passed = 0
    this.failed = 0
  }

  async test(name, testFn) {
    console.log(`🧪 运行测试: ${name}`)
    try {
      await testFn()
      this.results.push({ name, status: 'PASS', error: null })
      this.passed++
      console.log(`✅ ${name} - 通过`)
    } catch (error) {
      this.results.push({ name, status: 'FAIL', error: error.message })
      this.failed++
      console.error(`❌ ${name} - 失败:`, error.message)
    }
  }

  printSummary() {
    console.log('\n📊 测试结果汇总:')
    console.log(`总计: ${this.results.length} 个测试`)
    console.log(`通过: ${this.passed} 个`)
    console.log(`失败: ${this.failed} 个`)
    console.log(`成功率: ${((this.passed / this.results.length) * 100).toFixed(1)}%`)
    
    if (this.failed > 0) {
      console.log('\n❌ 失败的测试:')
      this.results
        .filter(r => r.status === 'FAIL')
        .forEach(r => console.log(`  - ${r.name}: ${r.error}`))
    }
  }
}

/**
 * 基础功能测试
 */
async function testBasicFunctionality(runner) {
  // 测试保存凭证
  await runner.test('保存凭证', async () => {
    const result = await credentialManager.saveCredentials(
      TEST_CONFIG.provider,
      TEST_CONFIG.testCredentials
    )
    if (!result.success) {
      throw new Error(`保存失败: ${result.error}`)
    }
  })

  // 测试获取凭证
  await runner.test('获取凭证', async () => {
    const credentials = await credentialManager.getCredentials(TEST_CONFIG.provider)
    if (!credentials) {
      throw new Error('未能获取到凭证')
    }
    if (credentials.apiKey !== TEST_CONFIG.testCredentials.apiKey) {
      throw new Error('获取的凭证与保存的不匹配')
    }
  })

  // 测试列出凭证
  await runner.test('列出凭证', async () => {
    const list = await credentialManager.listCredentials()
    if (!Array.isArray(list)) {
      throw new Error('返回的不是数组')
    }
    const found = list.find(item => item.provider === TEST_CONFIG.provider)
    if (!found) {
      throw new Error('在凭证列表中未找到测试凭证')
    }
  })

  // 测试更新凭证
  await runner.test('更新凭证', async () => {
    const updatedCredentials = {
      ...TEST_CONFIG.testCredentials,
      apiKey: 'updated-api-key-54321'
    }
    const result = await credentialManager.saveCredentials(
      TEST_CONFIG.provider,
      updatedCredentials
    )
    if (!result.success) {
      throw new Error(`更新失败: ${result.error}`)
    }
    
    const retrieved = await credentialManager.getCredentials(TEST_CONFIG.provider)
    if (retrieved.apiKey !== updatedCredentials.apiKey) {
      throw new Error('更新的凭证未正确保存')
    }
  })

  // 测试删除凭证
  await runner.test('删除凭证', async () => {
    const result = await credentialManager.deleteCredentials(TEST_CONFIG.provider)
    if (!result.success) {
      throw new Error(`删除失败: ${result.error}`)
    }
    
    const retrieved = await credentialManager.getCredentials(TEST_CONFIG.provider)
    if (retrieved !== null) {
      throw new Error('凭证删除后仍然存在')
    }
  })
}

/**
 * 错误处理测试
 */
async function testErrorHandling(runner) {
  // 测试获取不存在的凭证
  await runner.test('获取不存在的凭证', async () => {
    const credentials = await credentialManager.getCredentials('non-existent-provider')
    if (credentials !== null) {
      throw new Error('应该返回null但返回了数据')
    }
  })

  // 测试删除不存在的凭证
  await runner.test('删除不存在的凭证', async () => {
    const result = await credentialManager.deleteCredentials('non-existent-provider')
    // 删除不存在的凭证应该返回成功（幂等操作）
    if (!result.success) {
      throw new Error('删除不存在的凭证应该返回成功')
    }
  })

  // 测试无效数据
  await runner.test('保存无效数据', async () => {
    try {
      await credentialManager.saveCredentials('test-invalid', null)
      throw new Error('应该抛出错误但没有')
    } catch (error) {
      if (error.message === '应该抛出错误但没有') {
        throw error
      }
      // 预期的错误，测试通过
    }
  })
}

/**
 * 缓存功能测试
 */
async function testCaching(runner) {
  const testProvider = 'cache-test-provider'
  const testData = { key: 'cache-test-value' }

  await runner.test('缓存功能', async () => {
    // 保存数据
    await credentialManager.saveCredentials(testProvider, testData)
    
    // 第一次获取（从服务器）
    const start1 = Date.now()
    const data1 = await credentialManager.getCredentials(testProvider)
    const time1 = Date.now() - start1
    
    // 第二次获取（从缓存）
    const start2 = Date.now()
    const data2 = await credentialManager.getCredentials(testProvider)
    const time2 = Date.now() - start2
    
    // 验证数据一致性
    if (JSON.stringify(data1) !== JSON.stringify(data2)) {
      throw new Error('缓存数据与原始数据不一致')
    }
    
    // 验证缓存性能提升（缓存应该更快）
    if (time2 >= time1) {
      console.warn('⚠️ 缓存性能提升不明显，可能需要检查缓存实现')
    }
    
    // 清理测试数据
    await credentialManager.deleteCredentials(testProvider)
  })
}

/**
 * 迁移功能测试
 */
async function testMigration(runner) {
  await runner.test('迁移检查功能', async () => {
    // 模拟旧数据
    const oldData = {
      '123pan_clientId': 'old-client-id',
      '123pan_clientSecret': 'old-client-secret'
    }
    
    // 保存到localStorage
    Object.entries(oldData).forEach(([key, value]) => {
      localStorage.setItem(key, value)
    })
    
    // 检查是否需要迁移
    const needsMigration = migrationHelper.needsMigration()
    if (!needsMigration) {
      throw new Error('应该检测到需要迁移但没有')
    }
    
    // 清理测试数据
    Object.keys(oldData).forEach(key => {
      localStorage.removeItem(key)
    })
  })
}

/**
 * 性能测试
 */
async function testPerformance(runner) {
  await runner.test('批量操作性能', async () => {
    const batchSize = 10
    const testProviders = Array.from({ length: batchSize }, (_, i) => `perf-test-${i}`)
    const testData = { key: 'performance-test-value' }
    
    // 批量保存
    const saveStart = Date.now()
    const savePromises = testProviders.map(provider => 
      credentialManager.saveCredentials(provider, testData)
    )
    await Promise.all(savePromises)
    const saveTime = Date.now() - saveStart
    
    // 批量获取
    const getStart = Date.now()
    const getPromises = testProviders.map(provider => 
      credentialManager.getCredentials(provider)
    )
    const results = await Promise.all(getPromises)
    const getTime = Date.now() - getStart
    
    // 验证结果
    if (results.length !== batchSize) {
      throw new Error(`期望获取${batchSize}个结果，实际获取${results.length}个`)
    }
    
    // 批量删除
    const deletePromises = testProviders.map(provider => 
      credentialManager.deleteCredentials(provider)
    )
    await Promise.all(deletePromises)
    
    console.log(`📈 性能指标: 保存${batchSize}个凭证用时${saveTime}ms，获取用时${getTime}ms`)
    
    // 性能阈值检查（可根据实际情况调整）
    if (saveTime > 5000 || getTime > 3000) {
      console.warn('⚠️ 性能可能需要优化')
    }
  })
}

/**
 * 主测试函数
 */
export async function runAllTests() {
  console.log('🚀 开始运行安全凭证管理系统测试')
  console.log('=' .repeat(50))
  
  const runner = new TestRunner()
  
  try {
    // 检查用户认证状态
    console.log('🔐 检查用户认证状态...')
    const authCheck = await credentialManager.getCredentials('auth-check')
    console.log('✅ 用户认证正常')
    
    // 运行各项测试
    console.log('\n📋 基础功能测试')
    await testBasicFunctionality(runner)
    
    console.log('\n🚨 错误处理测试')
    await testErrorHandling(runner)
    
    console.log('\n💾 缓存功能测试')
    await testCaching(runner)
    
    console.log('\n🔄 迁移功能测试')
    await testMigration(runner)
    
    console.log('\n⚡ 性能测试')
    await testPerformance(runner)
    
  } catch (error) {
    console.error('❌ 测试运行失败:', error.message)
    if (error.message.includes('认证') || error.message.includes('登录')) {
      console.log('💡 提示: 请确保用户已登录并具有有效的认证令牌')
    }
  }
  
  console.log('\n' + '=' .repeat(50))
  runner.printSummary()
  
  return {
    total: runner.results.length,
    passed: runner.passed,
    failed: runner.failed,
    results: runner.results
  }
}

/**
 * 快速测试函数（仅测试基础功能）
 */
export async function runQuickTest() {
  console.log('⚡ 运行快速测试...')
  
  const runner = new TestRunner()
  await testBasicFunctionality(runner)
  runner.printSummary()
  
  return runner.passed === runner.results.length
}

// 如果直接运行此脚本
if (typeof window !== 'undefined' && window.location) {
  // 浏览器环境
  window.credentialManagerTest = {
    runAllTests,
    runQuickTest
  }
  
  console.log('🧪 凭证管理器测试工具已加载')
  console.log('使用 credentialManagerTest.runAllTests() 运行完整测试')
  console.log('使用 credentialManagerTest.runQuickTest() 运行快速测试')
}

export default {
  runAllTests,
  runQuickTest
}