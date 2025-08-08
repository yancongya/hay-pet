import { createClient } from '@supabase/supabase-js'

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
    // 统一创建客户端实例，避免多实例警告
    supabase = createClient(supabaseUrl, supabaseAnonKey, {
      auth: {
        autoRefreshToken: true,
        persistSession: true,
        detectSessionInUrl: true
      }
    })
  } else {

    // 创建一个模拟的supabase对象用于开发
    const mockUser = { id: 'mock-user-id', email: 'test@example.com' }
    const mockPets = [
      {
        id: 'mock-pet-1',
        name: '小白',
        type: '猫',
        species: '英短',
        user_id: 'mock-user-id',
        gender: 'female',
        birth_date: '2022-01-01',
        avatar_url: null,
        created_at: '2024-01-01T00:00:00Z',
        updated_at: '2024-01-01T00:00:00Z',
        latest_weight_kg: 4500
      },
      {
        id: 'mock-pet-2',
        name: '小黑',
        type: '狗',
        species: '金毛',
        user_id: 'mock-user-id',
        gender: 'male',
        birth_date: '2021-06-15',
        avatar_url: null,
        created_at: '2024-01-01T00:00:00Z',
        updated_at: '2024-01-01T00:00:00Z',
        latest_weight_kg: 28000
      }
    ]
    
    supabase = {
      supabaseUrl: supabaseUrl,
      supabaseKey: supabaseAnonKey,
      auth: {
        getUser: () => Promise.resolve({ data: { user: mockUser }, error: null }),
        getSession: () => Promise.resolve({ data: { session: { access_token: 'mock-token' } }, error: null }),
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
  
          return Promise.resolve({ data: data, error: null })
        },
        update: (data) => ({
          eq: (column, value) => {

            return Promise.resolve({ data: [data], error: null })
          }
        }),
        delete: () => ({
          eq: (column, value) => {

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
    {
      id: 'mock-pet-1',
      name: '小白',
      type: '猫',
      species: '英短',
      user_id: 'mock-user-id',
      gender: 'female',
      birth_date: '2022-01-01',
      avatar_url: null,
      created_at: '2024-01-01T00:00:00Z',
      updated_at: '2024-01-01T00:00:00Z',
      latest_weight_kg: 4500
    },
    {
      id: 'mock-pet-2',
      name: '小黑',
      type: '狗',
      species: '金毛',
      user_id: 'mock-user-id',
      gender: 'male',
      birth_date: '2021-06-15',
      avatar_url: null,
      created_at: '2024-01-01T00:00:00Z',
      updated_at: '2024-01-01T00:00:00Z',
      latest_weight_kg: 28000
    }
  ]
  
  supabase = {
    supabaseUrl: supabaseUrl,
    supabaseKey: supabaseAnonKey,
    auth: {
      getUser: () => Promise.resolve({ data: { user: mockUser }, error: null }),
      getSession: () => Promise.resolve({ data: { session: { access_token: 'mock-token' } }, error: null }),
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

        return Promise.resolve({ data: data, error: null })
      },
      update: (data) => ({
        eq: (column, value) => {

          return Promise.resolve({ data: [data], error: null })
        }
      }),
      delete: () => ({
        eq: (column, value) => {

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

export { supabase }