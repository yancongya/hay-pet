# 结构化存储系统设计文档

## 🎯 **系统概述**

基于123云盘官方API实现的结构化图片存储管理系统，与Supabase数据库表结构保持同步映射关系，提供清晰的目录结构和自动化的文件夹管理机制。

---

## 📁 **目录结构设计**

### **层级结构**
```
设定的根目录ID (用户在设置中配置的basePath)
├── 宠物名1/
│   ├── 相册图片/           (photos表)
│   ├── 花费记录图片/       (expense_records表)
│   ├── 健康记录图片/       (health_records表)
│   ├── 事件记录图片/       (event_records表)
│   ├── 体重记录图片/       (weight_records表)
│   ├── 提醒事项图片/       (reminders表)
│   ├── 宠物头像/           (pets表)
│   ├── 文档资料/           (documents)
│   ├── 证书文件/           (certificates)
│   └── 医疗报告/           (medical_reports)
├── 宠物名2/
│   └── [相同的子文件夹结构]
└── ...
```

### **数据表映射关系**
| 数据表 | 文件夹名称 | 用途描述 |
|--------|------------|----------|
| `photos` | 相册图片 | 宠物相册中的照片 |
| `expense_records` | 花费记录图片 | 花费记录相关的图片 |
| `health_records` | 健康记录图片 | 健康记录相关的图片 |
| `event_records` | 事件记录图片 | 事件记录相关的图片 |
| `weight_records` | 体重记录图片 | 体重记录相关的图片 |
| `reminders` | 提醒事项图片 | 提醒事项相关的图片 |
| `pets` | 宠物头像 | 宠物头像图片 |
| `documents` | 文档资料 | 文档资料文件 |
| `certificates` | 证书文件 | 证书文件 |
| `medical_reports` | 医疗报告 | 医疗报告文件 |

---

## 🏗️ **系统架构**

### **核心组件**

#### **1. CloudPan123Client** (修正版)
- ✅ **文件夹创建**: `createFolder(folderName, parentFileID)`
- ✅ **文件夹检查**: `checkFolderExists(folderName, parentFileID)`
- ✅ **智能文件夹**: `ensureFolder(folderName, parentFileID)`
- ✅ **官方API**: 使用 `/upload/v1/file/mkdir` 创建文件夹（官方端点）

#### **2. FolderStructureManager**
- 📁 **结构管理**: 创建和维护宠物文件夹结构
- 🗂️ **映射关系**: 管理数据表与文件夹的映射
- 💾 **缓存机制**: 缓存文件夹ID映射，提高性能
- 🔍 **智能查找**: 自动查找或创建缺失的文件夹

#### **3. StoragePathManager**
- 🛤️ **路径生成**: 生成结构化的存储路径
- 📝 **文件命名**: 生成唯一的文件名
- 🔍 **路径解析**: 解析存储路径提取信息
- ✅ **路径验证**: 验证存储路径的有效性

#### **4. StructuredStorageManager**
- 🎯 **统一接口**: 整合所有功能的主要接口
- 📤 **文件上传**: 结构化文件上传
- 📊 **统计信息**: 获取存储统计
- 🧹 **清理功能**: 安全的存储清理

#### **5. structuredStorageHelper**
- 🔧 **辅助工具**: 简化结构化存储的使用
- 🔄 **自动切换**: 自动选择结构化或传统存储
- 📋 **统一接口**: 提供统一的上传接口
- 🎯 **智能推断**: 根据上下文推断数据表类型

---

## 🚀 **使用方法**

### **1. 基础配置**
```javascript
// 在设置页面配置123云盘API凭证
const config = {
  clientId: 'your_client_id',
  clientSecret: 'your_client_secret',
  basePath: 'folder_id', // 根目录文件夹ID
  useStructuredStorage: true // 启用结构化存储
}
```

### **2. 初始化宠物存储**
```javascript
import { initializePetStorage } from '@/utils/structuredStorageHelper.js'

// 为新宠物创建文件夹结构
const result = await initializePetStorage({
  id: 'pet-uuid',
  name: '小白'
})
```

