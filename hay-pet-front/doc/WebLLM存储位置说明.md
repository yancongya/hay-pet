# WebLLM模型存储位置说明

## 🗂️ WebLLM缓存存储位置

**重要说明**: 即使在本地环境中，WebLLM仍然运行在浏览器中，使用浏览器的存储API，而不是直接访问本地文件系统。

WebLLM模型文件存储在浏览器的本地存储中，具体位置如下：

### 1. **IndexedDB数据库**
- **位置**: 浏览器的IndexedDB存储
- **数据库名称**: 通常包含 `webllm`、`mlc`、`tvmjs` 等关键词
- **存储内容**: 模型权重文件、配置文件、元数据
- **大小**: 2-8GB（取决于模型大小）

### 2. **Cache Storage**
- **位置**: 浏览器的缓存存储
- **缓存名称**: 包含 `webllm`、`mlc`、`tvmjs` 等关键词
- **存储内容**: 模型文件的缓存副本
- **大小**: 几百MB到几GB

### 3. **LocalStorage**
- **位置**: 浏览器的本地存储
- **键名**: 包含 `webllm`、`mlc`、`tvmjs` 等关键词
- **存储内容**: 配置信息、状态数据
- **大小**: 几KB到几MB

## 📍 具体存储路径

### Windows系统
```
Chrome: 
C:\Users\[用户名]\AppData\Local\Google\Chrome\User Data\Default\IndexedDB\
C:\Users\[用户名]\AppData\Local\Google\Chrome\User Data\Default\Cache\

Edge:
C:\Users\[用户名]\AppData\Local\Microsoft\Edge\User Data\Default\IndexedDB\
C:\Users\[用户名]\AppData\Local\Microsoft\Edge\User Data\Default\Cache\

Firefox:
C:\Users\[用户名]\AppData\Roaming\Mozilla\Firefox\Profiles\[配置文件]\storage\default\
```

### macOS系统
```
Chrome:
~/Library/Application Support/Google/Chrome/Default/IndexedDB/
~/Library/Application Support/Google/Chrome/Default/Cache/

Safari:
~/Library/Safari/Databases/
~/Library/Caches/com.apple.Safari/

Firefox:
~/Library/Application Support/Firefox/Profiles/[配置文件]/storage/default/
```

### Linux系统
```
Chrome:
~/.config/google-chrome/Default/IndexedDB/
~/.config/google-chrome/Default/Cache/

Firefox:
~/.mozilla/firefox/[配置文件]/storage/default/
```

## 🧹 清理方法

### 1. **应用内清理（推荐）**
- 使用我们提供的"存储管理"功能
- 点击"清理WebLLM缓存"按钮
- 自动清理所有相关数据

### 2. **浏览器设置清理**
- Chrome: 设置 → 隐私设置和安全性 → 清除浏览数据
- Firefox: 设置 → 隐私与安全 → 清除数据
- Edge: 设置 → 隐私、搜索和服务 → 清除浏览数据

### 3. **开发者工具清理**
- 按F12打开开发者工具
- Application/存储 → IndexedDB → 删除相关数据库
- Application/存储 → Cache Storage → 删除相关缓存

## 📊 存储空间管理

### 检查存储使用情况
```javascript
// 在浏览器控制台运行
navigator.storage.estimate().then(estimate => {
  console.log('已使用:', Math.round(estimate.usage / 1024 / 1024), 'MB');
  console.log('总配额:', Math.round(estimate.quota / 1024 / 1024), 'MB');
  console.log('可用空间:', Math.round((estimate.quota - estimate.usage) / 1024 / 1024), 'MB');
});
```

### 查看IndexedDB数据库
```javascript
// 在浏览器控制台运行
indexedDB.databases().then(databases => {
  console.log('所有数据库:', databases);
  databases.forEach(db => {
    if (db.name.includes('webllm') || db.name.includes('mlc')) {
      console.log('WebLLM相关数据库:', db.name);
    }
  });
});
```

## ⚠️ 重要注意事项

### 🌐 本地环境中的浏览器存储限制

**即使在本地环境中，WebLLM仍然受浏览器存储配额限制！**

1. **浏览器存储配额**:
   - Chrome: 通常为可用磁盘空间的60%，但每个域名有单独限制
   - Firefox: 通常为可用磁盘空间的50%，但每个域名有单独限制
   - 即使本地磁盘有TB级空间，单个网站仍然受限

2. **为什么本地环境也会空间不足**:
   - WebLLM运行在浏览器沙盒中，不能直接访问文件系统
   - 浏览器为安全考虑，限制每个域名的存储使用量
   - 这个限制独立于本地磁盘的实际可用空间

3. **存储配额计算**:
   - 浏览器会根据多种因素计算配额（磁盘空间、用户使用频率等）
   - 本地开发环境可能被分配较小的配额
   - localhost和127.0.0.1可能有不同的配额

### 📊 其他注意事项

1. **数据持久性**: WebLLM模型数据存储在浏览器中，清理浏览器数据会删除已下载的模型
2. **跨域隔离**: 不同网站的WebLLM数据是隔离的，互不影响
3. **存储限制**: 浏览器对每个域名的存储空间有限制，通常为几GB到几十GB
4. **隐私模式**: 在隐私/无痕模式下，数据不会持久保存
5. **自动清理**: 浏览器可能在存储空间不足时自动清理数据

## 🔧 故障排除

### 存储空间不足
1. 使用应用内的"清理WebLLM缓存"功能
2. 清理浏览器其他网站的数据
3. **本地环境特殊解决方案**:
   - 尝试使用不同的端口号（如8080、3000、5173等）
   - 使用不同的域名（localhost vs 127.0.0.1）
   - 清理浏览器的所有存储数据
   - 尝试使用其他浏览器
4. 检查磁盘空间是否充足（虽然通常不是主要原因）

### 模型下载失败
1. 检查网络连接
2. 确认存储空间充足（至少3GB）
3. 清理旧的模型缓存
4. 重启浏览器后重试

### 数据丢失
1. 检查是否在隐私模式下使用
2. 确认没有清理过浏览器数据
3. 检查浏览器的存储设置
4. 重新下载模型

## 📝 最佳实践

1. **定期检查**: 使用存储管理功能定期检查存储使用情况
2. **及时清理**: 不需要的模型及时清理，释放存储空间
3. **备份重要**: 重要的AI分析结果及时导出保存
4. **监控空间**: 保持足够的可用存储空间（建议至少5GB）

通过合理的存储管理，可以确保WebLLM功能的稳定运行和良好的用户体验。
