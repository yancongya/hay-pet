/**
 * 123云盘API测试辅助工具
 * 用于快速验证API修复效果
 */

import { CloudPan123Client } from '@/services/storage/CloudPan123Client.js'
import { globalSettings } from '@/utils/settings.js'

/**
 * 快速API连通性测试
 */
export async function quickApiTest() {
  console.log('🔧 开始123云盘API连通性测试...')
  
  const config = globalSettings.storage?.cloudPan123
  if (!config?.clientId || !config?.clientSecret) {
    throw new Error('请先配置123云盘API凭证')
  }

  const client = new CloudPan123Client(config)
  const results = []

  try {
    // 测试1: 获取访问令牌
    console.log('📝 测试1: 获取访问令牌...')
    const startTime1 = Date.now()
    const tokenResult = await client.getAccessToken()
    const duration1 = Date.now() - startTime1
    
    if (tokenResult.success) {
      results.push({
        test: '获取访问令牌',
        status: '✅ 成功',
        duration: `${duration1}ms`,
        details: `令牌有效期至: ${tokenResult.expiredAt.toLocaleString()}`
      })
      console.log(`✅ 访问令牌获取成功 (${duration1}ms)`)
    } else {
      throw new Error('获取访问令牌失败')
    }

    // 测试2: 获取文件列表
    console.log('📁 测试2: 获取文件列表...')
    const startTime2 = Date.now()
    const listResult = await client.listFiles('/', {
      parentFileID: config.basePath || 0,
      limit: 5
    })
    const duration2 = Date.now() - startTime2
    
    if (listResult.success) {
      const fileCount = listResult.data?.fileList?.length || 0
      const totalCount = listResult.data?.total || 0
      
      results.push({
        test: '获取文件列表',
        status: '✅ 成功',
        duration: `${duration2}ms`,
        details: `当前页 ${fileCount} 个文件，总计 ${totalCount} 个文件`
      })
      console.log(`✅ 文件列表获取成功 (${duration2}ms)`)
    } else {
      throw new Error(listResult.message || '获取文件列表失败')
    }

    // 测试3: 直接API调用验证
    console.log('🌐 测试3: 直接API调用验证...')
    const startTime3 = Date.now()
    const response = await fetch('https://open-api.123pan.com/api/v1/access_token', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Platform': 'open_platform'
      },
      body: JSON.stringify({
        clientID: config.clientId,
        clientSecret: config.clientSecret
      }),
      mode: 'cors'
    })
    const duration3 = Date.now() - startTime3
    
    if (response.ok) {
      results.push({
        test: '直接API调用',
        status: '✅ 成功',
        duration: `${duration3}ms`,
        details: `HTTP ${response.status} - 官方API连通正常`
      })
      console.log(`✅ 直接API调用成功 (${duration3}ms)`)
    } else {
      throw new Error(`HTTP ${response.status}: ${response.statusText}`)
    }

    // 输出测试结果
    console.log('\n🎉 API测试完成！所有测试通过：')
    results.forEach((result, index) => {
      console.log(`${index + 1}. ${result.test}: ${result.status} (${result.duration})`)
      console.log(`   ${result.details}`)
    })

    return {
      success: true,
      message: '所有API测试通过',
      results,
      totalDuration: results.reduce((sum, r) => sum + parseInt(r.duration), 0)
    }

  } catch (error) {
    console.error('❌ API测试失败:', error.message)
    
    results.push({
      test: '测试失败',
      status: '❌ 失败',
      duration: '0ms',
      details: error.message
    })

    return {
      success: false,
      message: error.message,
      results
    }
  }
}

/**
 * 在浏览器控制台运行测试
 * 使用方法：在浏览器控制台输入 window.testApi()
 */
export function setupConsoleTest() {
  window.testApi = async () => {
    try {
      const result = await quickApiTest()
      
      if (result.success) {
        console.log('%c🎉 API修复验证成功！', 'color: green; font-size: 16px; font-weight: bold;')
        console.log('所有123云盘API调用正常，不再使用CORS代理')
      } else {
        console.log('%c❌ API测试失败', 'color: red; font-size: 16px; font-weight: bold;')
        console.log('请检查API配置或网络连接')
      }
      
      return result
    } catch (error) {
      console.error('测试执行失败:', error)
      return { success: false, message: error.message }
    }
  }
  
  console.log('%c💡 API测试工具已加载', 'color: blue; font-weight: bold;')
  console.log('在控制台输入 testApi() 来验证123云盘API修复效果')
}

/**
 * 检查API配置状态
 */
export function checkApiConfig() {
  const config = globalSettings.storage?.cloudPan123
  
  return {
    configured: !!(config?.clientId && config?.clientSecret),
    clientId: config?.clientId ? '已配置' : '未配置',
    clientSecret: config?.clientSecret ? '已配置' : '未配置',
    baseUrl: config?.baseUrl || 'https://open-api.123pan.com',
    basePath: config?.basePath || '0 (根目录)'
  }
}

/**
 * 生成API测试报告
 */
export async function generateTestReport() {
  const configStatus = checkApiConfig()
  
  if (!configStatus.configured) {
    return {
      success: false,
      message: '请先配置123云盘API凭证',
      config: configStatus
    }
  }

  const testResult = await quickApiTest()
  
  return {
    timestamp: new Date().toISOString(),
    config: configStatus,
    test: testResult,
    summary: {
      configured: configStatus.configured,
      apiWorking: testResult.success,
      totalTests: testResult.results.length,
      passedTests: testResult.results.filter(r => r.status.includes('成功')).length
    }
  }
}
