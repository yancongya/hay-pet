import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { authApi, type LoginRequest, type RegisterRequest } from '@/api/auth'
import { isDemoMode } from '@/api/client'

// 游客账号配置
const GUEST_USER = {
  id: 'guest-user-001',
  email: 'guest@haypet.com',
  username: '游客体验',
  is_active: true,
  created_at: new Date().toISOString(),
}

// Demo 模式下的 Mock 用户
const DEMO_USER = {
  id: 'demo-user-001',
  email: 'demo@haypet.com',
  username: '演示用户',
  is_active: true,
  created_at: new Date().toISOString(),
}

export type AuthMode = 'demo' | 'guest' | 'real'

export const useAuthStore = defineStore('auth', () => {
  const user = ref<any>(null)
  const token = ref<string | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)
  const authMode = ref<AuthMode>('demo')

  const isLoggedIn = computed(() => !!token.value)
  const isDemo = computed(() => authMode.value === 'demo')
  const isGuest = computed(() => authMode.value === 'guest')

  // 初始化：自动检测模式
  function init() {
    const storedToken = localStorage.getItem('access_token')

    if (!storedToken || storedToken === 'demo-token') {
      // 无 token 或 demo token → Demo 模式
      enterDemoMode()
    } else if (storedToken.startsWith('guest-')) {
      // 游客 token → 游客模式
      enterGuestMode()
    } else {
      // 真实 token → 尝试恢复登录
      token.value = storedToken
      authMode.value = 'real'
      // 真实用户信息需要从 API 获取
      fetchCurrentUser()
    }
  }

  // 进入 Demo 模式
  function enterDemoMode() {
    authMode.value = 'demo'
    token.value = 'demo-token'
    user.value = { ...DEMO_USER }
    localStorage.setItem('access_token', 'demo-token')
  }

  // 进入游客模式
  function enterGuestMode() {
    authMode.value = 'guest'
    token.value = 'guest-token'
    user.value = { ...GUEST_USER }
    localStorage.setItem('access_token', 'guest-token')
  }

  // 获取当前用户信息（真实模式）
  async function fetchCurrentUser() {
    if (isDemoMode()) return

    try {
      const data = await authApi.getMe()
      user.value = data
    } catch {
      // token 无效，回到 demo 模式
      enterDemoMode()
    }
  }

  // 登录
  async function login(email: string, password: string) {
    loading.value = true
    error.value = null

    // Demo 模式：模拟登录
    if (isDemoMode() && !email.includes('@haypet.com')) {
      await new Promise(resolve => setTimeout(resolve, 500))
      token.value = 'demo-token'
      user.value = { ...DEMO_USER, email }
      authMode.value = 'demo'
      localStorage.setItem('access_token', 'demo-token')
      loading.value = false
      return { access_token: 'demo-token' }
    }

    try {
      const data = await authApi.login({ username: email, password })
      token.value = data.access_token
      authMode.value = 'real'
      localStorage.setItem('access_token', data.access_token)
      await fetchCurrentUser()
      return data
    } catch (err: any) {
      error.value = err.response?.data?.detail || '登录失败'
      throw err
    } finally {
      loading.value = false
    }
  }

  // 注册
  async function register(email: string, password: string, username?: string) {
    loading.value = true
    error.value = null

    // Demo 模式：模拟注册
    if (isDemoMode()) {
      await new Promise(resolve => setTimeout(resolve, 500))
      token.value = 'demo-token'
      user.value = { ...DEMO_USER, email, username: username || email.split('@')[0] }
      authMode.value = 'demo'
      localStorage.setItem('access_token', 'demo-token')
      loading.value = false
      return { access_token: 'demo-token' }
    }

    try {
      const data = await authApi.register({ username: username || email.split('@')[0], email, password })
      token.value = data.access_token
      authMode.value = 'real'
      localStorage.setItem('access_token', data.access_token)
      await fetchCurrentUser()
      return data
    } catch (err: any) {
      error.value = err.response?.data?.detail || '注册失败'
      throw err
    } finally {
      loading.value = false
    }
  }

  // 登出
  function logout() {
    token.value = null
    user.value = null
    authMode.value = 'demo'
    localStorage.removeItem('access_token')
    localStorage.removeItem('refresh_token')
    // 回到 Demo 模式
    enterDemoMode()
  }

  // 清除错误
  function clearError() {
    error.value = null
  }

  // 初始化
  init()

  return {
    user,
    token,
    loading,
    error,
    authMode,
    isLoggedIn,
    isDemo,
    isGuest,
    login,
    register,
    logout,
    clearError,
    enterDemoMode,
    enterGuestMode,
    fetchCurrentUser,
  }
})
