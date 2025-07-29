/**
 * 测试 listFiles API 参数修复
 * 验证使用 parentID 而不是 parentFileID
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'

// 测试配置（请替换为实际的API凭证）
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: '19242167' // 使用正确的目录ID
}

async function testListFilesFix() {
  console.log('🚀 测试 listFiles API 参数修复...')
  
  try {
    // 1. 创建客户端并获取访问令牌
    const client = new CloudPan123Client(testConfig)
    
    console.log('\n1. 获取访问令牌...')
    const tokenResult = await client.getAccessToken()
    if (!tokenResult.success) {
      console.log('❌ 获取访问令牌失败:', tokenResult.error)
      return
    }
    console.log('✅ 访问令牌获取成功')
    
    // 2. 测试文件列表获取（使用修复后的 parentID 参数）
    console.log('\n2. 测试文件列表获取（使用 parentID 参数）...')
    
    const listOptions = {
      parentFileID: parseInt(testConfig.basePath) || 0,
      limit: 10
    }
    
    console.log('调用参数:', listOptions)
    console.log('预期API参数: { parentID:', listOptions.parentFileID, ', page: 1, limit: 10, ... }')
    
    const listResult = await client.listFiles('/', listOptions)
    
    if (listResult.success) {
      console.log('✅ 文件列表获取成功!')
      console.log('文件数量:', listResult.data?.fileList?.length || 0)
      console.log('总文件数:', listResult.data?.total || 0)
      
      if (listResult.data?.fileList?.length > 0) {
        console.log('\n前3个文件:')
        listResult.data.fileList.slice(0, 3).forEach((file, index) => {
          console.log(`${index + 1}. ${file.fileName || file.filename || file.name} (ID: ${file.fileID}, 类型: ${file.type === 1 ? '文件夹' : '文件'})`)
        })
      }
      
      // 3. 测试文件夹检查功能（依赖于 listFiles）
      console.log('\n3. 测试文件夹检查功能...')
      const testFolderName = 'pets' // 假设存在的文件夹名
      
      const checkResult = await client.checkFolderExists(testFolderName, parseInt(testConfig.basePath) || 0)
      
      if (checkResult) {
        console.log('✅ 文件夹检查成功 - 找到文件夹:', checkResult)
      } else {
        console.log('ℹ️ 文件夹检查成功 - 文件夹不存在或未找到')
      }
      
    } else {
      console.log('❌ 文件列表获取失败:', listResult.message)
    }
    
  } catch (error) {
    console.error('❌ 测试失败:', error.message)
    console.error('详细错误:', error)
  }
}

// 运行测试
testListFilesFix()
