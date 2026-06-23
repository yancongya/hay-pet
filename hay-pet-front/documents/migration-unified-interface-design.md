# 数据迁移统一接口设计方案

## 背景与目标

当前系统包含三个数据迁移模块：
- 相册迁移（PhotoMigrationManager）
- 文档迁移（DocumentMigrationManager2）
- 花费记录图片迁移（ExpenseImageMigrationManager）

每个模块都有各自的缤纷云S3配置读取、上传、URL生成逻辑，存在重复代码和不一致的错误处理。

**目标**：在不影响现有功能的前提下，通过极薄的适配层统一存储操作接口，减少重复代码，提升一致性。

## 设计原则

- **最小改动**：不改变现有业务逻辑、UI界面、数据库结构
- **薄适配层**：仅包装现有实现，不重写核心逻辑
- **渐进式**：支持单模块试点，逐步推广
- **可回退**：保留快速回退到原实现的能力

## 统一接口设计

### 1. 配置读取器（ConfigReader）

**文件位置**：`services/migration/ConfigReader.js`

**核心方法**：
```javascript
// 统一读取缤纷云S3配置
getBinfenS3Config(): {accessKeyId, secretAccessKey, endpoint, bucket}

// 快速判断配置完整性
isBinfenConfigured(): boolean

// 测试连接（复用现有逻辑）
testBinfenConnection(): Promise<{success: boolean, message: string}>

// 获取存储策略信息
getStrategyInfo(): {available: string[], default: string}
```

**配置读取优先级**：
1. globalSettings.storage.binfenS3
2. 环境变量（VITE_BINFEN_S3_*）
3. 返回空配置

### 2. 存储操作门面（MigrationStorageFacade）

**文件位置**：`services/migration/MigrationStorageFacade.js`

**统一返回结构**：
```javascript
Result<T> = {
  success: boolean,
  data: T,
  errorCode?: string,
  message: string,
  meta?: any  // 调试信息
}
```

**核心方法**：
```javascript
// 文件上传
upload(fileOrBlob, keyOrPath): Promise<Result<{key: string, url?: string}>>

// 获取访问URL
getUrl(keyOrPath): Promise<Result<{url: string}>>

// 检查文件是否存在
exists(keyOrPath): Promise<Result<{exists: boolean}>>

// 文件下载
download(keyOrPath): Promise<Result<{blob: Blob}>>

// 文件删除（可选）
remove(keyOrPath): Promise<Result<{removed: boolean}>>
```

**内部实现策略**：
- 优先使用 StorageManager('binfen')
- 失败时降级到 BinfenS3Client 直连
- 支持幂等性检查（exists + 校验）

### 3. 辅助工具（可选）

**路径处理**：
```javascript
// 文件名安全化（复用现有规则）
sanitizeFileName(name): string

// 统一对象键生成
buildObjectKey({userEmail, petName, category, fileName}): string
```

**重试封装**：
```javascript
// 轻量重试机制
tryWithRetry(operation, options): Promise<Result<T>>
// options: {retries: 2, baseDelay: 500, backoff: 2, jitter: true}
```

## 错误分类与编码

### 错误码体系
- `MIG.CONFIG.MISSING` - 配置缺失
- `MIG.CONFIG.INVALID` - 配置无效
- `MIG.STORAGE.STRATEGY_NOT_FOUND` - 存储策略未找到
- `MIG.PATH.INVALID` - 路径非法
- `MIG.PATH.TOO_LONG` - 路径过长
- `MIG.UPLOAD.FAIL` - 上传失败
- `MIG.UPLOAD.TOO_LARGE` - 文件过大
- `MIG.UPLOAD.UNAUTHORIZED` - 上传权限不足
- `MIG.READ.NOT_FOUND` - 文件不存在
- `MIG.READ.PERMISSION` - 读取权限不足
- `MIG.READ.CORRUPTED` - 文件损坏
- `MIG.NETWORK.TEMP` - 网络临时错误
- `MIG.S3.RATE_LIMIT` - S3限流

### 错误处理策略
- **配置类错误**：不重试，引导用户修复配置
- **网络类错误**：自动重试（指数退避）
- **权限类错误**：不重试，记录详细信息
- **文件类错误**：跳过单个文件，继续处理其他

## 现有模块对接方案

### 相册迁移（PhotoMigrationManager）
**当前实现**：直接调用 BinfenS3Client
**替换点**：
- 上传操作：`BinfenS3Client.uploadFile()` → `MigrationStorageFacade.upload()`
- URL生成：`BinfenS3Client.getUrl()` → `MigrationStorageFacade.getUrl()`

