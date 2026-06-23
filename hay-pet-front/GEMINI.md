# Hay!Pet - 宠物成长记录与智能分析应用

## 1. 项目概述

这是一个功能非常丰富的宠物管理Web应用，远超出一个简单的信息记录工具。应用前端基于 **Vue 3**、**Vite** 和 **Pinia** 构建，具备高度的交互性和复杂的数据展示能力。

**核心技术与功能亮点:**

*   **前端框架:** Vue 3 + Vite
*   **状态管理:** Pinia
*   **UI 库:** Element Plus，并结合了大量动画和交互组件（如 `animate.css`, `nprogress`, `vuedraggable`）。
*   **后端服务 (BaaS):** Supabase，用于核心的数据库、用户认证和基础存储功能。
*   **高级存储:** 项目集成了 **AWS S3 SDK**，表明除了Supabase Storage，还可能使用S3处理更复杂的存储需求。
*   **客户端AI:** 最显著的特点是集成了 **WebLLM (`@mlc-ai/web-llm`)** 和 **Modelfusion**，使应用能直接在用户浏览器中运行AI模型，用于进行数据分析或内容生成等高级任务。
*   **数据可视化:** 大量使用 **ECharts** 和 **Chart.js** 来展示宠物的成长数据和统计信息。
*   **媒体处理:** 包含图片裁剪 (`cropperjs`)、视频播放 (`video.js`)、图片元数据读取 (`exif-js`) 等高级媒体处理功能。

**注意:** 项目根目录中的 `README.md` 文件已严重过时。它只描述了项目早期的基础功能（Vue + Supabase），完全没有涵盖状态管理、客户端AI、高级图表、S3集成等后期添加的核心功能。**在开发时，应以 `package.json` 中的依赖和项目实际代码为准。**

## 2. 构建与运行

### 环境要求
- Node.js 18+

### 安装依赖
```bash
npm install
```

### 运行开发服务器
项目提供了两种运行模式。对于涉及后端API或需要绕过CORS的开发，推荐使用带代理的模式。

**标准模式:**
```bash
npm run dev
```

**带代理模式 (推荐):**
此命令会同时启动Vite开发服务器和位于 `scripts/proxy-server.js` 的本地代理。
```bash
npm run dev:with-proxy
```

### 运行测试
项目使用 `vitest`进行单元测试。
```bash
npm run test
```

### 构建生产版本
```bash
npm run build
```
构建产物将生成在 `dist` 目录。

## 3. 开发约定

*   **框架:** 应用遵循 Vue 3 **单文件组件 (SFC)** 的开发模式。
*   **状态管理:** 全局状态由 **Pinia** 统一管理，应遵循其 `store` 模式进行开发。
*   **代码风格:** 虽然没有明确的linter配置，但从库的使用来看，项目代码是模块化的，并且重度依赖第三方库来组合功能。
*   **异步操作:** 大量使用 `async/await` 与 `Promise` 来处理与Supabase、S3、AI模型和各类API的交互。
*   **环境变量:** 敏感信息（如Supabase和S3的密钥）通过根目录的 `.env` 文件进行配置，模板为 `.env.example`。

