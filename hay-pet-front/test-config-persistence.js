/**
 * 配置持久化测试脚本
 * 测试basePath配置是否能正确保存和加载
 */

import { globalSettings, saveSettings, loadSettings } from './src/utils/settings.js'

async function testConfigPersistence() {
  console.log('🧪 开始测试配置持久化...')

  try {
    // 1. 加载当前设置
    console.log('\n📋 步骤1: 加载当前设置')
    await loadSettings()
    console.log('当前全局设置:', JSON.stringify(globalSettings, null, 2))

    // 2. 测试basePath配置
    console.log('\n📁 步骤2: 测试basePath配置')
    const testBasePath = '12345678'
    
    // 确保存储配置结构存在
    if (!globalSettings.storage) {
      globalSettings.storage = {}
    }
    if (!globalSettings.storage.cloudPan123) {
      globalSettings.storage.cloudPan123 = {}
    }

    // 设置测试值
    globalSettings.storage.cloudPan123.basePath = testBasePath
    console.log('设置basePath为:', testBasePath)

    // 3. 保存设置
    console.log('\n💾 步骤3: 保存设置')
    const saveResult = await saveSettings()
    console.log('保存结果:', saveResult)

    // 4. 清空内存中的设置
    console.log('\n🗑️ 步骤4: 清空内存设置')
    globalSettings.storage.cloudPan123.basePath = ''
    console.log('清空后的basePath:', globalSettings.storage.cloudPan123.basePath)

    // 5. 重新加载设置
    console.log('\n🔄 步骤5: 重新加载设置')
    await loadSettings()
    const loadedBasePath = globalSettings.storage?.cloudPan123?.basePath
    console.log('重新加载后的basePath:', loadedBasePath)

    // 6. 验证结果
    console.log('\n✅ 步骤6: 验证结果')
    if (loadedBasePath === testBasePath) {
      console.log('✅ 配置持久化测试成功！')
      console.log(`设置的值: ${testBasePath}`)
      console.log(`加载的值: ${loadedBasePath}`)
    } else {
      console.log('❌ 配置持久化测试失败！')
      console.log(`设置的值: ${testBasePath}`)
      console.log(`加载的值: ${loadedBasePath}`)
    }

    // 7. 测试本地存储
    console.log('\n🏠 步骤7: 检查本地存储')
    const localStorageData = localStorage.getItem('hay-pet-settings')
    if (localStorageData) {
      const parsedData = JSON.parse(localStorageData)
      const localBasePath = parsedData.storage?.cloudPan123?.basePath
      console.log('本地存储中的basePath:', localBasePath)
      
      if (localBasePath === testBasePath) {
        console.log('✅ 本地存储保存正确')
      } else {
        console.log('❌ 本地存储保存错误')
      }
    } else {
      console.log('❌ 本地存储中没有找到设置数据')
    }

  } catch (error) {
    console.error('❌ 测试过程中出现错误:', error)
  }
}

async function testStorageConfigIntegrity() {
  console.log('\n🔧 测试存储配置完整性...')

  try {
    await loadSettings()
    
    const storage = globalSettings.storage
    console.log('存储配置结构:')
    console.log('- storage存在:', !!storage)
    console.log('- cloudPan123存在:', !!storage?.cloudPan123)
    console.log('- supabase存在:', !!storage?.supabase)
    console.log('- provider:', storage?.provider)

    if (storage?.cloudPan123) {
      console.log('123云盘配置:')
      console.log('- clientId:', storage.cloudPan123.clientId ? '***已设置***' : '未设置')
      console.log('- clientSecret:', storage.cloudPan123.clientSecret ? '***已设置***' : '未设置')
      console.log('- baseUrl:', storage.cloudPan123.baseUrl)
      console.log('- basePath:', storage.cloudPan123.basePath)
      console.log('- enabled:', storage.cloudPan123.enabled)
    }

  } catch (error) {
    console.error('❌ 配置完整性测试失败:', error)
  }
}

async function runAllTests() {
  console.log('🚀 开始配置持久化测试套件...')
  
  await testConfigPersistence()
  await testStorageConfigIntegrity()
  
  console.log('\n🎉 所有测试完成！')
  console.log('\n📋 测试总结:')
  console.log('1. 配置持久化测试 - 验证basePath能否正确保存和加载')
  console.log('2. 配置完整性测试 - 验证存储配置结构是否完整')
  console.log('\n💡 如果测试失败，请检查:')
  console.log('- 浏览器是否支持localStorage')
  console.log('- 是否有网络连接（数据库保存）')
  console.log('- 设置页面的保存逻辑是否正确调用')
}

// 如果直接运行此脚本
if (import.meta.url === `file://${process.argv[1]}`) {
  runAllTests()
}

export { runAllTests, testConfigPersistence, testStorageConfigIntegrity }
