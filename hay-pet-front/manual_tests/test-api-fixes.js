/**
 * 123云盘API参数格式修复测试脚本
 * 测试修复后的API调用是否正常工作
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'

// 测试配置（请替换为实际的API凭证）
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: '19242167' // 使用配置的basePath
}

async function testAPIFixes() {
  console.log('🚀 开始测试123云盘API参数格式修复...')
  
  try {
    // 1. 创建客户端并获取访问令牌
    console.log('\n1. 初始化客户端...')
    const client = new CloudPan123Client(testConfig)
    
    const tokenResult = await client.getAccessToken()
    if (!tokenResult.success) {
      console.log('❌ 获取访问令牌失败:', tokenResult.error)
      return
    }
    console.log('✅ 访问令牌获取成功')
    
    // 2. 测试文件列表获取（修复后的 listFiles）
    console.log('\n2. 测试文件列表获取（修复后的 listFiles）...')
    try {
      const listResult = await client.listFiles('/', {
        parentFileID: parseInt(testConfig.basePath) || 0,
        limit: 10
      })
      
      if (listResult.success) {
        console.log('✅ 文件列表获取成功')
        console.log('文件数量:', listResult.data?.fileList?.length || 0)
        if (listResult.data?.fileList?.length > 0) {
          console.log('前3个文件:', listResult.data.fileList.slice(0, 3).map(f => ({
            name: f.fileName || f.filename || f.name,
            type: f.type,
            fileID: f.fileID
          })))
        }
      } else {
        console.log('❌ 文件列表获取失败')
      }
    } catch (error) {
      console.log('❌ 文件列表获取异常:', error.message)
    }
    
    // 3. 测试文件夹检查功能（依赖于修复后的 listFiles）
    console.log('\n3. 测试文件夹检查功能...')
    try {
      const testFolderName = 'pets' // 假设存在的文件夹
      const checkResult = await client.checkFolderExists(testFolderName, parseInt(testConfig.basePath) || 0)
      
      if (checkResult) {
        console.log('✅ 文件夹检查成功 - 找到文件夹:', checkResult)
      } else {
        console.log('ℹ️ 文件夹检查成功 - 文件夹不存在或未找到')
      }
    } catch (error) {
      console.log('❌ 文件夹检查异常:', error.message)
    }
    
    // 4. 测试文件夹创建（确保不破坏已修复的功能）
    console.log('\n4. 测试文件夹创建（确保不破坏已修复的功能）...')
    try {
      const testFolderName = `测试文件夹_${Date.now()}`
      const createResult = await client.createFolder(testFolderName, parseInt(testConfig.basePath) || 0)
      
      if (createResult.success) {
        console.log('✅ 文件夹创建成功:', createResult.data)
        
        // 验证创建的文件夹
        const verifyResult = await client.checkFolderExists(testFolderName, parseInt(testConfig.basePath) || 0)
        if (verifyResult) {
          console.log('✅ 文件夹创建验证成功')
        } else {
          console.log('❌ 文件夹创建验证失败')
        }
      } else {
        console.log('❌ 文件夹创建失败:', createResult.message)
      }
    } catch (error) {
      console.log('❌ 文件夹创建异常:', error.message)
    }
    
    // 5. 测试文件创建API（修复后的 createFile）
    console.log('\n5. 测试文件创建API（修复后的 createFile）...')
    try {
      const testFileName = 'test-api-fix.txt'
      const testContent = 'API修复测试文件内容'
      const testFile = new Blob([testContent], { type: 'text/plain' })
      
      // 计算MD5
      const md5 = await client.calculateFileMD5(testFile)
      console.log('文件MD5:', md5)
      
      // 创建文件
      const createFileResult = await client.createFile(testFileName, md5, testFile.size, parseInt(testConfig.basePath) || 0)
      console.log('✅ 文件创建API调用成功:', createFileResult)
      
    } catch (error) {
      console.log('❌ 文件创建API异常:', error.message)
    }
    
    console.log('\n🎉 API修复测试完成！')
    
  } catch (error) {
    console.error('❌ 测试过程中出现错误:', error)
    console.error('错误堆栈:', error.stack)
  }
}

// 运行测试
testAPIFixes()
