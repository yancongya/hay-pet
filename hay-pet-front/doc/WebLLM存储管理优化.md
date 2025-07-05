# WebLLM存储管理优化

## 🔧 问题修复

### 原始问题
本地模式下的存储管理数据不准确，只对新下载模型才正确获取，已经下载的模型没有正确读取。

### 问题原因
原来的 `getStorageUsage()` 方法使用 `navigator.storage.estimate()` 获取的是**整个浏览器**的存储使用情况，而不是WebLLM特定的存储。

## 🚀 优化方案

### 1. 新增WebLLM特定存储检测

```javascript
// 新增方法：获取WebLLM特定的存储使用情况
static async getWebLLMSpecificUsage() {
  // 1. 检查已下载的模型
  for (const [modelKey, modelConfig] of Object.entries(WEBLLM_MODELS)) {
    const hasCache = await webllm.hasModelInCache(modelConfig.model_id);
    // 记录模型缓存状态和大小
  }
  
  // 2. 检查IndexedDB中的WebLLM相关数据库
  const databases = await indexedDB.databases();
  // 查找包含 'webllm', 'mlc', 'tvmjs' 的数据库
  
  // 3. 检查Cache Storage中的WebLLM相关缓存
  const cacheNames = await caches.keys();
  // 查找WebLLM相关缓存
}
```

### 2. 精确的存储大小估算

#### IndexedDB大小估算
```javascript
static async estimateIndexedDBSize(dbName) {
  // 打开数据库，遍历所有对象存储
  // 序列化数据并计算实际大小
  const jsonStr = JSON.stringify(data);
  totalSize += new Blob([jsonStr]).size;
}
```

#### Cache Storage大小估算
```javascript
static async estimateCacheSize(cacheName) {
  // 遍历缓存中的所有请求
  // 获取响应并计算blob大小
  const blob = await response.blob();
  totalSize += blob.size;
}
```

### 3. 增强的UI显示

#### 设置页面改进
- **总存储信息**：显示浏览器总存储使用情况
- **WebLLM特定信息**：显示WebLLM实际使用的存储
- **模型统计**：显示已缓存模型数量
- **实时刷新**：带加载状态的刷新功能

```vue
<!-- 总存储信息 -->
<div class="storage-stats">
  <span class="storage-text">总已用: {{ storageInfo.usedMB }}MB</span>
  <span class="storage-text">总可用: {{ storageInfo.availableMB }}MB</span>
  <span class="storage-text">使用率: {{ storageInfo.usagePercent }}%</span>
</div>

<!-- WebLLM特定存储信息 -->
<div v-if="storageInfo.webllmUsedMB > 0" class="webllm-storage-stats">
  <span class="storage-text webllm-text">WebLLM已用: {{ storageInfo.webllmUsedMB }}MB</span>
  <span class="storage-text webllm-text">已下载模型: {{ cachedModelsCount }}个</span>
</div>
```

## 📊 返回数据结构

### 新的存储信息结构
```javascript
{
  // 总存储信息
  used: 总使用字节数,
  quota: 总配额字节数,
  usedMB: 总使用MB,
  quotaMB: 总配额MB,
  availableMB: 可用MB,
  usagePercent: 使用百分比,
  
  // WebLLM特定存储信息
  webllmUsed: WebLLM使用字节数,
  webllmUsedMB: WebLLM使用MB,
  webllmModels: [
    {
      key: '模型键名',
      id: '模型ID',
      size: '模型大小字符串',
      sizeBytes: 模型大小字节数,
      cached: 是否已缓存
    }
  ],
  webllmDatabases: [
    {
      name: '数据库名称',
      type: 'IndexedDB' | 'Cache Storage',
      estimatedSize: 估算大小字节数
    }
  ]
}
```

## 🗂️ WebLLM存储位置

根据官方文档，WebLLM模型存储在：

### 1. IndexedDB数据库
- **位置**: 浏览器的IndexedDB存储
- **数据库名称**: 包含 `webllm`、`mlc`、`tvmjs` 等关键词
- **存储内容**: 模型权重文件、配置文件、元数据
- **大小**: 2-8GB（取决于模型大小）

### 2. Cache Storage
- **位置**: 浏览器的缓存存储
- **缓存名称**: 包含 `webllm`、`mlc`、`tvmjs` 等关键词
- **存储内容**: 模型文件的缓存副本
- **大小**: 几百MB到几GB

### 3. LocalStorage
- **位置**: 浏览器的本地存储
- **键名**: 包含 `webllm`、`mlc`、`tvmjs` 等关键词
- **存储内容**: 配置信息、状态数据
- **大小**: 几KB到几MB

## 🔍 测试验证

### 测试页面更新
`test-cache-management.html` 已更新，现在显示：
- 总存储使用情况
- WebLLM特定存储使用情况
- 已缓存模型列表和状态
- 数据库详细信息

### 使用方法
1. 打开测试页面
2. 点击"检查存储使用情况"
3. 查看详细的存储分析报告

## ✅ 优化效果

1. **准确性提升**: 现在能正确识别已下载的模型
2. **详细信息**: 提供WebLLM特定的存储使用情况
3. **实时更新**: 支持实时刷新存储信息
4. **用户体验**: 更清晰的UI显示和加载状态

## 🚨 注意事项

1. **性能考虑**: 存储大小估算可能需要一些时间，特别是对于大型数据库
2. **权限限制**: 某些浏览器可能限制对IndexedDB的访问
3. **估算精度**: 大小估算是近似值，实际大小可能有差异
4. **超时处理**: 添加了5秒超时机制防止长时间等待

通过这些优化，WebLLM本地模式下的存储管理现在能够准确反映实际的存储使用情况，为用户提供更好的存储管理体验。
