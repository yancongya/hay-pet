import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { authApi, type LoginRequest, type RegisterRequest } from '@/api/auth'

// 开发模式：后端未启动时使用模拟登录
const DEV_MODE = true
const MOCK_USER = {
  id: 'dev-user-001',
  email: 'dev@haypet.com',
  display_name: '开发者',
}

export const useAuthStore = defineStore('auth', () => {
  const user = ref<any>(DEV_MODE ? MOCK_USER : null)
  const token = ref<string | null>(DEV_MODE ? 'dev-mock-token' : localStorage.getItem('access_token'))
  const loading = ref(false)
  const error = ref<string | null>(null)

  const isLoggedIn = computed(() => !!token.value)

  async function login(email: string, password: string) {
    loading.value = true
    error.value = null
    
    // 开发模式：模拟登录成功
    if (DEV_MODE) {
      await new Promise(resolve => setTimeout(resolve, 500))
      token.value = 'dev-mock-token'
      user.value = { ...MOCK_USER, email }
      localStorage.setItem('access_token', 'dev-mock-token')
      loading.value = false
      return { access_token: 'dev-mock-token', refresh_token: 'dev-mock-refresh' }
    }

    try {
      const data = await authApi.login({ email, password })
      token.value = data.access_token
      localStorage.setItem('access_token', data.access_token)
      localStorage.setItem('refresh_token', data.refresh_token)
      return data
    } catch (err: any) {
      error.value = err.response?.data?.detail || '登录失败'
      throw err
    } finally {
      loading.value = false
    }
  }

  async function register(email: string, password: string, displayName?: string) {
    loading.value = true
    error.value = null

    // 开发模式：模拟注册成功
    if (DEV_MODE) {
      await new Promise(resolve => setTimeout(resolve, 500))
      token.value = 'dev-mock-token'
      user.value = { ...MOCK_USER, email, display_name: displayName }
      localStorage.setItem('access_token', 'dev-mock-token')
      loading.value = false
      return { access_token: 'dev-mock-token', refresh_token: 'dev-mock-refresh' }
    }

    try {
      const data = await authApi.register({ email, password, display_name: displayName })
      token.value = data.access_token
      localStorage.setItem('access_token', data.access_token)
      localStorage.setItem('refresh_token', data.refresh_token)
      return data
    } catch (err: any) {
      error.value = err.response?.data?.detail || '注册失败'
      throw err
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

  function clearError() {
    error.value = null
  }

  return {
    user,
    token,
    loading,
    error,
    isLoggedIn,
    login,
    register,
    logout,
    clearError,
  }
})
