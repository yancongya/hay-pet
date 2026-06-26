import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { authApi } from '@/api/auth'
import type { UserResponse } from '@/api/auth'
import { isDemoMode } from '@/api/client'

export type AuthMode = 'demo' | 'real' | 'none'

export const useAuthStore = defineStore('auth', () => {
  const user = ref<UserResponse | null>(null)
  const token = ref<string | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)
  const authMode = ref<AuthMode>('none')

  const isLoggedIn = computed(() => !!token.value)
  const isDemo = computed(() => authMode.value === 'demo')
  const isReal = computed(() => authMode.value === 'real')
  const isAdmin = computed(() => user.value?.is_admin === true)

  function init() {
    const storedToken = localStorage.getItem('access_token')

    if (!storedToken) {
      authMode.value = 'none'
      return
    }

    if (storedToken === 'demo-token') {
      const savedName = localStorage.getItem('demo_username') || undefined
      enterDemoMode(savedName)
    } else {
      token.value = storedToken
      authMode.value = 'real'
      fetchCurrentUser()
    }
  }

  function enterDemoMode(displayName?: string) {
    const name = displayName?.trim() || '游客体验'
    authMode.value = 'demo'
    token.value = 'demo-token'
    user.value = {
      id: `demo-${Date.now()}`,
      email: `demo-${Date.now()}@haypet.local`,
      username: name,
      is_active: true,
      is_admin: false,
      is_enabled: true,
      created_at: new Date().toISOString(),
    }
    localStorage.setItem('access_token', 'demo-token')
    localStorage.setItem('demo_username', name)
  }

  async function fetchCurrentUser() {
    if (isDemoMode()) return

    try {
      const data = await authApi.getMe()
      user.value = data
    } catch (err: any) {
      // 只在 401 时登出，网络错误不清除登录状态
      if (err.response?.status === 401) {
        logout()
      }
    }
  }

  async function login(username: string, password: string) {
    loading.value = true
    error.value = null

    try {
      const data = await authApi.login({ username, password })
      token.value = data.access_token
      user.value = data.user
      authMode.value = 'real'
      localStorage.setItem('access_token', data.access_token)
      return data
    } catch (err: any) {
      const msg = err.response?.data?.detail || 'Login failed'
      error.value = msg
      throw new Error(msg)
    } finally {
      loading.value = false
    }
  }

  async function register(username: string, email: string, password: string) {
    loading.value = true
    error.value = null

    try {
      const data = await authApi.register({ username, email, password })
      token.value = data.access_token
      user.value = data.user
      authMode.value = 'real'
      localStorage.setItem('access_token', data.access_token)
      return data
    } catch (err: any) {
      const msg = err.response?.data?.detail || 'Registration failed'
      error.value = msg
      throw new Error(msg)
    } finally {
      loading.value = false
    }
  }

  function logout() {
    token.value = null
    user.value = null
    authMode.value = 'none'
    localStorage.removeItem('access_token')
    localStorage.removeItem('refresh_token')
    localStorage.removeItem('demo_username')
  }

  function clearError() {
    error.value = null
  }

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
    isAdmin,
    login,
    register,
    logout,
    clearError,
    enterDemoMode,
    fetchCurrentUser,
  }
})