### 文档迁移（DocumentMigrationManager2）
**当前实现**：使用 BinfenCloudS3Storage
**替换点**：
- 上传操作：`BinfenCloudS3Storage.uploadFile()` → `MigrationStorageFacade.upload()`
- URL生成：`BinfenCloudS3Storage.getFileUrl()` → `MigrationStorageFacade.getUrl()`

### 花费记录图片迁移（ExpenseImageMigrationManager）
**当前实现**：通过 ExpenseImageMigrationService
**替换点**：
- Service层的上传与URL获取调用改为使用 MigrationStorageFacade
- 保留现有的 onLog/onStatsUpdate 机制

## 实施计划

### 第一阶段：基础设施搭建
1. 创建 `ConfigReader.js` - 统一配置读取
2. 创建 `MigrationStorageFacade.js` - 存储操作门面
3. 编写单元测试验证基础功能

### 第二阶段：单模块试点
1. 选择一个模块进行试点改造（建议：花费记录图片迁移）
2. 替换2-3个关键调用点
3. 功能回归测试，确保与原有行为一致

### 第三阶段：全面推广
1. 将统一接口推广到其余两个模块
2. 统一错误提示格式
3. 完善文档和使用示例

### 第四阶段：优化增强
1. 添加性能监控和统计
2. 完善重试和降级策略
3. 考虑添加缓存机制

## 风险控制

### 回退方案
- 在 MigrationStorageFacade 中保留"旁路开关"
- 通过环境变量快速切回原实现
- 保持原有代码结构，便于快速恢复

### 测试策略
- 小样本测试（3-5条记录）
- 对比测试（新旧实现结果对比）
- 错误场景测试（网络异常、配置错误等）

### 监控指标
- 成功率对比（新旧实现）
- 响应时间对比
- 错误分布统计

## 预期收益

### 短期收益
- 减少重复代码（配置读取、错误处理）
- 统一错误提示格式
- 降低维护成本

### 长期收益
- 便于接入新的存储服务
- 统一的性能优化入口
- 更好的错误监控和分析

## 技术债务清理

通过统一接口，可以逐步清理以下技术债务：
- 各模块中重复的配置读取逻辑
- 不一致的错误处理方式
- 分散的重试机制
- 不统一的日志格式

## 总结

本方案通过引入极薄的适配层，在不影响现有功能的前提下，统一了三个迁移模块的存储操作接口。采用渐进式实施策略，风险可控，收益明确。

实施完成后，将显著提升代码的一致性和可维护性，为后续的功能扩展和优化奠定良好基础。


---

## 接口示例（伪代码/骨架）

以下示例只展示接口外观与典型调用点，真正实现时直接复用现有 StorageManager、BinfenS3Client、BinfenCloudS3Storage，不改变现有业务流程。

### services/migration/ConfigReader.js
```javascript
// 统一读取 & 校验缤纷云S3配置
export function getBinfenS3Config() {
  // 1) 优先 globalSettings.storage.binfenS3
  // 2) 其次环境变量 VITE_BINFEN_S3_*
  // 3) 若仍缺失，返回空对象
}

export function isBinfenConfigured() {
  const c = getBinfenS3Config()
  return !!(c.accessKeyId && c.secretAccessKey && c.endpoint && c.bucket)
}

export async function testBinfenConnection() {
  // 复用 BinfenS3Client/BinfenCloudS3Storage 的 testConnection
  // return { success, message }
}

export function getStrategyInfo(storageManager) {
  return {
    available: storageManager?.getAvailableStrategies?.() || [],
    default: storageManager?.getDefaultStrategy?.() || 'supabase'
  }
}
```

### services/migration/MigrationStorageFacade.js
```javascript
export class MigrationStorageFacade {
  constructor({ storageManager, s3Client }) {
    this.sm = storageManager
    this.s3 = s3Client // BinfenS3Client 实例或延迟创建工厂
  }

  static ok(data, message = 'ok', meta) { return { success: true, data, message, meta } }
  static fail(code, message, meta) { return { success: false, data: null, errorCode: code, message, meta } }

  async upload(fileOrBlob, key) {
    // 1) 优先走 StorageManager('binfen')
    // 2) 失败降级到 s3Client 直传
    // 3) 返回统一结果结构 Result<{key, url?}>
  }

  async getUrl(key) {
    // StorageManager.getUrl → 失败降级为手动拼 URL
  }

  async exists(key) { /* 统一存在性检查，可选 */ }
  async download(key) { /* 统一下载接口，可选 */ }
  async remove(key) { /* 统一删除接口，可选 */ }
}

// 轻量通用重试
export async function tryWithRetry(op, { retries = 2, baseDelay = 500, backoff = 2, jitter = true, retryOn } = {}) {
  let attempt = 0, lastErr
  while (attempt <= retries) {
    try { return await op() } catch (e) {
      lastErr = e
      const transient = !retryOn || retryOn(e)
      if (!transient || attempt === retries) throw e
      const delay = baseDelay * Math.pow(backoff, attempt) * (jitter ? (0.8 + Math.random() * 0.4) : 1)
      await new Promise(r => setTimeout(r, delay))
      attempt++
    }
  }
  throw lastErr
}
```

