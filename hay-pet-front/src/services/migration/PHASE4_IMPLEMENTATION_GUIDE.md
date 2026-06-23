# 第四阶段实施指南：具体代码改造步骤

## 🚀 开始之前

确保您已经完成了前三个阶段的改造，并且以下组件正常工作：
- ✅ ConfigReader.js - 统一配置读取器
- ✅ MigrationStorageFacade.js - 存储操作门面  
- ✅ ErrorMessageFormatter.js - 统一错误处理

## 📋 第一步：扩展统一接口功能

### 1.1 扩展 MigrationStorageFacade.js

在现有的 `MigrationStorageFacade.js` 文件中添加以下方法：

```javascript
/**
 * 获取文件列表
 * @param {string} prefix 路径前缀
 * @param {Object} options 选项 {limit, offset, search}
 * @returns {Promise<Result<Array>>} 文件列表
 */
async list(prefix = '', options = {}) {
  await this.initialize()
  
  const { limit = 1000, offset = 0, search = '' } = options
  
  if (typeof prefix !== 'string') {
    return Result.fail('MIG.PATH.INVALID', '路径前缀必须是字符串')
  }
  
  try {
    // 策略1: 尝试使用 StorageManager
    if (this.storageManager) {
      try {
        const result = await this.storageManager.list(prefix, 'binfen', { limit, offset, search })
        if (result && result.success) {
          return Result.ok(result.files || [], '文件列表获取成功', { strategy: 'storageManager' })
        }
      } catch (error) {
        console.warn('[MigrationStorageFacade] StorageManager列表获取失败，尝试降级:', error.message)
      }
    }
    
    // 策略2: 降级到 BinfenCloudS3Storage
    if (this.binfenStorage) {
      try {
        const result = await this.binfenStorage.listObjects(prefix, { 
          maxKeys: limit, 
          marker: offset > 0 ? `${prefix}${offset}` : undefined 
        })
        if (result && result.success) {
          let files = result.objects || []
          
          // 如果有搜索条件，进行过滤
          if (search) {
            files = files.filter(file => 
              file.key && file.key.toLowerCase().includes(search.toLowerCase())
            )
          }
          
          return Result.ok(files, '通过BinfenCloudS3Storage获取列表成功', { strategy: 'binfenStorage' })
        }
      } catch (error) {
        console.warn('[MigrationStorageFacade] BinfenCloudS3Storage列表获取失败:', error.message)
      }
    }
    
    return Result.fail('MIG.STORAGE.STRATEGY_NOT_FOUND', '没有可用的存储策略获取文件列表')
  } catch (error) {
    return Result.fail('MIG.LIST.PERMISSION', `获取文件列表失败: ${error.message}`)
  }
}

/**
 * 批量上传文件
 * @param {Array<{file: File, key: string}>} uploads 上传任务列表
 * @param {Object} options 选项 {onProgress, concurrency}
 * @returns {Promise<Array<Result>>} 上传结果列表
 */
async batchUpload(uploads, options = {}) {
  if (!Array.isArray(uploads) || uploads.length === 0) {
    return []
  }
  
  const { onProgress, concurrency = 3 } = options
  const results = []
  
  // 分批处理，避免并发过多
  for (let i = 0; i < uploads.length; i += concurrency) {
    const batch = uploads.slice(i, i + concurrency)
    
    const batchPromises = batch.map(async ({ file, key }, batchIndex) => {
      try {
        const result = await tryWithRetry(
          () => this.upload(file, key),
          {
            retries: 2,
            baseDelay: 1000,
            retryOn: shouldRetryError
          }
        )
        
        // 更新进度
        if (onProgress) {
          const completed = i + batchIndex + 1
          const progress = Math.round((completed / uploads.length) * 100)
          onProgress(progress, `已上传 ${completed}/${uploads.length} 个文件`)
        }
        
        return result
      } catch (error) {
        return Result.fail('MIG.UPLOAD.FAIL', error.message)
      }
    })
    
    const batchResults = await Promise.all(batchPromises)
    results.push(...batchResults)
  }
  
  return results
}
```

### 1.2 扩展 ErrorMessageFormatter.js

在现有的 `ErrorMessageFormatter.js` 文件中添加新的错误码：

