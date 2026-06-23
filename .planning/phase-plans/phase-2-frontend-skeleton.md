# Phase 2: 前端骨架 执行计划

## 目标

搭建 Vue 3 + Ant Design Vue 前端框架,实现基础路由、API 客户端、状态管理和基础布局。

## 成功标准

- [ ] `npm run dev` 启动成功
- [ ] 路由切换正常 (首页/登录/宠物/体重)
- [ ] API 客户端封装完成 (Axios + 拦截器)
- [ ] Pinia 状态管理完成 (auth, pet, settings)
- [ ] 基础布局渲染正常 (Sidebar + Content)
- [ ] Design Token 系统配置完成

## 任务清单

### Wave 1: 项目初始化

#### Task 1.1: 创建 Vue 3 项目
```bash
npm create vite@latest frontend -- --template vue-ts
cd frontend
```

**验证**: `npm run dev` 启动成功

#### Task 1.2: 安装核心依赖
```bash
# UI 框架
npm install ant-design-vue @ant-design/icons-vue

# 状态管理 + 路由
npm install pinia vue-router@4

# HTTP 客户端
npm install axios

# 图表
npm install echarts vue-echarts chart.js vue-chartjs

# 工具库
npm install dayjs @vueuse/core

# 样式
npm install sass

# 开发依赖
npm install -D vitest @vue/test-utils jsdom @vue/tsconfig
```

**验证**: `package.json` 依赖正确

#### Task 1.3: 配置 Vite
创建 `vite.config.ts`:
```typescript
import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
import { resolve } from 'path'

export default defineConfig({
  plugins: [vue()],
  resolve: {
    alias: {
      '@': resolve(__dirname, 'src'),
    },
  },
  server: {
    port: 5173,
    proxy: {
      '/api': {
        target: 'http://localhost:8080',
        changeOrigin: true,
      },
    },
  },
})
```

**验证**: 别名 `@/` 可用

#### Task 1.4: 配置 TypeScript
创建 `tsconfig.json`:
```json
{
  "compilerOptions": {
    "target": "ES2020",
    "module": "ESNext",
    "moduleResolution": "bundler",
    "strict": true,
    "jsx": "preserve",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "esModuleInterop": true,
    "lib": ["ES2020", "DOM", "DOM.Iterable"],
    "skipLibCheck": true,
    "noEmit": true,
    "paths": {
      "@/*": ["./src/*"]
    }
  },
  "include": ["src/**/*.ts", "src/**/*.d.ts", "src/**/*.tsx", "src/**/*.vue"],
  "references": [{ "path": "./tsconfig.node.json" }]
}
```

**验证**: `npm run typecheck` 通过

---

### Wave 2: Design Token 系统

#### Task 2.1: 创建 Design Tokens
创建 `src/styles/tokens.css`:
```css
:root {
  /* 色彩系统 */
  --color-primary: #1677ff;
  --color-success: #52c41a;
  --color-warning: #faad14;
  --color-error: #ff4d4f;
  
  /* 宠物主题色 */
  --color-cat: #ff9c6e;
  --color-dog: #69b1ff;
  --color-bird: #b7eb8f;
  --color-fish: #87e8de;
  
  /* 间距 */
  --space-xs: 4px;
  --space-sm: 8px;
  --space-md: 16px;
  --space-lg: 24px;
  --space-xl: 32px;
  
  /* 圆角 */
  --radius-sm: 4px;
  --radius-md: 8px;
  --radius-lg: 12px;
  --radius-full: 9999px;
  
  /* 字体 */
  --font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, 'PingFang SC', 'Microsoft YaHei';
  --font-size-xs: 12px;
  --font-size-sm: 14px;
  --font-size-md: 16px;
  --font-size-lg: 20px;
  --font-size-xl: 24px;
  
  /* 阴影 */
  --shadow-sm: 0 1px 2px rgba(0,0,0,0.05);
  --shadow-md: 0 4px 6px rgba(0,0,0,0.07);
  --shadow-lg: 0 10px 15px rgba(0,0,0,0.1);
}
```

