import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { authApi } from '@/api/auth'
import { isDemoMode } from '@/api/client'

// Demo 用户配置
const DEMO_USER = {
  id: 'demo-user-001',
  email: 'demo@haypet.com',
  username: '游客体验',
  is_active: true,
  created_at: new Date().toISOString(),
}

export type AuthMode = 'demo' | 'real' | 'none'

export const useAuthStore = defineStore('auth', () => {
  const user = ref<any>(null)
  const token = ref<string | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)
  const authMode = ref<AuthMode>('none')

  const isLoggedIn = computed(() => !!token.value)
  const isDemo = computed(() => authMode.value === 'demo')
  const isReal = computed(() => authMode.value === 'real')

  // 初始化：恢复登录状态
  function init() {
    const storedToken = localStorage.getItem('access_token')

    if (!storedToken) {
      // 未登录 → 显示登录页
      authMode.value = 'none'
      return
    }

    if (storedToken === 'demo-token') {
      // Demo token → 恢复 Demo 模式
      enterDemoMode()
    } else {
      // 真实 token → 尝试恢复
      token.value = storedToken
      authMode.value = 'real'
      fetchCurrentUser()
    }
  }

  // 游客体验（Demo 模式）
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
      // token 无效，清除登录状态
      logout()
    }
  }

  // 登录
  async function login(username: string, password: string) {
    loading.value = true
    error.value = null

    try {
      const data = await authApi.login({ username, password })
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
  async function register(username: string, email: string, password: string) {
    loading.value = true
    error.value = null

    try {
      const data = await authApi.register({ username, email, password })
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
    authMode.value = 'none'
    localStorage.removeItem('access_token')
    localStorage.removeItem('refresh_token')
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
    isReal,
    login,
    register,
    logout,
    clearError,
    enterDemoMode,
    fetchCurrentUser,
  }
})