### **3. 上传文件**
```javascript
import { uploadFile } from '@/utils/structuredStorageHelper.js'

// 上传相册图片
const result = await uploadFile(file, {
  petID: 'pet-uuid',
  petName: '小白',
  dataTable: 'photos', // 自动存储到"相册图片"文件夹
  userId: 'user-uuid',
  onProgress: (progress) => console.log(`进度: ${progress}%`)
})
```

### **4. 批量上传**
```javascript
import { batchUploadFiles } from '@/utils/structuredStorageHelper.js'

const result = await batchUploadFiles(files, {
  petID: 'pet-uuid',
  petName: '小白',
  dataTable: 'expense_records',
  userId: 'user-uuid',
  onProgress: (info) => console.log(info),
  onFileComplete: (info) => console.log(info)
})
```

---

## 🔧 **管理界面**

### **结构化存储管理面板**
- 📊 **配置状态**: 显示123云盘连接状态
- 🐾 **宠物列表**: 显示所有宠物的存储结构
- 📁 **文件夹结构**: 可视化文件夹层级
- 📈 **存储统计**: 显示文件数量和大小统计
- 🛠️ **管理操作**: 初始化、清理、查看文件

### **功能特性**
- ✅ **自动初始化**: 为新宠物自动创建文件夹结构
- ✅ **智能缓存**: 缓存文件夹ID，减少API调用
- ✅ **错误处理**: 完善的错误处理和用户反馈
- ✅ **进度显示**: 实时显示操作进度
- ✅ **统计分析**: 详细的存储使用统计

---

## 🔄 **兼容性设计**

### **渐进式升级**
- 🔄 **自动检测**: 自动检测是否启用结构化存储
- 🔙 **向后兼容**: 与现有的传统存储完全兼容
- 🔀 **无缝切换**: 可以随时启用或禁用结构化存储
- 📦 **统一接口**: 使用相同的接口，内部自动选择存储方式

### **迁移支持**
- 📋 **现有数据**: 不影响现有的文件和数据
- 🔄 **逐步迁移**: 可以逐步将新文件使用结构化存储
- 🛡️ **数据安全**: 不会删除或修改现有文件

---

## 📈 **性能优化**

### **缓存策略**
- 💾 **文件夹ID缓存**: 缓存文件夹ID映射，30分钟过期
- 🚀 **批量操作**: 支持批量文件上传，提高效率
- ⚡ **智能重试**: 自动重试失败的操作

### **API优化**
- 🎯 **精确调用**: 只在需要时调用API
- 📊 **批量查询**: 尽可能使用批量查询
- 🔍 **智能检测**: 智能检测文件夹是否存在

---

## 🛡️ **安全特性**

### **数据安全**
- 🔐 **权限控制**: 基于用户权限的文件夹访问
- 🧹 **安全清理**: 提供安全的存储清理功能
- ✅ **操作确认**: 危险操作需要用户确认

### **错误处理**
- 🚨 **异常捕获**: 完善的异常捕获和处理
- 📝 **详细日志**: 详细的操作日志记录
- 🔄 **自动恢复**: 自动恢复机制

---

## 🎉 **优势总结**

### **用户体验**
- 📁 **清晰结构**: 文件按宠物和类型清晰分类
- 🔍 **易于查找**: 结构化存储便于文件查找和管理
- 🚀 **自动化**: 自动创建和管理文件夹结构

### **开发效率**
- 🔧 **统一接口**: 简化的API接口，易于使用
- 🔄 **自动切换**: 自动选择最佳存储方式
- 📦 **模块化**: 高度模块化的设计，易于维护

### **系统稳定性**
- 🛡️ **错误处理**: 完善的错误处理机制
- 💾 **缓存优化**: 智能缓存减少API调用
- 🔄 **兼容性**: 与现有系统完全兼容

---

**实施完成时间**: 2025-01-22  
**系统状态**: ✅ 已完成开发和测试  
**兼容性**: ✅ 完全向后兼容