### 调用示例：PhotoMigrationManager（节选）
```javascript
import { MigrationStorageFacade } from '@/services/migration/MigrationStorageFacade'
import { getBinfenS3Config } from '@/services/migration/ConfigReader'

// 初始化（建议在 onMounted/服务初始化处完成，一处复用）
const facade = new MigrationStorageFacade({ storageManager, s3Client /* 可传工厂 */ })

// 生成对象键（仍沿用现有 UserFolderManager 规则）
const key = userFolderManager.generateFilePath({ userEmail, petName, category: 'photos', fileName })

// 上传
const res = await facade.upload(file, key)
if (!res.success) {
  addLog(`[${res.errorCode}] ${res.message}`, 'error')
} else {
  const { key } = res.data
  const urlRes = await facade.getUrl(key)
  if (urlRes.success) newUrl = urlRes.data.url
}
```

### 调用示例：DocumentMigrationManager2（节选）
```javascript
const key = userFolderManager.generateFilePath({ userEmail, petName, category: 'documents', fileName })
const res = await facade.upload(blob, key)
if (!res.success) {
  addLog(`[${res.errorCode}] ${res.message}`, 'error')
} else {
  const url = (await facade.getUrl(res.data.key)).data?.url
  // 后续按原逻辑更新数据库
}
```

### 调用示例：ExpenseImageMigrationService（节选）
```javascript
for (const item of batch) {
  const key = userFolderManager.generateFilePath({ userEmail, petName, category: 'expenses', fileName: item.name })
  const up = await facade.upload(item.file, key)
  if (!up.success) {
    onLog?.(`[${up.errorCode}] ${up.message}`, 'error')
    continue
  }
  const urlRes = await facade.getUrl(up.data.key)
  if (urlRes.success) {
    await updateDbWithNewUrl(recordId, urlRes.data.url, up.data.key)
  }
}
```

---

## 统一测试计划（可直接执行）

### A. 预检（Preflight）
1. 调用 `isBinfenConfigured()` 应为 true；否则修复设置页配置
2. 调用 `testBinfenConnection()`，应返回 success=true
3. `getStrategyInfo(storageManager)` 中 available 包含 'binfen'，default 可为 'binfen' 或其他（记录以便诊断）

### B. 单元测试（Mock StorageManager/S3Client）
- upload 成功/失败/重试超限/降级成功
- getUrl 走 Manager/降级手动拼成功
- exists 返回 true/false
- tryWithRetry 针对 429/5xx 有效，非瞬时错误不重试

### C. 集成冒烟（每模块 3-5 条样本）
- 相册：上传小图片、获取 URL、落库验证
- 文档：上传文本/图片、获取 URL、落库
- 花费：批量 3 条，含 1 条刻意失败（文件名非法或断网），观察日志与继续执行

### D. 回退/开关
- 环境变量 `VITE_MIG_FACADE_ENABLED=true|false`（建议）
- 当 false 时，组件/服务走原有路径；true 时优先走 Facade

### E. 验收标准
- 三模块成功率与旧实现一致或更高
- 错误提示包含 `[errorCode] message`，便于快速定位
- 控制台与面板日志无新增未处理异常

---

## 统一错误消息建议（UI 展示）

- 失败提示文案：`[${errorCode}] ${message}`，同时在详情处展示 meta（endpoint、bucket、重试次数）
- 常见提示映射：
  - MIG.CONFIG.MISSING → “请前往设置页补全缤纷云S3配置（AccessKey/Secret/Endpoint/Bucket）”
  - MIG.STORAGE.STRATEGY_NOT_FOUND → “未注册缤纷云存储策略，请检查 StorageManager 初始化”
  - MIG.UPLOAD.TOO_LARGE → “文件超过允许大小，请压缩或调整策略后重试”

---

## 推广顺序建议（1~2 天内可完成）
1) 新增 `ConfigReader` 与 `MigrationStorageFacade` 两个文件（含最小实现与测试）
2) 先在“花费记录图片迁移”接入 Facade（2-3 处调用替换）
3) 验收后推广到相册与文档模块
4) 开启 `VITE_MIG_FACADE_ENABLED` 默认 true，保留回退
