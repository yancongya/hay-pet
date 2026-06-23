/**
 * 123云盘API修复版本测试脚本
 * 基于官方SDK实现的正确上传流程测试
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'

// 测试配置（请替换为实际的API凭证）
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: ''
}

// 创建测试文件
function createTestFile() {
  const content = 'This is a test file for 123pan API testing - Fixed Version'
  const blob = new Blob([content], { type: 'text/plain' })
  const file = new File([blob], 'test-file-fixed.txt', { type: 'text/plain' })
  return file
}

async function testFixed123PanAPI() {
  console.log('🚀 开始测试修复版本的123云盘API...')

  try {
    // 测试1: 验证配置
    console.log('\n📋 测试1: 验证配置')
    const client = new CloudPan123Client(testConfig)
    console.log('✅ 配置验证通过')

    // 测试2: 获取access_token
    console.log('\n🔑 测试2: 获取access_token')
    const tokenResult = await client.getAccessToken()
    console.log('Token获取结果:', tokenResult)

    if (tokenResult.success) {
      console.log('✅ access_token获取成功')
    } else {
      console.log('❌ access_token获取失败:', tokenResult.error)
      return
    }

    // 测试3: 测试连接
    console.log('\n🔗 测试3: 测试连接')
    const connectionResult = await client.testConnection()
    console.log('连接测试结果:', connectionResult)

    if (connectionResult.success) {
      console.log('✅ 连接测试成功')
    } else {
      console.log('❌ 连接测试失败:', connectionResult.error)
      return
    }

    // 测试4: 文件上传（新的分步骤流程）
    console.log('\n📤 测试4: 文件上传（分步骤流程）')
    const testFile = createTestFile()
    
    try {
      console.log('开始上传文件:', testFile.name)
      
      // 计算MD5
      console.log('计算文件MD5...')
      const md5 = await client.calculateFileMD5(testFile)
      console.log('文件MD5:', md5)
      
      // 创建文件
      console.log('创建文件...')
      const createResult = await client.createFile(testFile.name, md5, testFile.size, 0)
      console.log('创建文件结果:', createResult)
      
      if (createResult.reuse && createResult.fileID) {
        console.log('✅ 文件秒传成功')
      } else if (createResult.preuploadID) {
        console.log('需要分片上传，preuploadID:', createResult.preuploadID)
        
        // 获取上传URL
        console.log('获取上传URL...')
        const uploadUrl = await client.getUploadUrl(createResult.preuploadID, 1)
        console.log('上传URL:', uploadUrl ? '已获取' : '获取失败')
        
        if (uploadUrl) {
          // 上传分片
          console.log('上传文件分片...')
          const uploadSuccess = await client.uploadChunk(uploadUrl, testFile)
          console.log('分片上传结果:', uploadSuccess)
          
          if (uploadSuccess) {
            // 完成上传
            console.log('完成上传...')
            const finishResult = await client.finishUpload(createResult.preuploadID)
            console.log('完成上传结果:', finishResult)
            console.log('✅ 文件上传成功')
          } else {
            console.log('❌ 分片上传失败')
          }
        } else {
          console.log('❌ 获取上传URL失败')
        }
      } else {
        console.log('❌ 创建文件失败，无法继续上传')
      }

    } catch (uploadError) {
      console.log('❌ 文件上传测试失败:', uploadError.message)
      console.error('详细错误:', uploadError)
    }

    console.log('\n🎉 修复版本测试完成！')

  } catch (error) {
    console.error('❌ 测试过程中出现错误:', error)
    console.error('错误堆栈:', error.stack)
  }
}

// 如果直接运行此脚本
if (import.meta.url === `file://${process.argv[1]}`) {
  testFixed123PanAPI()
}

export { testFixed123PanAPI }