```javascript
// 在 ERROR_MESSAGES 对象中添加
const ADDITIONAL_ERROR_MESSAGES = {
  'MIG.AVATAR.UPLOAD_FAIL': '头像上传失败，请检查文件格式和大小',
  'MIG.AVATAR.TOO_LARGE': '头像文件过大，请选择小于5MB的图片',
  'MIG.IMPORT.BATCH_FAIL': '批量导入失败，部分文件可能已成功上传',
  'MIG.LIST.PERMISSION': '文件列表获取权限不足，请检查存储配置',
  'MIG.CONSISTENCY.CHECK_FAIL': '数据一致性检查失败，请稍后重试'
}

// 合并到现有的 ERROR_MESSAGES
Object.assign(ERROR_MESSAGES, ADDITIONAL_ERROR_MESSAGES)

// 添加头像专用的错误处理函数
export function formatAvatarError(error, context = '') {
  const formatted = formatErrorMessage(error)
  
  // 为头像上传提供特定的建议
  if (formatted.errorCode === 'MIG.UPLOAD.TOO_LARGE' || formatted.errorCode === 'MIG.AVATAR.TOO_LARGE') {
    formatted.suggestions = [
      '请选择小于5MB的图片文件',
      '建议使用JPG或PNG格式',
      '可以使用图片压缩工具减小文件大小'
    ]
  } else if (formatted.errorCode === 'MIG.UPLOAD.INVALID_FILE') {
    formatted.suggestions = [
      '请确保选择的是有效的图片文件',
      '支持的格式：JPG、PNG、WebP',
      '请检查文件是否损坏'
    ]
  }
  
  return formatted
}
```

## 📋 第二步：迁移头像上传功能

### 2.1 迁移 PetForm.vue

找到 `src/components/PetForm.vue` 文件，替换头像上传逻辑：

**改造前（第153-169行）：**
```javascript
const { data, error } = await supabase.storage
  .from('pet-media')
  .upload(fileName, avatarFile.value, {
    contentType: avatarFile.value.type,
    cacheControl: '3600',
    upsert: false
  })

if (error) {
  console.error('头像上传失败:', error)
  return null
}

const { data: { publicUrl } } = supabase.storage
  .from('pet-media')
  .getPublicUrl(fileName)

return publicUrl
```

**改造后：**
```javascript
// 在文件顶部添加导入
import { MigrationStorageFacade, tryWithRetry, shouldRetryError } from '@/services/migration/MigrationStorageFacade.js'
import { formatAvatarError } from '@/services/migration/ErrorMessageFormatter.js'

// 替换 uploadAvatar 函数
const uploadAvatar = async (userId) => {
  if (!avatarFile.value) return null
  
  try {
    const fileExt = avatarFile.value.name.split('.').pop()
    const fileName = `${userId}/avatars/${Date.now()}.${fileExt}`
    
    // 使用统一存储门面
    const migrationFacade = new MigrationStorageFacade()
    
    // 上传头像（带重试机制）
    const uploadResult = await tryWithRetry(
      () => migrationFacade.upload(avatarFile.value, fileName),
      {
        retries: 2,
        baseDelay: 1000,
        retryOn: shouldRetryError
      }
    )
    
    if (!uploadResult.success) {
      const errorReport = formatAvatarError(uploadResult, '头像上传')
      console.error('头像上传失败:', errorReport.logMessage)
      ElMessage.error(errorReport.userMessage)
      return null
    }
    
    // 获取访问URL
    const urlResult = await migrationFacade.getUrl(uploadResult.data.key)
    const avatarUrl = urlResult.success ? urlResult.data.url : null
    
    if (!avatarUrl) {
      ElMessage.error('获取头像访问链接失败')
      return null
    }
    
    return {
      url: avatarUrl,
      path: uploadResult.data.key,
      storage_type: uploadResult.meta?.strategy || 'binfen'
    }
  } catch (error) {
    const errorReport = formatAvatarError(error, '头像上传')
    console.error('头像上传异常:', errorReport.logMessage)
    ElMessage.error(errorReport.userMessage)
    return null
  }
}

// 更新提交表单逻辑，保存存储类型信息
const submitForm = async () => {
  // ... 现有验证逻辑 ...
  
  const avatarResult = await uploadAvatar(user.id)
  
  const petData = {
    ...form.value,
    user_id: user.id,
    avatar_url: avatarResult?.url || null,
    avatar_path: avatarResult?.path || null,
    storage_type: avatarResult?.storage_type || null
  }
  
  // ... 其余提交逻辑 ...
}
```

