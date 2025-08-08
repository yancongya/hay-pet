/**
 * 宠物文件夹创建问题诊断脚本
 * 用于测试和诊断初始化宠物文件夹功能的问题
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'
import { PetFileManager } from './src/services/storage/PetFileManager.js'
import { globalSettings } from './src/utils/settings.js'

async function testPetFolderCreation() {
  console.log('🔍 开始诊断宠物文件夹创建问题...')
  
  try {
    // 1. 检查配置
    console.log('\n📋 步骤1: 检查配置')
    const config = globalSettings?.storage?.cloudPan123
    console.log('当前配置:', {
      clientId: config?.clientId ? '已配置' : '未配置',
      clientSecret: config?.clientSecret ? '已配置' : '未配置',
      baseUrl: config?.baseUrl || '未配置',
      basePath: config?.basePath || '未配置',
      enabled: config?.enabled || false
    })
    
    if (!config?.clientId || !config?.clientSecret) {
      console.error('❌ 配置不完整：缺少 clientId 或 clientSecret')
      return
    }
    
    if (!config?.basePath) {
      console.error('❌ 配置不完整：缺少 basePath（文件夹ID）')
      return
    }
    
    // 2. 测试连接
    console.log('\n🔗 步骤2: 测试API连接')
    const client = new CloudPan123Client(config)
    const connectionResult = await client.testConnection()
    console.log('连接测试结果:', connectionResult)
    
    if (!connectionResult.success) {
      console.error('❌ API连接失败:', connectionResult.message)
      return
    }
    
    // 3. 测试文件夹创建
    console.log('\n📁 步骤3: 测试文件夹创建')
    const testFolderName = `测试文件夹_${Date.now()}`
    console.log(`尝试创建测试文件夹: ${testFolderName}`)
    
    const createResult = await client.createFolder(testFolderName)
    console.log('创建结果:', createResult)
    
    if (!createResult.success) {
      console.error('❌ 文件夹创建失败:', createResult.message)
      return
    }
    
    console.log('✅ 测试文件夹创建成功，ID:', createResult.data.dirID)
    
    // 4. 测试PetFileManager
    console.log('\n🐾 步骤4: 测试PetFileManager')
    const petFileManager = new PetFileManager(config)
    
    // 获取宠物列表
    console.log('获取宠物列表...')
    const pets = await petFileManager.getUserPets()
    console.log('宠物列表:', pets)
    
    if (pets.length === 0) {
      console.warn('⚠️ 没有找到宠物，请先添加宠物')
      return
    }
    
    // 测试第一个宠物的文件夹初始化
    const testPet = pets[0]
    console.log(`测试宠物: ${testPet.name}`)
    
    const initResult = await petFileManager.initializePetFolders(testPet)
    console.log('初始化结果:', initResult)
    
    if (initResult.success) {
      console.log('✅ 宠物文件夹初始化成功')
      if (initResult.existed) {
        console.log('📁 文件夹已存在')
      } else {
        console.log('🆕 文件夹创建成功')
      }
      console.log('文件夹结构:', initResult.data)
    } else {
      console.error('❌ 宠物文件夹初始化失败')
    }
    
    // 5. 清理测试文件夹
    console.log('\n🧹 步骤5: 清理测试文件夹')
    if (createResult.success && createResult.data.dirID) {
      const deleteResult = await client.deleteFile(createResult.data.dirID)
      console.log('删除测试文件夹结果:', deleteResult)
    }
    
    console.log('\n✅ 诊断完成！')
    
  } catch (error) {
    console.error('❌ 诊断过程中发生错误:', error)
  }
}

// 运行诊断
testPetFolderCreation() 