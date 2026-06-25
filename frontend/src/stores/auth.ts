import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { authApi, type LoginRequest, type RegisterRequest } from '@/api/auth'
import { isDemoMode } from '@/api/client'

// Demo/Guest 统一用户
const DEMO_USER = {
  id: 'demo-user-001',
  email: 'demo@haypet.com',
  username: '游客体验',
  is_active: true,
  created_at: new Date().toISOString(),
}

export type AuthMode = 'demo' | 'real'

export const useAuthStore = defineStore('auth', () => {
  const user = ref<any>(null)
  const token = ref<string | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)
  const authMode = ref<AuthMode>('demo')

  const isLoggedIn = computed(() => !!token.value)
  const isDemo = computed(() => authMode.value === 'demo')

  // 初始化：自动检测模式
  function init() {
    const storedToken = localStorage.getItem('access_token')

    if (!storedToken || storedToken === 'demo-token') {
      // 无 token 或 demo token → Demo 模式
      enterDemoMode()
    } else {
      // 真实 token → 尝试恢复登录
      token.value = storedToken
      authMode.value = 'real'
      fetchCurrentUser()
    }
  }

  // 进入 Demo 模式（游客体验）
  function enterDemoMode() {
    authMode.value = 'demo'
    token.value = 'demo-token'
    user.value = { ...DEMO_USER }
    localStorage.setItem('access_token', 'demo-token')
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
    if (isDemoMode()) {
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

  // 登出 → 回到 Demo 模式
  function logout() {
    token.value = null
    user.value = null
    authMode.value = 'demo'
    localStorage.removeItem('access_token')
    localStorage.removeItem('refresh_token')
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
    login,
    register,
    logout,
    clearError,
    enterDemoMode,
    fetchCurrentUser,
  }
})