### 2.2 迁移 PetProfileView.vue

找到 `src/views/PetProfileView.vue` 文件，替换两个头像上传方法：

**在文件顶部添加导入：**
```javascript
import { MigrationStorageFacade, tryWithRetry, shouldRetryError } from '@/services/migration/MigrationStorageFacade.js'
import { formatAvatarError } from '@/services/migration/ErrorMessageFormatter.js'
```

**替换第一个头像上传方法（第834-847行）：**
```javascript
const uploadAvatarToStorage = async (file) => {
  try {
    const fileExt = file.name.split('.').pop()
    const filePath = `${pet.value.id}/avatar_${Date.now()}.${fileExt}`
    
    // 删除旧头像（如果存在）
    if (pet.value.avatar_path) {
      try {
        const migrationFacade = new MigrationStorageFacade()
        await migrationFacade.remove(pet.value.avatar_path)
      } catch (removeError) {
        console.warn('删除旧头像失败:', removeError.message)
      }
    }
    
    // 使用统一存储门面上传新头像
    const migrationFacade = new MigrationStorageFacade()
    
    const uploadResult = await tryWithRetry(
      () => migrationFacade.upload(file, filePath),
      {
        retries: 2,
        baseDelay: 1000,
        retryOn: shouldRetryError
      }
    )
    
    if (!uploadResult.success) {
      const errorReport = formatAvatarError(uploadResult, '头像上传')
      throw new Error(errorReport.userMessage)
    }
    
    // 获取访问URL
    const urlResult = await migrationFacade.getUrl(uploadResult.data.key)
    const avatarUrl = urlResult.success ? urlResult.data.url : null
    
    // 更新数据库
    const { error: updateError } = await supabase
      .from('pets')
      .update({ 
        avatar_url: avatarUrl,
        avatar_path: uploadResult.data.key,
        storage_type: uploadResult.meta?.strategy || 'binfen'
      })
      .eq('id', pet.value.id)
    
    if (updateError) throw updateError
    
    // 更新本地数据
    pet.value.avatar_url = avatarUrl
    pet.value.avatar_path = uploadResult.data.key
    pet.value.storage_type = uploadResult.meta?.strategy || 'binfen'
    
    // 通知其他组件更新
    window.dispatchEvent(new CustomEvent('petsUpdated'))
    
    ElMessage.success('头像上传成功!')
    showImageCropper.value = false
    selectedImageSrc.value = ''
    
  } catch (error) {
    const errorReport = formatAvatarError(error, '头像上传')
    console.error('头像上传失败:', errorReport.logMessage)
    ElMessage.error(errorReport.userMessage)
  }
}
```

