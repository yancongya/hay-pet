import { createApp } from 'vue'
import { createClient } from '@supabase/supabase-js'
import ElementPlus from 'element-plus'
import 'element-plus/dist/index.css'
import './style.css'
import App from './App.vue'
import router from './router' // 导入路由
import { initSettings } from './utils/settings' // 导入设置初始化函数

// Supabase配置 - 需要替换为实际的URL和密钥
const supabaseUrl = import.meta.env.VITE_SUPABASE_URL || 'https://placeholder.supabase.co'
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY || 'placeholder_anon_key'

// 验证URL格式
let supabase
try {
  // 检查是否为有效的URL格式
  if (supabaseUrl.startsWith('http') && supabaseUrl.includes('supabase')) {
    supabase = createClient(supabaseUrl, supabaseAnonKey)
  } else {
    console.warn('Supabase配置无效，使用模拟模式')
    // 创建一个模拟的supabase对象用于开发
    supabase = {
      auth: {
        getUser: () => Promise.resolve({ data: { user: null }, error: null }),
        signInWithPassword: () => Promise.resolve({ data: { user: null }, error: { message: '请配置Supabase' } }),
        signUp: () => Promise.resolve({ data: { user: null }, error: { message: '请配置Supabase' } }),
        signOut: () => Promise.resolve({ error: null })
      },
      from: () => ({
        select: () => ({
          eq: () => ({
            order: () => Promise.resolve({ data: [], error: null })
          }),
          data: [],
          error: null
        }),
        insert: () => ({
          select: () => Promise.resolve({ data: [], error: null })
        }),
        update: () => ({
          eq: () => Promise.resolve({ data: [], error: null })
        }),
        delete: () => ({
          eq: () => Promise.resolve({ data: [], error: null })
        })
      }),
      storage: {
        from: () => ({
          upload: () => Promise.resolve({ data: null, error: { message: '请配置Supabase' } }),
          getPublicUrl: () => ({ data: { publicUrl: '' } })
        })
      }
    }
  }
} catch (error) {
  console.error('Supabase初始化失败:', error)
  // 使用模拟对象
  supabase = {
    auth: {
      getUser: () => Promise.resolve({ data: { user: null }, error: null }),
      signInWithPassword: () => Promise.resolve({ data: { user: null }, error: { message: '请配置Supabase' } }),
      signUp: () => Promise.resolve({ data: { user: null }, error: { message: '请配置Supabase' } }),
      signOut: () => Promise.resolve({ error: null })
    },
    from: () => ({
      select: () => ({
        eq: () => ({
          order: () => Promise.resolve({ data: [], error: null })
        }),
        data: [],
        error: null
      }),
      insert: () => ({
        select: () => Promise.resolve({ data: [], error: null })
      }),
      update: () => ({
        eq: () => Promise.resolve({ data: [], error: null })
      }),
      delete: () => ({
        eq: () => Promise.resolve({ data: [], error: null })
      })
    }),
    storage: {
      from: () => ({
        upload: () => Promise.resolve({ data: null, error: { message: '请配置Supabase' } }),
        getPublicUrl: () => ({ data: { publicUrl: '' } })
      })
    }
  }
}

// 初始化全局设置
initSettings()

const app = createApp(App)

// 注册Element Plus
app.use(ElementPlus)

// 提供Supabase实例给所有组件
app.provide('supabase', supabase)

// 提供全局设置给所有组件
app.use(router) // 使用路由

app.mount('#app')