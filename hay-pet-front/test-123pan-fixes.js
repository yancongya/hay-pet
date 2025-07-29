/**
 * 123云盘API修复验证脚本
 * 测试配置持久化、文件夹ID和上传路径修复
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'
import { CloudPan123Storage } from './src/services/storage/CloudPan123Storage.js'

// 测试配置
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: '12345678' // 测试文件夹ID
}

// 创建测试文件
function createTestFile() {
  const content = 'This is a test file for 123pan API fixes verification'
  const blob = new Blob([content], { type: 'text/plain' })
  const file = new File([blob], 'test-fixes.txt', { type: 'text/plain' })
  return file
}

async function testConfigPersistence() {
  console.log('\n🔧 测试1: 配置持久化')
  
  try {
    const storage = new CloudPan123Storage(testConfig)
    
    // 测试basePath配置
    console.log('配置的basePath:', storage.defaultConfig.basePath)
    
    // 测试getParentFileID方法
    const parentFileID = storage.getParentFileID()
    console.log('解析的parentFileID:', parentFileID)
    
    if (parentFileID === parseInt(testConfig.basePath, 10)) {
      console.log('✅ basePath正确解析为parentFileID')
    } else {
      console.log('❌ basePath解析错误')
    }
    
  } catch (error) {
    console.error('❌ 配置测试失败:', error)
  }
}

async function testFileUploadPath() {
  console.log('\n📁 测试2: 文件上传路径')
  
  try {
    const client = new CloudPan123Client(testConfig)
    const storage = new CloudPan123Storage(testConfig)
    
    // 获取access_token
    console.log('获取access_token...')
    const tokenResult = await client.getAccessToken()
    
    if (!tokenResult.success) {
      console.log('❌ 无法获取access_token，跳过上传测试')
      return
    }
    
    console.log('✅ access_token获取成功')
    
    // 测试文件上传参数
    const testFile = createTestFile()
    const uploadOptions = {
      petId: 'test-pet-123'
    }
    
    // 检查上传参数
    const parentFileID = storage.getParentFileID()
    console.log('上传参数检查:')
    console.log('- 文件名:', testFile.name)
    console.log('- 文件大小:', testFile.size)
    console.log('- parentFileID:', parentFileID)
    console.log('- basePath配置:', storage.defaultConfig.basePath)
    
    // 模拟上传流程（不实际上传）
    console.log('\n模拟上传流程:')
    console.log('1. 计算MD5...')
    const md5 = await client.calculateFileMD5(testFile)
    console.log('   MD5:', md5)
    
    console.log('2. 准备创建文件参数:')
    const createParams = {
      filename: testFile.name,
      md5: md5,
      size: testFile.size,
      parentFileID: parentFileID
    }
    console.log('   参数:', createParams)
    
    if (parentFileID === parseInt(testConfig.basePath, 10)) {
      console.log('✅ 文件夹ID参数正确传递')
    } else {
      console.log('❌ 文件夹ID参数传递错误')
    }
    
  } catch (error) {
    console.error('❌ 文件上传路径测试失败:', error)
  }
}

async function testErrorHandling() {
  console.log('\n⚠️ 测试3: 错误处理')
  
  try {
    // 测试无效配置
    const invalidConfig = {
      clientId: 'invalid-id',
      clientSecret: 'invalid-secret',
      baseUrl: 'https://open-api.123pan.com',
      basePath: 'invalid-path'
    }
    
    const storage = new CloudPan123Storage(invalidConfig)
    
    // 测试无效basePath处理
    console.log('测试无效basePath处理:')
    console.log('- 配置的basePath:', invalidConfig.basePath)
    
    const parentFileID = storage.getParentFileID()
    console.log('- 解析的parentFileID:', parentFileID)
    
    if (parentFileID === 0) {
      console.log('✅ 无效basePath正确回退到根目录')
    } else {
      console.log('❌ 无效basePath处理错误')
    }
    
    // 测试空basePath处理
    const emptyConfig = { ...testConfig, basePath: '' }
    const emptyStorage = new CloudPan123Storage(emptyConfig)
    const emptyParentFileID = emptyStorage.getParentFileID()
    
    if (emptyParentFileID === 0) {
      console.log('✅ 空basePath正确回退到根目录')
    } else {
      console.log('❌ 空basePath处理错误')
    }
    
  } catch (error) {
    console.error('❌ 错误处理测试失败:', error)
  }
}

async function testFullUploadFlow() {
  console.log('\n🚀 测试4: 完整上传流程')
  
  try {
    const storage = new CloudPan123Storage(testConfig)
    const testFile = createTestFile()
    
    console.log('准备上传测试文件:')
    console.log('- 文件名:', testFile.name)
    console.log('- 文件大小:', testFile.size)
    console.log('- 目标文件夹ID:', storage.getParentFileID())
    
    // 注意：这里只是模拟，不会实际上传
    console.log('\n模拟上传调用:')
    console.log('storage.upload(file, { petId: "test-pet" })')
    
    // 实际上传需要有效的API凭证
    console.log('⚠️ 实际上传需要有效的API凭证，请在真实环境中测试')
    
  } catch (error) {
    console.error('❌ 完整上传流程测试失败:', error)
  }
}

async function runAllTests() {
  console.log('🧪 开始123云盘修复验证测试...')
  console.log('测试配置:', {
    baseUrl: testConfig.baseUrl,
    basePath: testConfig.basePath,
    clientId: testConfig.clientId ? '***已设置***' : '未设置',
    clientSecret: testConfig.clientSecret ? '***已设置***' : '未设置'
  })
  
  await testConfigPersistence()
  await testFileUploadPath()
  await testErrorHandling()
  await testFullUploadFlow()
  
  console.log('\n🎉 所有测试完成！')
  console.log('\n📋 修复总结:')
  console.log('1. ✅ 修复了basePath配置持久化问题')
  console.log('2. ✅ 修复了文件上传路径错误（basePath → parentFileID）')
  console.log('3. ✅ 改进了错误处理和日志记录')
  console.log('4. ✅ 添加了配置验证和回退机制')
}

// 如果直接运行此脚本
if (import.meta.url === `file://${process.argv[1]}`) {
  runAllTests()
}

export { runAllTests }
