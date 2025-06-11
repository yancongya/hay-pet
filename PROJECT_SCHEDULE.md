# 宠物信息记录网页应用项目进度排期

## 一、项目概述
记录宠物信息记录网页应用开发过程中的关键时间节点，确保各阶段任务有序推进。

## 二、核心阶段排期

### 1. 前端搭建（2024-06-01 至 2024-06-10）
- 子任务：
  - 环境配置：安装Node.js（v18+）和npm（v9+），验证版本（node -v, npm -v）。
  - 框架安装：执行`npm init vite@latest hay-pet-front -- --template vue`初始化项目，进入目录后运行`npm install`安装依赖。
  - 组件开发：创建`src/components/PetForm.vue`（包含姓名、品种、年龄输入框及提交按钮）和`src/components/PetList.vue`（展示宠物信息列表）。
  - UI库集成：执行`npm install element-plus --save`，在`src/main.js`中导入并注册Element Plus。
- 操作指令：
  - 初始化项目：`npm init vite@latest hay-pet-front -- --template vue`
  - 安装依赖：`cd hay-pet-front && npm install`
  - 启动开发服务器：`npm run dev`
- 验收标准：
  - 运行`npm run dev`后浏览器访问`http://localhost:5173`可看到基础页面。
  - 表单输入后点击提交无控制台报错，列表组件能显示模拟数据（如硬编码的宠物信息）。
- 交付物：可运行的前端开发环境，基础页面功能实现（增删改查）。

### 2. 前端测试（2024-06-11 至 2024-06-15）
- 子任务：
  - 单元测试：使用Vitest编写`PetForm.test.js`（验证表单初始化渲染、输入内容更新、提交事件触发）和`PetList.test.js`（验证列表项数量与数据匹配）。
  - 功能测试：
    - 浏览器兼容性：在Chrome（v120+）、Firefox（v115+）中检查页面渲染和功能是否正常。
    - 响应式布局：调整浏览器窗口大小（1920px/768px/375px），验证元素排列无错位。
- 操作指令：
  - 安装测试工具：`npm install vitest @vitejs/plugin-vue --save-dev`
  - 运行单元测试：`npm run test`
  - 生成测试报告：`npm run test -- --coverage`
- 验收标准：
  - 单元测试通过率≥90%（覆盖组件渲染、表单验证）。
  - 主流浏览器（Chrome、Firefox）中页面功能无异常。
  - 响应式布局在不同屏幕尺寸下显示正常。
- 交付物：测试报告（含通过率≥90%），修复后的前端代码。

### 3. 后端集成（2024-06-16 至 2024-06-25）
- 子任务：
  - 服务集成：安装Supabase SDK（`npm install @supabase/supabase-js`），在前端`main.js`中按技术指南初始化Supabase客户端（需替换YOUR_SUPABASE_URL和YOUR_ANON_KEY）。
  - 数据交互：实现宠物信息增删改查（如调用`supabase.from('pets').select('*').eq('user_id', currentUserId)`获取当前用户宠物列表，`supabase.from('pets').insert(newPetData)`提交新数据）。
  - 联调测试：验证前端与Supabase连接（控制台输出`supabase.auth.user().id`应返回当前用户ID），确认数据存储（通过Supabase控制台`pets`表查看新插入记录）。
- 操作指令：
  - 验证连接：在浏览器控制台执行`console.log(import.meta.env.VITE_SUPABASE_URL)`确认环境变量配置。
  - 检查数据：登录Supabase控制台→SQL编辑器→执行`SELECT * FROM pets;`查看测试数据。
- 验收标准：
  - 控制台输出用户ID非空（证明连接成功）。
  - Supabase控制台`pets`表显示前端提交的测试数据（如姓名"测试宠物"）。
  - 前端列表组件实时显示Supabase返回的宠物数据。
  - 前端新增宠物后，列表实时显示后端返回的数据。
- 交付物：可交互的完整应用（前端调用后端接口正常），后端API文档（含接口路径、请求/响应格式示例）。

### 4. 联调测试（2024-06-26 至 2024-07-05）
- 子任务：
  - 全链路测试：模拟用户完整操作流程（访问首页→填写表单→提交→查看列表→刷新页面确认数据持久化）。
  - 性能优化：使用Lighthouse检查前端页面加载时间（≤3s），通过后端日志监控API响应时间（优化前≥1.5s→优化后≤1s）。
  - 安全检查：
    - 前端：表单输入内容使用`v-html`时添加`sanitize-html`库过滤（`npm install sanitize-html`）。
    - 后端：对输入参数进行转义（使用`express-validator`，`npm install express-validator`）。
- 操作指令：
  - 运行Lighthouse：Chrome开发者工具→Lighthouse→生成报告。
  - 检查后端日志：`tail -f server.log`（查看API响应时间）。
- 验收标准：
  - 全链路操作无报错（如提交后无404/500错误，数据持久化成功）。
  - API响应时间≤1s（90%请求），页面加载时间≤3s（Lighthouse得分≥80）。
  - XSS测试：输入`<script>alert('xss')</script>`，页面显示转义后的文本而非弹窗。
- 交付物：最终测试报告（问题闭环率100%），可发布的应用包（前端dist目录+后端压缩包）。

### 5. 部署上线（2024-07-06 至 2024-07-10）
- 子任务：
  - 前端部署：
    - 构建生产包：`npm run build`（生成dist目录）。
    - 推送至GitHub Pages：将dist目录内容提交到`gh-pages`分支（`git subtree push --prefix dist origin gh-pages`）。
  
- 操作指令：
  - 前端构建：`npm run build`
  - 后端启动：`pm2 start server.js --name hay-pet-back`
- 验收标准：
  - 前端地址（如`https://username.github.io/hay-pet`）可访问，页面加载正常。
  - 后端API（如`https://api.example.com/pets`）返回数据（可通过`curl`验证：`curl https://api.example.com/pets`）。
  - 线上应用功能与本地测试一致（新增宠物成功保存并显示）。
- 交付物：线上可访问的应用地址（前端+后端），部署操作文档（含命令示例、服务器配置步骤）。