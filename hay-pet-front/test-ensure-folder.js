/**
 * 测试ensureFolder功能修复
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'

// 测试配置
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: '19242167' // 使用配置的目录ID
}

async function testEnsureFolder() {
  console.log('🧪 测试ensureFolder功能修复')
  
  try {
    const client = new CloudPan123Client(testConfig)
    
    // 获取访问令牌
    console.log('\n1️⃣ 获取访问令牌...')
    const tokenResult = await client.getAccessToken()
    if (!tokenResult.success) {
      console.log('❌ 令牌获取失败:', tokenResult.error)
      return
    }
    console.log('✅ 令牌获取成功')
    
    const testFolderName = `ensureFolder测试_${Date.now()}`
    console.log('\n2️⃣ 测试文件夹名:', testFolderName)
    
    // 第一次调用ensureFolder（应该创建新文件夹）
    console.log('\n3️⃣ 第一次调用ensureFolder（创建新文件夹）...')
    const firstResult = await client.ensureFolder(testFolderName)
    
    if (firstResult.success) {
      console.log('✅ 第一次调用成功')
      console.log('- 文件夹ID:', firstResult.data.dirID || firstResult.data.fileID)
      console.log('- 是否已存在:', firstResult.existed)
      console.log('- 预期existed为false:', firstResult.existed === false ? '✅' : '❌')
    } else {
      console.log('❌ 第一次调用失败:', firstResult.message)
      return
    }
    
    // 第二次调用ensureFolder（应该检测到已存在）
    console.log('\n4️⃣ 第二次调用ensureFolder（应该检测到已存在）...')
    const secondResult = await client.ensureFolder(testFolderName)
    
    if (secondResult.success) {
      console.log('✅ 第二次调用成功')
      console.log('- 文件夹ID:', secondResult.data.dirID || secondResult.data.fileID)
      console.log('- 是否已存在:', secondResult.existed)
      console.log('- 预期existed为true:', secondResult.existed === true ? '✅' : '❌')
      
      // 验证两次返回的ID是否相同
      const firstID = firstResult.data.dirID || firstResult.data.fileID
      const secondID = secondResult.data.dirID || secondResult.data.fileID
      console.log('- ID是否相同:', firstID === secondID ? '✅' : '❌')
      
    } else {
      console.log('❌ 第二次调用失败:', secondResult.message)
    }
    
    // 测试checkFolderExists
    console.log('\n5️⃣ 测试checkFolderExists...')
    const checkResult = await client.checkFolderExists(testFolderName)
    
    if (checkResult) {
      console.log('✅ checkFolderExists成功找到文件夹')
      console.log('- 文件夹ID:', checkResult.fileID)
      console.log('- 文件夹名:', checkResult.fileName)
    } else {
      console.log('❌ checkFolderExists未找到文件夹')
    }
    
  } catch (error) {
    console.error('❌ 测试失败:', error.message)
  }
}

testEnsureFolder()
