/**
 * 123云盘文件夹创建功能测试 - 严格按照官方API文档
 * 
 * 测试目标：
 * 1. 验证API端点：POST /upload/v1/file/mkdir
 * 2. 验证请求参数：{ name: string, parentID: number }
 * 3. 验证请求头：Authorization, Platform, Content-Type
 * 4. 验证错误处理和响应解析
 */

import { CloudPan123Client } from './src/services/storage/CloudPan123Client.js'

// 测试配置 - 请替换为实际的API凭证
const testConfig = {
  clientId: 'your-client-id-here',
  clientSecret: 'your-client-secret-here',
  baseUrl: 'https://open-api.123pan.com',
  basePath: '19242167' // 使用正确的目录ID，不是0
}

/**
 * 主测试函数
 */
async function testOfficialFolderCreation() {
  console.log('🚀 123云盘文件夹创建功能测试 - 官方API规范')
  console.log('=' .repeat(60))
  
  console.log('📋 测试配置:')
  console.log('- API端点: POST /upload/v1/file/mkdir')
  console.log('- 基础URL:', testConfig.baseUrl)
  console.log('- 父目录ID:', testConfig.basePath)
  console.log('- 客户端ID:', testConfig.clientId ? '已配置' : '❌ 未配置')
  console.log('- 客户端密钥:', testConfig.clientSecret ? '已配置' : '❌ 未配置')
  console.log('')

  try {
    // 1. 创建客户端实例
    console.log('1️⃣ 创建123云盘客户端...')
    const client = new CloudPan123Client(testConfig)
    console.log('✅ 客户端创建成功')

    // 2. 获取访问令牌
    console.log('\n2️⃣ 获取访问令牌...')
    const tokenResult = await client.getAccessToken()
    
    if (!tokenResult.success) {
      console.log('❌ 获取访问令牌失败:', tokenResult.error)
      console.log('请检查 clientId 和 clientSecret 是否正确')
      return
    }
    
    console.log('✅ 访问令牌获取成功')
    console.log('- 令牌前缀:', client.accessToken ? client.accessToken.substring(0, 20) + '...' : '无')

    // 3. 测试文件夹创建（使用正确的参数格式）
    console.log('\n3️⃣ 测试文件夹创建...')
    
    const testFolderName = `官方API测试_${Date.now()}`
    const parentID = parseInt(testConfig.basePath)
    
    console.log('📤 创建参数:')
    console.log('- 文件夹名称:', testFolderName)
    console.log('- 父目录ID:', parentID)
    console.log('- API端点: POST /upload/v1/file/mkdir')
    console.log('- 预期请求体: { name: "' + testFolderName + '", parentID: ' + parentID + ' }')
    console.log('- 预期请求头: Authorization: Bearer {token}, Platform: open_platform')
    
    const createResult = await client.createFolder(testFolderName, parentID)
    
    if (createResult.success) {
      console.log('\n✅ 文件夹创建成功!')
      console.log('📥 返回数据:', {
        目录ID: createResult.data?.dirID,
        文件夹名称: createResult.data?.fileName,
        父目录ID: createResult.data?.parentID,
        类型: createResult.data?.type === 1 ? '文件夹' : '未知'
      })
      
      // 4. 验证文件夹是否真的创建成功（通过列表API）
      console.log('\n4️⃣ 验证文件夹创建结果...')
      await verifyFolderCreation(client, testFolderName, parentID)
      
    } else {
      console.log('\n❌ 文件夹创建失败!')
      console.log('错误信息:', createResult.message)
      console.log('错误详情:', createResult.error?.message)
      
      // 分析可能的错误原因
      await analyzePossibleErrors(createResult)
    }

    // 5. 测试错误处理（尝试创建同名文件夹）
    if (createResult.success) {
      console.log('\n5️⃣ 测试错误处理（重复文件夹名）...')
      await testErrorHandling(client, testFolderName, parentID)
    }

  } catch (error) {
    console.error('\n❌ 测试过程中发生异常:', error.message)
    console.error('详细错误:', error)
  }
}

/**
 * 验证文件夹创建结果
 */
async function verifyFolderCreation(client, folderName, parentID) {
  try {
    console.log('🔍 通过文件列表API验证文件夹是否存在...')
    
    const listResult = await client.listFiles('/', {
      parentFileID: parentID,
      limit: 100
    })
    
    if (listResult.success && listResult.data?.fileList) {
      const createdFolder = listResult.data.fileList.find(
        file => file.fileName === folderName && file.type === 1
      )
      
      if (createdFolder) {
        console.log('✅ 验证成功 - 文件夹已在目录中找到')
        console.log('- 文件夹ID:', createdFolder.fileID)
        console.log('- 文件夹名称:', createdFolder.fileName)
        console.log('- 文件夹类型:', createdFolder.type === 1 ? '文件夹' : '文件')
      } else {
        console.log('⚠️ 验证失败 - 文件夹未在目录列表中找到')
        console.log('目录中的文件夹:', listResult.data.fileList
          .filter(f => f.type === 1)
          .map(f => f.fileName)
        )
      }
    } else {
      console.log('⚠️ 无法获取文件列表进行验证:', listResult.message)
    }
  } catch (error) {
    console.log('⚠️ 验证过程出错:', error.message)
  }
}

/**
 * 测试错误处理
 */
async function testErrorHandling(client, folderName, parentID) {
  try {
    console.log('🧪 尝试创建同名文件夹（应该失败）...')
    
    const duplicateResult = await client.createFolder(folderName, parentID)
    
    if (!duplicateResult.success) {
      console.log('✅ 错误处理正确 - 检测到重复文件夹名')
      console.log('错误信息:', duplicateResult.message)
    } else {
      console.log('⚠️ 意外结果 - 同名文件夹创建成功（可能API允许重复名称）')
    }
  } catch (error) {
    console.log('⚠️ 错误处理测试失败:', error.message)
  }
}

/**
 * 分析可能的错误原因
 */
async function analyzePossibleErrors(createResult) {
  console.log('\n🔍 错误原因分析:')
  
  const errorMessage = createResult.message || ''
  
  if (errorMessage.includes('parentID')) {
    console.log('❌ 父目录ID问题:')
    console.log('  - 确保 basePath 配置为有效的目录ID（如 19242167）')
    console.log('  - 不能使用根目录ID（0）')
    console.log('  - 检查目录ID是否存在且有权限')
  }
  
  if (errorMessage.includes('认证') || errorMessage.includes('401')) {
    console.log('❌ 认证问题:')
    console.log('  - 检查 clientId 和 clientSecret 是否正确')
    console.log('  - 确认API密钥是否有效且未过期')
  }
  
  if (errorMessage.includes('权限') || errorMessage.includes('403')) {
    console.log('❌ 权限问题:')
    console.log('  - 检查账户是否有创建文件夹的权限')
    console.log('  - 确认目标目录是否允许创建子文件夹')
  }
  
  if (errorMessage.includes('频繁') || errorMessage.includes('429')) {
    console.log('❌ API限流问题:')
    console.log('  - 请等待一段时间后重试')
    console.log('  - 考虑增加请求间隔时间')
  }
}

// 运行测试
console.log('开始测试...\n')
testOfficialFolderCreation()
  .then(() => {
    console.log('\n🎉 测试完成!')
  })
  .catch((error) => {
    console.error('\n💥 测试异常终止:', error)
  })