**验证**: CSS 变量可用

#### Task 2.2: 创建全局样式
创建 `src/styles/global.css`:
```css
@import './tokens.css';

body {
  margin: 0;
  padding: 0;
  font-family: var(--font-family);
  font-size: var(--font-size-md);
  color: #333;
  background: #f5f5f5;
}

* {
  box-sizing: border-box;
}
```

**验证**: 全局样式生效

#### Task 2.3: 配置 Ant Design Vue 主题
在 `main.ts` 中配置:
```typescript
import { createApp } from 'vue'
import Antd from 'ant-design-vue'
import 'ant-design-vue/dist/reset.css'
import './styles/global.css'

const app = createApp(App)
app.use(Antd)
```

**验证**: Ant Design 组件渲染正常

---

### Wave 3: 路由系统

#### Task 3.1: 创建路由配置
创建 `src/router/index.ts`:
```typescript
import { createRouter, createWebHistory } from 'vue-router'

const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/LoginView.vue'),
    meta: { requiresAuth: false }
  },
  {
    path: '/',
    name: 'Home',
    component: () => import('@/views/HomeView.vue'),
    meta: { requiresAuth: true }
  },
  {
    path: '/pets',
    name: 'Pets',
    component: () => import('@/views/PetProfileView.vue'),
    meta: { requiresAuth: true }
  },
  {
    path: '/weight',
    name: 'Weight',
    component: () => import('@/views/WeightTrackingView.vue'),
    meta: { requiresAuth: true }
  },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

// 路由守卫
router.beforeEach((to, from, next) => {
  const token = localStorage.getItem('access_token')
  if (to.meta.requiresAuth && !token) {
    next('/login')
  } else {
    next()
  }
})

export default router
```

**验证**: 路由切换正常

#### Task 3.2: 创建路由类型声明
创建 `src/router/types.ts`:
```typescript
declare module 'vue-router' {
  interface RouteMeta {
    requiresAuth?: boolean
    title?: string
  }
}
```

**验证**: TypeScript 类型正确

---

### Wave 4: API 客户端

#### Task 4.1: 创建 Axios 实例
创建 `src/api/client.ts`:
```typescript
import axios from 'axios'

const client = axios.create({
  baseURL: '/api/v1',
  timeout: 10000,
  headers: {
    'Content-Type': 'application/json',
  },
})

// 请求拦截器
client.interceptors.request.use(
  (config) => {
    const token = localStorage.getItem('access_token')
    if (token) {
      config.headers.Authorization = `Bearer ${token}`
    }
    return config
  },
  (error) => Promise.reject(error)
)

// 响应拦截器
client.interceptors.response.use(
  (response) => response.data,
  async (error) => {
    if (error.response?.status === 401) {
      // 尝试刷新 token
      const refreshToken = localStorage.getItem('refresh_token')
      if (refreshToken) {
        try {
          const { data } = await axios.post('/api/v1/auth/refresh', {
            refresh_token: refreshToken,
          })
          localStorage.setItem('access_token', data.access_token)
          error.config.headers.Authorization = `Bearer ${data.access_token}`
          return client.request(error.config)
        } catch {
          localStorage.removeItem('access_token')
          localStorage.removeItem('refresh_token')
          window.location.href = '/login'
        }
      }
    }
    return Promise.reject(error)
  }
)

export default client
```

**验证**: API 调用正常

#### Task 4.2: 创建 API 模块
创建 `src/api/auth.ts`:
```typescript
import client from './client'

export const authApi = {
  login(email: string, password: string) {
    return client.post('/auth/login', { email, password })
  },
  register(email: string, password: string) {
    return client.post('/auth/register', { email, password })
  },
  refresh(refreshToken: string) {
    return client.post('/auth/refresh', { refresh_token: refreshToken })
  },
}
```

创建 `src/api/pets.ts`:
```typescript
import client from './client'

export const petsApi = {
  list() {
    return client.get('/pets')
  },
  get(id: string) {
    return client.get(`/pets/${id}`)
  },
  create(data: any) {
    return client.post('/pets', data)
  },
  update(id: string, data: any) {
    return client.patch(`/pets/${id}`, data)
  },
  delete(id: string) {
    return client.delete(`/pets/${id}`)
  },
}
```

