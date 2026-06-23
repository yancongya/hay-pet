# 火山方舟OpenAI兼容接口配置指南

## 概述

火山方舟支持OpenAI兼容的API接口，这意味着您可以使用标准的OpenAI SDK和接口格式来调用火山方舟的模型。这种方式配置简单，兼容性好。

## 核心概念

### Endpoint ID = Model ID
在OpenAI兼容接口中，火山方舟的 **Endpoint ID** 就是 **Model ID**。您不需要传统的模型名称（如doubao-pro-4k），而是直接使用Endpoint ID作为模型标识符。

## 配置步骤

### 第一步：获取API密钥
1. 访问 [火山方舟控制台](https://console.volcengine.com/ark)
2. 进入 **API管理** → **密钥管理**
3. 创建或复制API密钥（格式：`ak-xxxxxxxx`）

### 第二步：获取Endpoint ID
有两种方式获取Endpoint ID：

#### 方式一：使用预置接入点（推荐）
1. 在控制台选择 **推理** → **在线推理**
2. 查看 **预置推理接入点** 列表
3. 选择合适的模型，复制其 **Model ID**
4. 常见的预置接入点示例：
   - `ep-20241226102734-kcmkr` (doubao-lite-4k)
   - `ep-20241226102735-abcde` (doubao-pro-32k)

#### 方式二：创建自定义接入点
1. 点击 **新建接入点**
2. 选择模型和配置
3. 创建后复制接入点ID

### 第三步：在应用中配置
1. 打开应用设置 → AI配置 → 云端AI服务
2. 选择 **火山方舟** 提供商
3. 填入配置：
   - **API密钥**：`ak-your-api-key`
   - **模型**：留空（系统会自动使用Endpoint ID）
   - **Endpoint ID**：`ep-xxxxxxxx`
   - **Base URL**：保持默认 `https://ark.cn-beijing.volces.com/api/v3`

## 配置示例

### 正确的配置
```json
{
  "volcengine": {
    "apiKey": "ak-1234567890abcdef1234567890abcdef",
    "model": "",
    "baseUrl": "https://ark.cn-beijing.volces.com/api/v3",
    "endpoint": "ep-20241226102734-kcmkr"
  }
}
```

### 对应的OpenAI SDK调用
```javascript
import OpenAI from 'openai';

const client = new OpenAI({
  apiKey: 'ak-1234567890abcdef1234567890abcdef',
  baseURL: 'https://ark.cn-beijing.volces.com/api/v3'
});

const response = await client.chat.completions.create({
  model: 'ep-20241226102734-kcmkr', // 使用Endpoint ID作为model
  messages: [
    { role: 'user', content: '你好' }
  ]
});
```

## 优势

### 1. 标准化接口
- 使用OpenAI标准格式
- 无需特殊请求头
- 兼容现有工具

### 2. 配置简单
- 只需API密钥和Endpoint ID
- 不需要复杂的模型名称映射
- 减少配置错误

### 3. 更好的兼容性
- 与OpenAI生态工具兼容
- 支持流式响应
- 支持所有标准参数

## 常见问题

### Q: 如何找到可用的Endpoint ID？
A: 在火山方舟控制台的 **推理** → **在线推理** 页面，查看预置推理接入点列表，每个模型都有对应的Model ID。

### Q: 可以使用传统的模型名称吗？
A: 在OpenAI兼容接口中，建议直接使用Endpoint ID作为模型标识符，这样更准确且避免权限问题。

### Q: 如何选择合适的接入点？
A: 
- 轻量级任务：选择 `doubao-lite` 系列
- 复杂任务：选择 `doubao-pro` 系列
- 长文本：选择 `32k` 版本

### Q: 配置后仍然报错怎么办？
A: 检查以下几点：
1. API密钥是否正确且有效
2. Endpoint ID是否存在且有权限访问
3. 网络连接是否正常
4. 账号是否已开通火山方舟服务

## 注意事项

1. **Endpoint ID格式**：通常为 `ep-` 开头的字符串
2. **API密钥格式**：通常为 `ak-` 开头的字符串
3. **权限检查**：确保您的账号有对应模型的访问权限
4. **计费方式**：按Token使用量计费，不同模型价格不同

## 技术支持

如果遇到问题：
1. 查看火山方舟官方文档
2. 检查控制台的错误日志
3. 联系火山方舟技术支持
4. 在项目GitHub提交Issue
