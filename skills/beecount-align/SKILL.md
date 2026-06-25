---
name: beecount-align
description: 强制对齐 BeeCount 参考实现。任何后端/前端开发前必须先查阅 BeeCount 对应代码。触发关键词:"参考 BeeCount"、"对齐实现"、"复刻功能"。
---

# BeeCount 对齐规范

## 核心原则

**任何功能开发前，必须先查阅 BeeCount 参考实现！**

## 检查清单

### 后端开发前

1. **查找对应代码**
   ```
   reference/BeeCount-Cloud/src/       # Python 后端
   reference/BeeCount-Cloud/src/mcp/   # MCP 实现
   reference/BeeCount-Cloud/src/routers/ # API 路由
   ```

2. **必须阅读的文件**
   - 对应的 router/service 文件
   - models.py 中的模型定义
   - 相关的 test 文件

3. **对齐项**
   - API 路径命名
   - 请求/响应格式
   - 错误处理方式
   - 认证机制

### 前端开发前

1. **查找对应组件**
   ```
   reference/BeeCount-Cloud/frontend/packages/web-features/src/  # Web 组件
   reference/BeeCount-Cloud/frontend/apps/web/src/pages/         # 页面
   ```

2. **必须阅读的文件**
   - 对应的组件文件
   - 相关的 store/context
   - 样式文件

3. **对齐项**
   - 组件结构
   - 状态管理方式
   - 样式规范
   - 交互模式

## 禁止行为

- ❌ 不看 BeeCount 就开始写代码
- ❌ 自创 API 路径命名
- ❌ 自创组件结构
- ❌ 忽略 BeeCount 的错误处理模式
- ❌ 忽略 BeeCount 的认证机制

## 强制流程

```
1. 接到任务
   ↓
2. 搜索 BeeCount 对应实现
   ↓
3. 阅读并理解实现模式
   ↓
4. 在 Hay!Pet 中复刻（适配技术栈）
   ↓
5. 验证对齐度
```

## 示例

### 错误做法
```
用户: "添加宠物体重记录 API"
我: 直接写一个 /api/v1/weights 端点
```

### 正确做法
```
用户: "添加宠物体重记录 API"
我: 
1. 查找 reference/BeeCount-Cloud/src/routers/ 中的体重相关实现
2. 阅读 API 路径、请求格式、响应格式
3. 在 Hay!Pet 中复刻相同模式
```

## 检查命令

开发前运行：
```bash
# 查找 BeeCount 中的对应实现
find reference/BeeCount-Cloud -name "*.py" | xargs grep -l "关键词"
```
