/**
 * 简单的文件夹创建测试脚本
 * 用于验证123云盘文件夹创建API
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'

// 测试配置（请替换为实际的API凭证）
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: '19242167' // 使用配置的目录ID，不是根目录0
}

async function testFolderCreation() {
  console.log('🚀 开始测试123云盘文件夹创建API...')
  
  try {
    // 1. 创建客户端
    console.log('\n1. 创建CloudPan123Client...')
    const client = new CloudPan123Client(testConfig)
    console.log('✅ 客户端创建成功')
    
    // 2. 获取访问令牌
    console.log('\n2. 获取访问令牌...')
    const tokenResult = await client.getAccessToken()
    console.log('✅ 访问令牌获取成功:', tokenResult.accessToken.substring(0, 20) + '...')
    
    // 3. 测试文件夹创建
    console.log('\n3. 测试文件夹创建...')
    const testFolderName = `测试文件夹_${Date.now()}`
    const parentFileID = parseInt(testConfig.basePath) || 0 // 使用配置的目录ID
    
    console.log('测试参数:')
    console.log('- 文件夹名称:', testFolderName)
    console.log('- 父文件夹ID:', parentFileID)
    
    const createResult = await client.createFolder(testFolderName, parentFileID)
    
    if (createResult.success) {
      console.log('✅ 文件夹创建成功!')
      console.log('创建结果:', createResult.data)
      
      // 4. 验证文件夹是否存在
      console.log('\n4. 验证文件夹是否存在...')
      const checkResult = await client.checkFolderExists(testFolderName, parentFileID)
      
      if (checkResult) {
        console.log('✅ 文件夹验证成功!')
        console.log('文件夹信息:', checkResult)
      } else {
        console.log('❌ 文件夹验证失败 - 未找到创建的文件夹')
      }
      
    } else {
      console.log('❌ 文件夹创建失败:', createResult.message)
    }
    
  } catch (error) {
    console.error('❌ 测试执行失败:', error)
    console.error('错误详情:', error.message)
    console.error('错误堆栈:', error.stack)
  }
}

// 运行测试
testFolderCreation()
