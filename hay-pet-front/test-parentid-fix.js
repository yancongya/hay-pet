/**
 * 测试 parentID 修复的脚本
 * 验证使用正确的目录ID而不是0
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'

// 测试配置（请替换为实际的API凭证）
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: '19242167' // 使用正确的目录ID
}

async function testParentIDFix() {
  console.log('🚀 测试 parentID 修复...')
  console.log('配置信息:', {
    baseUrl: testConfig.baseUrl,
    basePath: testConfig.basePath,
    clientId: testConfig.clientId ? '已设置' : '未设置',
    clientSecret: testConfig.clientSecret ? '已设置' : '未设置'
  })
  
  try {
    // 1. 创建客户端
    const client = new CloudPan123Client(testConfig)
    
    // 2. 获取访问令牌
    console.log('\n获取访问令牌...')
    const tokenResult = await client.getAccessToken()
    if (!tokenResult.success) {
      console.log('❌ 获取访问令牌失败:', tokenResult.error)
      return
    }
    console.log('✅ 访问令牌获取成功')
    
    // 3. 测试文件夹创建（使用正确的 parentID）
    console.log('\n测试文件夹创建...')
    const testFolderName = `测试修复_${Date.now()}`
    
    console.log('创建参数:')
    console.log('- 文件夹名:', testFolderName)
    console.log('- 父目录ID:', testConfig.basePath)
    console.log('- API端点: /upload/v1/file/mkdir')
    console.log('- 参数格式: { parentID: number, name: string }')
    
    const createResult = await client.createFolder(testFolderName, parseInt(testConfig.basePath))
    
    if (createResult.success) {
      console.log('✅ 文件夹创建成功!')
      console.log('返回数据:', createResult.data)
    } else {
      console.log('❌ 文件夹创建失败:', createResult.message || '未知错误')
    }
    
  } catch (error) {
    console.error('❌ 测试失败:', error.message)
    console.error('详细错误:', error)
  }
}

// 运行测试
testParentIDFix()
