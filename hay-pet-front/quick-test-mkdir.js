/**
 * 快速测试123云盘文件夹创建功能
 * 验证重新实现的 createFolder 方法
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'

// 测试配置
const config = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: '19242167' // 重要：使用正确的目录ID
}

async function quickTest() {
  console.log('🚀 快速测试文件夹创建功能')
  console.log('配置的父目录ID:', config.basePath)
  
  try {
    const client = new CloudPan123Client(config)
    
    // 获取访问令牌
    console.log('\n获取访问令牌...')
    const tokenResult = await client.getAccessToken()
    if (!tokenResult.success) {
      console.log('❌ 令牌获取失败:', tokenResult.error)
      return
    }
    console.log('✅ 令牌获取成功')
    
    // 创建测试文件夹
    console.log('\n创建测试文件夹...')
    const folderName = `快速测试_${Date.now()}`
    
    console.log('调用参数:')
    console.log('- 文件夹名:', folderName)
    console.log('- 父目录ID:', config.basePath)
    
    const result = await client.createFolder(folderName)
    
    if (result.success) {
      console.log('✅ 创建成功!')
      console.log('返回数据:', result.data)
    } else {
      console.log('❌ 创建失败:', result.message)
    }
    
  } catch (error) {
    console.error('❌ 测试失败:', error.message)
  }
}

quickTest()
