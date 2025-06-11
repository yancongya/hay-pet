# 宠物信息记录网页应用技术指南

## 一、技术选型

### 1. 前端框架：Vue 3（轻量、易上手，搭配Vite构建）

### 2. 后端服务：
- Supabase（免费、提供用户认证+数据库API，支持文件存储）
- Express（Node.js的Web应用框架，核心作用是简化后端路由管理、中间件集成和API开发，支持快速构建RESTful服务；当前项目因Supabase已提供完整的用户认证和数据库API能力，无需额外开发自定义后端逻辑，故未选用）

### 3. 数据显示框架：Element Plus（Vue 3生态中功能全面的组件库，提供丰富的表格、表单组件，适合信息记录类应用的数据展示需求；若需企业级方案可选用Ant Design Vue，轻量场景可选vue3-table-lite；图表展示推荐ECharts或Chart.js集成）

### 3. 部署：GitHub Pages（静态托管）

## 二、环境准备

1. 安装Node.js（v18+）和Git
2. 注册Supabase账号（https://supabase.com）

## 三、前端搭建

### 1. 初始化项目

```bash
npm init vite@latest hay-pet-front -- --template vue
cd hay-pet-front
npm install
```

### 2. 核心功能开发

#### （1）用户登录/注册

- 使用Supabase Auth SDK：`npm install @supabase/supabase-js`
- 初始化Supabase客户端（在`main.js`）：

```javascript
import { createApp } from 'vue'
import { createClient } from '@supabase/supabase-js'
const supabase = createClient('YOUR_SUPABASE_URL', 'YOUR_ANON_KEY')
const app = createApp(App)
app.provide('supabase', supabase)
app.mount('#app')
```

- 登录组件示例（`Login.vue`）：

```vue
<template>
  <input v-model="email" placeholder="邮箱">
  <input v-model="password" type="password" placeholder="密码">
  <button @click="signIn">登录</button>
</template>
<script setup>
import { inject } from 'vue'
const supabase = inject('supabase')
const email = ref('')
const password = ref('')
const signIn = async () => {
  const { error } = await supabase.auth.signInWithPassword({ email: email.value, password: password.value })
  if (error) alert(error.message)
}
</script>
```

#### （2）宠物信息记录

- 创建`PetForm.vue`组件（对应排期表前端搭建子任务）：
  ```vue
  <template>
    <el-form ref="form" :model="form" label-width="80px">
      <el-form-item label="姓名">
        <el-input v-model="form.name"/>
      </el-form-item>
      <el-form-item label="品种">
        <el-input v-model="form.species"/>
      </el-form-item>
      <el-form-item label="年龄">
        <el-input type="number" v-model="form.age"/>
      </el-form-item>
      <el-form-item>
        <el-button type="primary" @click="submitForm">提交</el-button>
      </el-form-item>
    </el-form>
  </template>
  <script setup>
  import { ref } from 'vue'
  const form = ref({ name: '', species: '', age: '' })
  const submitForm = () => {
    // 触发提交事件，后续与Supabase集成时补充数据上传逻辑
    console.log('提交宠物信息:', form.value)
  }
  </script>
  ```

- 创建`PetList.vue`组件（对应排期表前端搭建子任务）：
  ```vue
  <template>
    <el-table :data="pets">
      <el-table-column prop="name" label="姓名"/>
      <el-table-column prop="species" label="品种"/>
      <el-table-column prop="age" label="年龄"/>
    </el-table>
  </template>
  <script setup>
  import { ref } from 'vue'
  // 初始显示模拟数据（排期表验收标准要求）
  const pets = ref([{ name: '测试宠物', species: '猫', age: 2 }])
  </script>
  ```

- 创建`PetInfo.vue`组件，包含：
  - 名字输入框（`v-model`绑定）
  - 头像上传（使用`<input type="file">`+Supabase存储API）
  - 称重表格（使用`v-for`循环渲染历史数据，新增输入框+提交按钮）

#### （3）媒体上传（照片/视频）

- 调用Supabase存储API：

```javascript
const uploadMedia = async (file) => {
  const { data, error } = await supabase
    .storage
    .from('pet-media')
    .upload(`${userId}/${file.name}`, file)
  if (error) throw error
  return data.path
}
```

## 四、后端配置（Supabase）

### 1. 创建数据库表

- `pets`表字段：id（主键）、user_id（关联用户）、name（文本）、avatar_url（文本）
- `weights`表字段：id、pet_id（外键）、weight（数值）、record_date（日期）

### 2. 启用存储桶

- 创建`pet-media`存储桶，设置公开访问权限（方便前端直接读取）

## 五、GitHub Pages部署

1. 构建前端：`npm run build`
2. 将`dist`目录内容推送到GitHub仓库
3. 仓库设置→Pages→源选择`gh-pages`分支（或`main`分支的`dist`目录）

## 六、注意事项

- 敏感信息（Supabase密钥）需通过环境变量管理（Vite的`.env`文件）
- 图片/视频上传限制：免费版Supabase存储容量为500MB，需提示用户注意文件大小
- 多用户隔离：所有数据库操作需关联当前用户ID（通过`supabase.auth.user().id`获取）