**验证**: API 模块类型正确

---

### Wave 5: 状态管理

#### Task 5.1: 创建 Auth Store
创建 `src/stores/auth.ts`:
```typescript
import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { authApi } from '@/api/auth'

export const useAuthStore = defineStore('auth', () => {
  const user = ref<any>(null)
  const token = ref<string | null>(localStorage.getItem('access_token'))
  const loading = ref(false)

  const isLoggedIn = computed(() => !!token.value)

  async function login(email: string, password: string) {
    loading.value = true
    try {
      const data = await authApi.login(email, password)
      token.value = data.access_token
      localStorage.setItem('access_token', data.access_token)
      localStorage.setItem('refresh_token', data.refresh_token)
      user.value = data.user
    } finally {
      loading.value = false
    }
  }

  function logout() {
    token.value = null
    user.value = null
    localStorage.removeItem('access_token')
    localStorage.removeItem('refresh_token')
  }

  return { user, token, loading, isLoggedIn, login, logout }
})
```

**验证**: Store 类型正确

#### Task 5.2: 创建 Pet Store
创建 `src/stores/pet.ts`:
```typescript
import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { petsApi } from '@/api/pets'

export interface Pet {
  id: string
  name: string
  type: string
  species?: string
  birth_date?: string
  gender: string
  avatar_url?: string
  notes?: string
}

export const usePetStore = defineStore('pet', () => {
  const pets = ref<Pet[]>([])
  const currentPetId = ref<string | null>(null)
  const loading = ref(false)

  const currentPet = computed(() => 
    pets.value.find(p => p.id === currentPetId.value)
  )

  async function fetchPets() {
    loading.value = true
    try {
      const data = await petsApi.list()
      pets.value = data
      if (!currentPetId.value && data.length > 0) {
        currentPetId.value = data[0].id
      }
    } finally {
      loading.value = false
    }
  }

  async function addPet(pet: Omit<Pet, 'id'>) {
    const data = await petsApi.create(pet)
    pets.value.push(data)
    return data
  }

  async function updatePet(id: string, pet: Partial<Pet>) {
    const data = await petsApi.update(id, pet)
    const index = pets.value.findIndex(p => p.id === id)
    if (index !== -1) {
      pets.value[index] = { ...pets.value[index], ...data }
    }
    return data
  }

  async function deletePet(id: string) {
    await petsApi.delete(id)
    pets.value = pets.value.filter(p => p.id !== id)
    if (currentPetId.value === id) {
      currentPetId.value = pets.value[0]?.id || null
    }
  }

  return { 
    pets, currentPetId, currentPet, loading,
    fetchPets, addPet, updatePet, deletePet 
  }
})
```

**验证**: Store 类型正确

#### Task 5.3: 创建 Settings Store
创建 `src/stores/settings.ts`:
```typescript
import { defineStore } from 'pinia'
import { ref } from 'vue'

export const useSettingsStore = defineStore('settings', () => {
  const weightUnit = ref<'kg' | 'g' | 'lb'>('kg')
  const dateFormat = ref<string>('YYYY-MM-DD')
  const theme = ref<'light' | 'dark'>('light')

  function setWeightUnit(unit: 'kg' | 'g' | 'lb') {
    weightUnit.value = unit
    localStorage.setItem('weightUnit', unit)
  }

  function setTheme(newTheme: 'light' | 'dark') {
    theme.value = newTheme
    localStorage.setItem('theme', newTheme)
  }

  // 从 localStorage 恢复
  function restore() {
    const savedUnit = localStorage.getItem('weightUnit')
    if (savedUnit) weightUnit.value = savedUnit as any
    
    const savedTheme = localStorage.getItem('theme')
    if (savedTheme) theme.value = savedTheme as any
  }

  return { weightUnit, dateFormat, theme, setWeightUnit, setTheme, restore }
})
```

