/**
 * 123云盘API测试脚本
 * 用于验证API配置和连接功能
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'
import { CloudPan123Storage } from './src/services/storage/CloudPan123Storage.js'

// 测试配置（请替换为实际的API凭证）
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: ''
}

// 创建测试文件
function createTestFile() {
  const content = 'This is a test file for 123pan API testing'
  const blob = new Blob([content], { type: 'text/plain' })
  const file = new File([blob], 'test-file.txt', { type: 'text/plain' })
  return file
}

async function testCloudPan123API() {
  console.log('🚀 开始测试123云盘API...')

  try {
    // 测试1: 验证配置
    console.log('\n📋 测试1: 验证配置')
    const client = new CloudPan123Client(testConfig)
    console.log('✅ 配置验证通过')

    // 测试2: 测试连接
    console.log('\n🔗 测试2: 测试连接')
    const connectionResult = await client.testConnection()
    console.log('连接测试结果:', connectionResult)

    if (connectionResult.success) {
      console.log('✅ 连接测试成功')
    } else {
      console.log('❌ 连接测试失败:', connectionResult.error)
      return
    }

    // 测试3: 测试存储策略
    console.log('\n📦 测试3: 测试存储策略')
    const storage = new CloudPan123Storage(testConfig)
    const storageTestResult = await storage.testConnection()
    console.log('存储策略测试结果:', storageTestResult)

    if (storageTestResult.success) {
      console.log('✅ 存储策略测试成功')
    } else {
      console.log('❌ 存储策略测试失败:', storageTestResult.message)
      return
    }

    // 测试4: 文件上传
    console.log('\n📤 测试4: 文件上传')
    const testFile = createTestFile()
    const uploadOptions = {
      petId: 'test-pet-123',
      prefix: 'test'
    }

    try {
      const uploadResult = await storage.upload(testFile, uploadOptions)
      console.log('上传结果:', uploadResult)
      console.log('✅ 文件上传成功')

      // 测试5: 文件列表
      console.log('\n📋 测试5: 文件列表')
      const listResult = await storage.list('test', { limit: 10 })
      console.log('文件列表结果:', listResult)
      console.log('✅ 文件列表获取成功')

      // 测试6: 文件删除
      console.log('\n🗑️ 测试6: 文件删除')
      const deleteResult = await storage.delete(uploadResult.path)
      console.log('删除结果:', deleteResult)
      console.log('✅ 文件删除成功')

    } catch (uploadError) {
      console.log('❌ 文件操作测试失败:', uploadError.message)
    }

    console.log('\n🎉 所有测试完成！')

  } catch (error) {
    console.error('❌ 测试过程中出现错误:', error)
  }
}

// 如果直接运行此脚本
if (import.meta.url === `file://${process.argv[1]}`) {
  testCloudPan123API()
}

export { testCloudPan123API }
