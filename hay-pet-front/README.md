# Hay!Pet - 宠物成长记录与智能分析应用

一个功能丰富的宠物管理Web应用，不仅能记录宠物日常，更能提供智能化的数据分析与洞察。

## ✨ 功能特性

### 基础功能
- 🐾 宠物档案管理（添加、查看、编辑、删除）
- 📊 体重、花费、健康事件等多种数据记录与追踪
- 📸 宠物照片和视频管理
- 👤 用户认证（注册/登录）
- 📱 全响应式设计，适配桌面和移动端

### 高级功能
- **🤖 客户端AI分析:** 利用WebLLM技术直接在浏览器中对宠物数据进行智能分析和总结。
- **📈 高级数据可视化:** 通过ECharts和Chart.js，将复杂的宠物数据以直观、交互式的图表进行展示。
- **🖼️ 丰富的媒体体验:** 支持图片在线裁剪、视频播放、照片墙瀑布流等功能。
- **🧩 拖拽式动态布局:** 用户可自定义卡片布局。
- **💾 数据导入/导出:** 支持从CSV文件导入数据，或将数据导出为JSON/CSV。

## 🚀 技术栈

- **前端框架**: Vue 3 + Vite
- **状态管理**: Pinia
- **路由**: Vue Router
- **UI 组件库**: Element Plus
- **客户端 AI**: WebLLM (`@mlc-ai/web-llm`), Modelfusion
- **数据可视化**: ECharts, Chart.js
- **后端即服务 (BaaS)**: Supabase (PostgreSQL 数据库, 用户认证, 对象存储)
- **云存储**: AWS S3 (用于高级或大容量文件存储)
- **测试**: Vitest

## ⚡ 快速开始

### 1. 环境要求

- Node.js 18+

### 2. 安装依赖

```bash
npm install
```

### 3. 配置环境变量

1. 复制环境变量模板文件：
```bash
cp .env.example .env
```

2. 编辑 `.env` 文件，填入你的Supabase项目配置。如果使用AWS S3，也需填入相关密钥。
```env
# Supabase 配置
VITE_SUPABASE_URL=your_supabase_project_url
VITE_SUPABASE_ANON_KEY=your_supabase_anon_key

# 其他配置...
```

### 4. Supabase数据库设置

在Supabase SQL编辑器中运行以下命令，创建基础数据表。**注意：** 此为项目初始结构，当前版本可能包含更多表。

#### pets表
```sql
CREATE TABLE pets (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  name VARCHAR(50) NOT NULL,
  species VARCHAR(50) NOT NULL,
  age INTEGER NOT NULL,
  gender VARCHAR(10) DEFAULT 'unknown',
  avatar_url TEXT,
  notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE pets ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can only access their own pets" ON pets
  FOR ALL USING (auth.uid() = user_id);
```

#### weights表
```sql
CREATE TABLE weights (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  pet_id UUID REFERENCES pets(id) ON DELETE CASCADE,
  weight DECIMAL(5,2) NOT NULL,
  record_date DATE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

ALTER TABLE weights ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can only access their pets' weights" ON weights
  FOR ALL USING (
    EXISTS (
      SELECT 1 FROM pets 
      WHERE pets.id = weights.pet_id 
      AND pets.user_id = auth.uid()
    )
  );
```

### 5. 存储桶设置

在Supabase存储中创建名为 `pet-media` 的存储桶，并设置为公开访问。

### 6. 启动开发服务器

为了确保所有功能（特别是需要API转发的功能）正常工作，推荐使用带代理的模式启动。

```bash
# 推荐
npm run dev:with-proxy
```

如果不需要代理，也可以使用标准模式：
```bash
npm run dev
```
应用默认将在 `http://localhost:5173` 启动。

### 7. 构建生产版本

```bash
npm run build
```
构建文件将生成在 `dist` 目录中。

## 📁 项目结构

```
src/
├── api/            # API请求模块
├── assets/         # 静态资源 (图片, 样式)
├── components/     # 全局/通用Vue组件
├── router/         # Vue Router 路由配置
├── stores/         # Pinia 状态管理
├── utils/          # 工具函数
├── views/          # 页面级Vue组件
├── App.vue         # 主应用组件
└── main.js         # 应用入口
```

## 🧪 测试

项目使用 `vitest` 进行单元和组件测试。

```bash
# 运行测试
npm run test
```

## ⚠️ 注意事项

- 确保Supabase项目的RLS（行级安全）策略为你所有的数据表都进行了正确配置。
- 生产环境中请使用HTTPS。
- 定期备份Supabase数据。

## 📄 许可证

MIT License