**验证**: Store 类型正确

---

### Wave 6: 基础布局

#### Task 6.1: 创建 Sidebar 组件
创建 `src/components/layout/Sidebar.vue`:
```vue
<script setup lang="ts">
import { computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import {
  HomeOutlined,
  UserOutlined,
  LineChartOutlined,
  CalendarOutlined,
  DollarOutlined,
  BellOutlined,
  PictureOutlined,
  SettingOutlined,
} from '@ant-design/icons-vue'

const route = useRoute()
const router = useRouter()

const menuItems = [
  { key: '/', icon: HomeOutlined, label: '首页' },
  { key: '/pets', icon: UserOutlined, label: '宠物档案' },
  { key: '/weight', icon: LineChartOutlined, label: '体重追踪' },
  { key: '/events', icon: CalendarOutlined, label: '健康事件' },
  { key: '/expenses', icon: DollarOutlined, label: '花费记录' },
  { key: '/reminders', icon: BellOutlined, label: '提醒事项' },
  { key: '/photos', icon: PictureOutlined, label: '照片相册' },
  { key: '/settings', icon: SettingOutlined, label: '设置' },
]

const selectedKeys = computed(() => [route.path])

function handleMenuClick({ key }: { key: string }) {
  router.push(key)
}
</script>

<template>
  <a-layout-sider width="240" theme="light">
    <div class="logo">
      <h2>Hay!Pet</h2>
    </div>
    <a-menu
      mode="inline"
      :selected-keys="selectedKeys"
      @click="handleMenuClick"
    >
      <a-menu-item v-for="item in menuItems" :key="item.key">
        <component :is="item.icon" />
        <span>{{ item.label }}</span>
      </a-menu-item>
    </a-menu>
  </a-layout-sider>
</template>

<style scoped>
.logo {
  height: 64px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-bottom: 1px solid #f0f0f0;
}

.logo h2 {
  margin: 0;
  color: var(--color-primary);
}
</style>
```

**验证**: Sidebar 渲染正常

#### Task 6.2: 创建主布局
创建 `src/components/layout/MainLayout.vue`:
```vue
<script setup lang="ts">
import Sidebar from './Sidebar.vue'
</script>

<template>
  <a-layout style="min-height: 100vh">
    <Sidebar />
    <a-layout>
      <a-layout-content style="padding: 24px">
        <router-view />
      </a-layout-content>
    </a-layout>
  </a-layout>
</template>
```

**验证**: 布局渲染正常

#### Task 6.3: 更新 App.vue
更新 `src/App.vue`:
```vue
<script setup lang="ts">
import MainLayout from '@/components/layout/MainLayout.vue'
</script>

<template>
  <a-config-provider>
    <MainLayout />
  </a-config-provider>
</template>
```

**验证**: 应用启动正常

---

### Wave 7: 占位页面

#### Task 7.1: 创建 LoginView
创建 `src/views/LoginView.vue`:
```vue
<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { message } from 'ant-design-vue'

const router = useRouter()
const authStore = useAuthStore()

const form = ref({
  email: '',
  password: '',
})

async function handleLogin() {
  try {
    await authStore.login(form.value.email, form.value.password)
    message.success('登录成功')
    router.push('/')
  } catch (error: any) {
    message.error(error.message || '登录失败')
  }
}
</script>

<template>
  <div class="login-container">
    <a-card title="Hay!Pet 登录" style="width: 400px">
      <a-form @finish="handleLogin" :model="form">
        <a-form-item name="email" :rules="[{ required: true, type: 'email' }]">
          <a-input v-model:value="form.email" placeholder="邮箱" />
        </a-form-item>
        <a-form-item name="password" :rules="[{ required: true }]">
          <a-input-password v-model:value="form.password" placeholder="密码" />
        </a-form-item>
        <a-form-item>
          <a-button type="primary" html-type="submit" block :loading="authStore.loading">
            登录
          </a-button>
        </a-form-item>
      </a-form>
    </a-card>
  </div>
</template>

<style scoped>
.login-container {
  height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
}
</style>
```

