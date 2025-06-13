import { createApp } from 'vue'
import { createClient } from '@supabase/supabase-js'
import ElementPlus from 'element-plus'
import 'element-plus/dist/index.css'
import './style.css'
import App from './App.vue'
import router from './router' // 导入路由
import { initSettings, globalSettings } from './utils/settings' // 导入设置初始化函数和全局设置

// Supabase配置 - 需要替换为实际的URL和密钥
const supabaseUrl = import.meta.env.VITE_SUPABASE_URL || 'https://placeholder.supabase.co'
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY || 'placeholder_anon_key'

// 开发环境下使用代理URL来解决CORS问题
const isDev = import.meta.env.DEV

// 验证URL格式
let supabase
try {
  // 检查是否为有效的URL格式
  if (supabaseUrl.startsWith('http') && supabaseUrl.includes('supabase')) {
    // 在开发环境中使用代理
    if (isDev) {
      // 直接使用原始URL，不使用代理
      supabase = createClient(supabaseUrl, supabaseAnonKey, {
        auth: {
          autoRefreshToken: true,
          persistSession: true,
          detectSessionInUrl: true
        }
      })
    } else {
      // 生产环境直接使用原始URL
      supabase = createClient(supabaseUrl, supabaseAnonKey)
    }
  } else {
    console.warn('Supabase配置无效，使用模拟模式')
    // 创建一个模拟的supabase对象用于开发
    const mockUser = { id: 'mock-user-id', email: 'test@example.com' }
    const mockPets = [
      { id: 'mock-pet-1', name: '小白', species: '猫', user_id: 'mock-user-id' },
      { id: 'mock-pet-2', name: '小黑', species: '狗', user_id: 'mock-user-id' }
    ]
    
    supabase = {
      auth: {
        getUser: () => Promise.resolve({ data: { user: mockUser }, error: null }),
        signInWithPassword: () => Promise.resolve({ data: { user: mockUser }, error: null }),
        signUp: () => Promise.resolve({ data: { user: mockUser }, error: null }),
        signOut: () => Promise.resolve({ error: null }),
        onAuthStateChange: () => {}
      },
      from: (table) => ({
        select: (columns) => ({
          eq: (column, value) => ({
            order: (orderColumn, options) => {
              if (table === 'pets') {
                return Promise.resolve({ data: mockPets, error: null })
              }
              return Promise.resolve({ data: [], error: null })
            }
          }),
          data: table === 'pets' ? mockPets : [],
          error: null
        }),
        insert: (data) => {
          console.log(`模拟插入到 ${table}:`, data)
          return Promise.resolve({ data: data, error: null })
        },
        update: (data) => ({
          eq: (column, value) => {
            console.log(`模拟更新 ${table}:`, data)
            return Promise.resolve({ data: [data], error: null })
          }
        }),
        delete: () => ({
          eq: (column, value) => {
            console.log(`模拟删除 ${table}`)
            return Promise.resolve({ data: [], error: null })
          }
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
  const mockUser = { id: 'mock-user-id', email: 'test@example.com' }
  const mockPets = [
    { id: 'mock-pet-1', name: '小白', species: '猫', user_id: 'mock-user-id' },
    { id: 'mock-pet-2', name: '小黑', species: '狗', user_id: 'mock-user-id' }
  ]
  
  supabase = {
    auth: {
      getUser: () => Promise.resolve({ data: { user: mockUser }, error: null }),
      signInWithPassword: () => Promise.resolve({ data: { user: mockUser }, error: null }),
      signUp: () => Promise.resolve({ data: { user: mockUser }, error: null }),
      signOut: () => Promise.resolve({ error: null }),
      onAuthStateChange: () => {}
    },
    from: (table) => ({
      select: (columns) => ({
        eq: (column, value) => ({
          order: (orderColumn, options) => {
            if (table === 'pets') {
              return Promise.resolve({ data: mockPets, error: null })
            }
            return Promise.resolve({ data: [], error: null })
          }
        }),
        data: table === 'pets' ? mockPets : [],
        error: null
      }),
      insert: (data) => {
        console.log(`模拟插入到 ${table}:`, data)
        return Promise.resolve({ data: data, error: null })
      },
      update: (data) => ({
        eq: (column, value) => {
          console.log(`模拟更新 ${table}:`, data)
          return Promise.resolve({ data: [data], error: null })
        }
      }),
      delete: () => ({
        eq: (column, value) => {
          console.log(`模拟删除 ${table}`)
          return Promise.resolve({ data: [], error: null })
        }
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
app.provide('globalSettings', globalSettings)

app.use(router) // 使用路由

app.mount('#app')