**替换第二个头像上传方法（带进度回调，第896-913行）：**
```javascript
const uploadAvatarWithProgress = async (file, filePath, callbacks = {}) => {
  try {
    // 步骤1: 删除旧头像
    if (pet.value.avatar_path) {
      if (callbacks.onProgress) {
        callbacks.onProgress(20, '正在删除旧头像...', '清理存储空间')
      }
      
      try {
        const migrationFacade = new MigrationStorageFacade()
        await migrationFacade.remove(pet.value.avatar_path)
      } catch (removeError) {
        console.warn('删除旧头像失败:', removeError.message)
      }
    }
    
    // 步骤2: 上传新头像
    if (callbacks.onProgress) {
      callbacks.onProgress(40, '正在上传头像...', '传输文件数据')
    }
    
    const migrationFacade = new MigrationStorageFacade()
    
    const uploadResult = await tryWithRetry(
      () => migrationFacade.upload(file, filePath),
      {
        retries: 2,
        baseDelay: 1000,
        retryOn: shouldRetryError
      }
    )
    
    if (!uploadResult.success) {
      const errorReport = formatAvatarError(uploadResult, '头像上传')
      throw new Error(errorReport.userMessage)
    }
    
    // 步骤3: 获取公共URL
    if (callbacks.onProgress) {
      callbacks.onProgress(70, '正在生成访问链接...', '配置文件权限')
    }
    
    const urlResult = await migrationFacade.getUrl(uploadResult.data.key)
    const avatarUrl = urlResult.success ? urlResult.data.url : null
    
    // 步骤4: 更新数据库
    if (callbacks.onProgress) {
      callbacks.onProgress(90, '正在更新数据库...', '保存头像信息')
    }
    
    const { error: updateError } = await supabase
      .from('pets')
      .update({ 
        avatar_url: avatarUrl,
        avatar_path: uploadResult.data.key,
        storage_type: uploadResult.meta?.strategy || 'binfen'
      })
      .eq('id', pet.value.id)
    
    if (updateError) throw updateError
    
    // 步骤5: 更新本地数据
    pet.value.avatar_url = avatarUrl
    pet.value.avatar_path = uploadResult.data.key
    pet.value.storage_type = uploadResult.meta?.strategy || 'binfen'
    
    // 通知其他组件更新
    window.dispatchEvent(new CustomEvent('petsUpdated'))
    
    // 调用成功回调
    if (callbacks.onSuccess) {
      callbacks.onSuccess()
    } else {
      ElMessage.success('头像上传成功!')
    }
    
    // 关闭裁剪对话框
    showImageCropper.value = false
    selectedImageSrc.value = ''
    
  } catch (error) {
    const errorReport = formatAvatarError(error, '头像上传')
    console.error('头像上传失败:', errorReport.logMessage)
    
    if (callbacks.onError) {
      callbacks.onError(errorReport.userMessage)
    } else {
      ElMessage.error(errorReport.userMessage)
    }
  }
}
```

## 📋 第三步：迁移花费记录导入功能

### 3.1 迁移 ExpenseImportDialog.vue

找到 `src/components/import/ExpenseImportDialog.vue` 文件，替换图片上传逻辑：

**在文件顶部添加导入：**
```javascript
import { MigrationStorageFacade, tryWithRetry, shouldRetryError } from '@/services/migration/MigrationStorageFacade.js'
import { createErrorReport } from '@/services/migration/ErrorMessageFormatter.js'
```

**替换 uploadImageToSupabase 函数（第661-692行）：**
```javascript
// 上传单张图片到统一存储
const uploadImageToStorage = async (imageBlob, imageName, userId) => {
  try {
    const fileExt = imageName.split('.').pop()
    const fileName = `${userId}/expense-images/${Date.now()}_${Math.random().toString(36).substr(2, 9)}.${fileExt}`
    
    // 使用统一存储门面
    const migrationFacade = new MigrationStorageFacade()
    
    // 上传图片（带重试机制）
    const uploadResult = await tryWithRetry(
      () => migrationFacade.upload(imageBlob, fileName),
      {
        retries: 2,
        baseDelay: 1000,
        retryOn: shouldRetryError
      }
    )
    
    if (!uploadResult.success) {
      const errorReport = createErrorReport(uploadResult, `图片上传: ${imageName}`)
      throw new Error(errorReport.userMessage)
    }
    
    // 获取访问URL
    const urlResult = await migrationFacade.getUrl(uploadResult.data.key)
    const imageUrl = urlResult.success ? urlResult.data.url : null
    
    return {
      url: imageUrl,
      path: uploadResult.data.key,
      storage_type: uploadResult.meta?.strategy || 'binfen'
    }
  } catch (error) {
    const errorReport = createErrorReport(error, `图片上传: ${imageName}`)
    console.error('图片上传失败:', errorReport.logMessage)
    throw new Error(errorReport.userMessage)
  }
}
```

**更新调用此函数的地方，保存存储类型信息：**
```javascript
// 在处理图片上传的地方，更新数据结构
const imageResult = await uploadImageToStorage(imageBlob, imageName, userId)

// 保存到数据库时包含存储类型
const expenseData = {
  // ... 其他字段 ...
  image_url: imageResult.url,
  image_path: imageResult.path,
  storage_type: imageResult.storage_type
}
```

## 📋 继续实施指南

由于内容较多，请查看完整的实施指南文档。接下来的步骤包括：

4. **迁移数据一致性检查功能**
5. **迁移回滚管理功能**  
6. **清理存储管理器回退逻辑**
7. **全面测试和验证**

每个步骤都有详细的代码示例和测试方案。