**验证**: 登录页面渲染正常

#### Task 7.2: 创建 HomeView
创建 `src/views/HomeView.vue`:
```vue
<script setup lang="ts">
import { ref } from 'vue'
import { usePetStore } from '@/stores/pet'

const petStore = usePetStore()
</script>

<template>
  <div>
    <a-page-header title="首页" sub-title="欢迎使用 Hay!Pet" />
    
    <a-row :gutter="16">
      <a-col :span="8">
        <a-card title="我的宠物">
          <p>宠物数量: {{ petStore.pets.length }}</p>
          <a-button type="primary" @click="$router.push('/pets')">
            管理宠物
          </a-button>
        </a-card>
      </a-col>
      <a-col :span="8">
        <a-card title="体重记录">
          <p>记录体重变化</p>
          <a-button @click="$router.push('/weight')">
            查看记录
          </a-button>
        </a-card>
      </a-col>
      <a-col :span="8">
        <a-card title="健康事件">
          <p>管理健康记录</p>
          <a-button @click="$router.push('/events')">
            查看事件
          </a-button>
        </a-card>
      </a-col>
    </a-row>
  </div>
</template>
```

**验证**: 首页渲染正常

#### Task 7.3: 创建其他占位页面
创建以下占位页面:
- `src/views/PetProfileView.vue`
- `src/views/WeightTrackingView.vue`
- `src/views/EventRecordsView.vue`
- `src/views/ExpenseTrackingView.vue`
- `src/views/RemindersView.vue`
- `src/views/PhotoAlbumView.vue`
- `src/views/SettingsView.vue`

每个页面只需基本结构:
```vue
<script setup lang="ts">
</script>

<template>
  <div>
    <a-page-header title="页面标题" />
    <a-card>
      <p>页面内容待实现</p>
    </a-card>
  </div>
</template>
```

**验证**: 所有页面可访问

---

### Wave 8: 测试配置

#### Task 8.1: 配置 Vitest
创建 `vitest.config.ts`:
```typescript
import { defineConfig } from 'vitest/config'
import vue from '@vitejs/plugin-vue'
import { resolve } from 'path'

export default defineConfig({
  plugins: [vue()],
  test: {
    environment: 'jsdom',
    globals: true,
  },
  resolve: {
    alias: {
      '@': resolve(__dirname, 'src'),
    },
  },
})
```

**验证**: Vitest 配置正确

#### Task 8.2: 创建测试示例
创建 `src/stores/__tests__/auth.test.ts`:
```typescript
import { describe, it, expect, beforeEach } from 'vitest'
import { setActivePinia, createPinia } from 'pinia'
import { useAuthStore } from '../auth'

describe('Auth Store', () => {
  beforeEach(() => {
    setActivePinia(createPinia())
  })

  it('初始状态', () => {
    const store = useAuthStore()
    expect(store.isLoggedIn).toBe(false)
    expect(store.user).toBeNull()
  })
})
```

**验证**: `npm run test` 通过

---

## 执行顺序

1. Wave 1: 项目初始化 (Task 1.1 - 1.4)
2. Wave 2: Design Token 系统 (Task 2.1 - 2.3)
3. Wave 3: 路由系统 (Task 3.1 - 3.2)
4. Wave 4: API 客户端 (Task 4.1 - 4.2)
5. Wave 5: 状态管理 (Task 5.1 - 5.3)
6. Wave 6: 基础布局 (Task 6.1 - 6.3)
7. Wave 7: 占位页面 (Task 7.1 - 7.3)
8. Wave 8: 测试配置 (Task 8.1 - 8.2)

## 验证清单

- [ ] `npm run dev` 启动成功 (端口 5173)
- [ ] 访问 `http://localhost:5173` 显示首页
- [ ] 点击侧边栏菜单切换页面正常
- [ ] 访问 `/login` 显示登录页面
- [ ] API 客户端封装正确
- [ ] Pinia Store 类型正确
- [ ] `npm run test` 通过
- [ ] `npm run typecheck` 通过
