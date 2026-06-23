# 数据迁移统一接口

本目录包含数据迁移的统一接口实现，旨在为相册迁移、文档迁移、花费记录图片迁移等模块提供一致的存储操作接口。

## 文件结构

```
src/services/migration/
├── ConfigReader.js              # 统一配置读取器
├── MigrationStorageFacade.js    # 存储操作门面
├── example-usage.js             # 使用示例
├── README.md                    # 说明文档
└── __tests__/                   # 单元测试
    ├── ConfigReader.test.js
    └── MigrationStorageFacade.test.js
```

## 核心组件

### 1. ConfigReader - 配置读取器

统一读取和校验缤纷云S3配置，支持从 globalSettings 和环境变量读取。

**主要功能：**
- `getBinfenS3Config()` - 获取S3配置
- `isBinfenConfigured()` - 检查配置完整性
- `testBinfenConnection()` - 测试连接
- `getStrategyInfo(storageManager)` - 获取存储策略信息
- `createBinfenStorage()` - 创建存储实例

**配置优先级：**
1. globalSettings.storage.binfenS3
2. 环境变量（VITE_BINFEN_S3_*）
3. 空配置

### 2. MigrationStorageFacade - 存储操作门面

提供统一的存储操作接口，支持多策略降级。

**主要功能：**
- `upload(fileOrBlob, key)` - 文件上传
- `getUrl(key)` - 获取访问URL
- `exists(key)` - 检查文件存在性
- `download(key)` - 文件下载
- `remove(key)` - 文件删除

**降级策略：**
1. 优先使用 StorageManager('binfen')
2. 降级到 BinfenCloudS3Storage
3. 最后降级到 S3Client 直连

**统一返回结构：**
```javascript
Result<T> = {
  success: boolean,
  data: T,
  errorCode?: string,
  message: string,
  meta?: any  // 调试信息
}
```

### 3. 重试机制

提供轻量级重试功能，支持指数退避和抖动。

**主要功能：**
- `tryWithRetry(operation, options)` - 重试执行
- `shouldRetryError(error)` - 判断是否应该重试

## 错误码体系

| 错误码 | 说明 |
|--------|------|
| `MIG.CONFIG.MISSING` | 配置缺失 |
| `MIG.CONFIG.INVALID` | 配置无效 |
| `MIG.STORAGE.STRATEGY_NOT_FOUND` | 存储策略未找到 |
| `MIG.PATH.INVALID` | 路径非法 |
| `MIG.PATH.TOO_LONG` | 路径过长 |
| `MIG.UPLOAD.FAIL` | 上传失败 |
| `MIG.UPLOAD.TOO_LARGE` | 文件过大 |
| `MIG.UPLOAD.UNAUTHORIZED` | 上传权限不足 |
| `MIG.READ.NOT_FOUND` | 文件不存在 |
| `MIG.READ.PERMISSION` | 读取权限不足 |
| `MIG.NETWORK.TEMP` | 网络临时错误 |
| `MIG.S3.RATE_LIMIT` | S3限流 |

## 使用示例

### 基础使用

```javascript
import { 
  getBinfenS3Config, 
  isBinfenConfigured, 
  testBinfenConnection 
} from '@/services/migration/ConfigReader.js'

import { 
  MigrationStorageFacade, 
  tryWithRetry, 
  shouldRetryError 
} from '@/services/migration/MigrationStorageFacade.js'

// 1. 检查配置
if (!isBinfenConfigured()) {
  console.error('缤纷云S3配置不完整')
  return
}

// 2. 测试连接
const connectionResult = await testBinfenConnection()
if (!connectionResult.success) {
  console.error('连接测试失败:', connectionResult.message)
  return
}

// 3. 创建存储门面
const facade = new MigrationStorageFacade({ storageManager })

// 4. 上传文件
const uploadResult = await facade.upload(file, 'path/to/file.jpg')
if (uploadResult.success) {
  console.log('上传成功:', uploadResult.data.key)
  
  // 5. 获取URL
  const urlResult = await facade.getUrl(uploadResult.data.key)
  if (urlResult.success) {
    console.log('文件URL:', urlResult.data.url)
  }
}
```

### 带重试的上传

```javascript
const uploadWithRetry = async (file, key) => {
  return await tryWithRetry(
    () => facade.upload(file, key),
    {
      retries: 2,
      baseDelay: 1000,
      retryOn: shouldRetryError
    }
  )
}
```

### 批量处理

```javascript
const results = []
for (const file of files) {
  const key = generateFilePath({ userEmail, petName, category: 'photos', fileName: file.name })
  
  try {
    const result = await facade.upload(file, key)
    if (result.success) {
      results.push({ file: file.name, key: result.data.key, success: true })
    } else {
      results.push({ 
        file: file.name, 
        success: false, 
        error: `[${result.errorCode}] ${result.message}` 
      })
    }
  } catch (error) {
    results.push({ file: file.name, success: false, error: error.message })
  }
}
```

## 测试

运行单元测试：

```bash
npm run test src/services/migration/__tests__/
```

测试覆盖：
- 配置读取和验证
- 连接测试
- 文件上传/下载/删除
- 错误处理
- 重试机制
- 降级策略

## 集成到现有模块

### 相册迁移（PhotoMigrationManager）

```javascript
// 替换前
const result = await binfenS3Client.uploadFile(bucket, key, file)

// 替换后
const result = await facade.upload(file, key)
if (result.success) {
  const urlResult = await facade.getUrl(result.data.key)
  // 处理结果...
}
```

### 文档迁移（DocumentMigrationManager2）

```javascript
// 替换前
const result = await binfenStorage.uploadFile(key, file)

// 替换后
const result = await facade.upload(file, key)
```

### 花费记录图片迁移（ExpenseImageMigrationManager）

```javascript
// 在服务层替换上传调用
const result = await facade.upload(file, key)
if (!result.success) {
  onLog?.(`[${result.errorCode}] ${result.message}`, 'error')
  continue
}
```

## 环境变量配置

可以通过环境变量配置缤纷云S3：

```env
VITE_BINFEN_S3_ACCESS_KEY_ID=your_access_key
VITE_BINFEN_S3_SECRET_ACCESS_KEY=your_secret_key
VITE_BINFEN_S3_ENDPOINT=https://your.endpoint.com
VITE_BINFEN_S3_BUCKET=your-bucket
VITE_BINFEN_S3_REGION=us-east-1
```

## 回退机制

如需回退到原实现，可以通过环境变量控制：

```env
VITE_MIG_FACADE_ENABLED=false
```

## 注意事项

1. **最小改动原则**：不改变现有业务逻辑、UI界面、数据库结构
2. **薄适配层**：仅包装现有实现，不重写核心逻辑
3. **渐进式迁移**：支持单模块试点，逐步推广
4. **错误处理**：统一错误码和消息格式
5. **性能考虑**：支持重试和降级，避免单点故障

## 下一步计划

1. **第二阶段**：选择一个模块进行试点改造
2. **第三阶段**：推广到其余模块
3. **第四阶段**：优化增强（性能监控、缓存机制等）
