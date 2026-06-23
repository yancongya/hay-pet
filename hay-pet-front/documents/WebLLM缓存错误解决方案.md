# WebLLM缓存错误解决方案

## 🚨 问题描述

用户在下载WebLLM模型时遇到以下错误：
```
WebLLM服务初始化失败: UnknownError: Failed to execute 'add' on 'Cache': Unexpected internal error.
模型下载失败: UnknownError: Failed to execute 'add' on 'Cache': Unexpected internal error.
```

## 🔍 错误原因分析

这个错误通常由以下原因引起：

### 1. **存储空间不足**
- 浏览器存储配额已满
- 磁盘空间不足
- 模型文件较大（通常2-8GB）需要足够空间

### 2. **缓存状态异常**
- 之前的下载被中断，留下损坏的缓存
- Cache API状态不一致
- IndexedDB数据库损坏

### 3. **浏览器限制**
- 浏览器安全策略限制
- Cache API权限问题
- 网络连接不稳定导致文件损坏

### 4. **并发访问冲突**
- 多个标签页同时访问WebLLM
- Service Worker状态冲突

## 🛠️ 解决方案

### 自动修复机制

我已经在代码中添加了自动修复机制：

#### 1. **存储空间检查**
```javascript
// 在模型下载前检查存储空间
await this.checkStorageSpace();
```

#### 2. **自动重试机制**
```javascript
try {
  this.engine = await webllm.CreateMLCEngine(modelConfig.model_id, { initProgressCallback });
} catch (error) {
  if (error.message.includes('Cache')) {
    // 清理相关缓存后重试
    await this.clearModelCache();
    this.engine = await webllm.CreateMLCEngine(modelConfig.model_id, { initProgressCallback });
  }
}
```

#### 3. **智能缓存清理**
- 自动清理WebLLM相关的Cache Storage
- 清理损坏的IndexedDB数据库
- 清理旧的缓存释放空间

### 手动解决方案

在设置页面新增了三个缓存管理按钮：

#### 1. **🔄 清理WebLLM缓存**
- 清理WebLLM特定的缓存数据
- 不影响其他应用数据
- 推荐首选解决方案

#### 2. **🔧 存储诊断**
- 检查浏览器兼容性
- 分析存储使用情况
- 提供具体的解决建议
- 显示详细的诊断报告

#### 3. **🗑️ 清理全部**
- 删除所有WebLLM相关数据
- 最彻底的解决方案
- 需要重新下载所有内容

## 📋 故障排除步骤

### 步骤1：存储诊断
1. 打开设置页面
2. 找到"AI分析设置" → "存储管理"
3. 点击"存储诊断"按钮
4. 查看诊断报告

### 步骤2：根据诊断结果处理

#### 如果显示"存储空间不足"：
- 清理浏览器缓存
- 释放磁盘空间
- 或选择更小的模型

#### 如果显示"浏览器不兼容"：
- 使用Chrome、Edge等支持WebGPU的浏览器
- 确保浏览器版本较新

#### 如果显示"缓存错误"：
- 点击"清理WebLLM缓存"
- 等待清理完成后重试下载

### 步骤3：重新下载模型
1. 清理缓存后
2. 选择合适的模型
3. 重新开始下载

## 🎯 预防措施

### 1. **选择合适的模型**
根据设备性能和存储空间选择：
- **轻量级**: Qwen2.5-0.5B (~500MB)
- **平衡型**: Qwen2.5-1.5B (~1.5GB)
- **高性能**: Qwen2.5-3B (~3GB)

### 2. **确保足够存储空间**
- 至少保留3-5GB可用空间
- 定期清理浏览器缓存

### 3. **使用兼容浏览器**
- Chrome 113+
- Edge 113+
- 确保启用WebGPU

### 4. **稳定网络环境**
- 使用稳定的网络连接
- 避免在下载过程中切换网络

## 🔧 技术实现细节

### 存储空间检查
```javascript
async checkStorageSpace() {
  const estimate = await navigator.storage.estimate();
  const availableMB = Math.round(((estimate.quota || 0) - (estimate.usage || 0)) / 1024 / 1024);
  
  if (availableMB < 2048) { // 需要至少2GB
    await this.clearOldCaches(); // 尝试清理
    // 重新检查...
  }
}
```

### 缓存清理
```javascript
async clearModelCache() {
  // 1. 清理Cache Storage
  const cacheNames = await caches.keys();
  for (const cacheName of cacheNames) {
    if (cacheName.includes('webllm') || cacheName.includes('mlc')) {
      await caches.delete(cacheName);
    }
  }
  
  // 2. 清理IndexedDB
  const databases = await indexedDB.databases();
  for (const db of databases) {
    if (db.name && db.name.includes('webllm')) {
      await indexedDB.deleteDatabase(db.name);
    }
  }
}
```

## ✅ 验证解决方案

### 测试步骤
1. 触发缓存错误（如果可能）
2. 运行存储诊断
3. 执行相应的清理操作
4. 重新尝试下载模型
5. 验证下载成功

### 成功指标
- 模型下载进度正常显示
- 没有Cache相关错误
- 存储信息正确更新
- AI功能正常工作

## 📞 如果问题仍然存在

如果按照以上步骤仍无法解决问题，可能需要：

1. **完全重置浏览器**
   - 清除所有浏览器数据
   - 重新启动浏览器

2. **检查系统级问题**
   - 磁盘空间是否充足
   - 系统权限是否正确
   - 防火墙/安全软件是否阻止

3. **尝试其他浏览器**
   - 使用不同的浏览器测试
   - 确认是否为浏览器特定问题

通过这些改进，WebLLM的缓存错误问题应该能够得到有效解决，为用户提供更稳定的AI模型下载体验。
