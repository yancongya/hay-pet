import { defineStore } from 'pinia'
import { ref, computed, onScopeDispose, watch } from 'vue'
import { authApi } from '@/api/auth'
import type { UserResponse } from '@/api/auth'
import { isDemoMode, isInvalidSessionError, onSessionTokenChange, setSessionToken } from '@/api/client'
import { bindMediaSession, clearMediaAccess } from '@/api/mediaAccess'

export type AuthMode = 'demo' | 'real' | 'none'

export const useAuthStore = defineStore('auth', () => {
  const user = ref<UserResponse | null>(null)
  const token = ref<string | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)
  const authMode = ref<AuthMode>('none')
  let sessionGeneration = 0
  const accountSession = ref(0)

  watch([token, () => user.value?.id], clearMediaAccess, { flush: 'sync' })
  onScopeDispose(bindMediaSession(() => token.value))

  onScopeDispose(onSessionTokenChange((previousToken, nextToken) => {
    if (token.value !== previousToken) return
    token.value = nextToken
    if (!nextToken) {
      sessionGeneration++
      accountSession.value++
      user.value = null
      authMode.value = 'none'
    }
  }))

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
    sessionGeneration++
    accountSession.value++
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
    setSessionToken('demo-token')
    localStorage.setItem('demo_username', name)
  }

  async function fetchCurrentUser() {
    if (isDemoMode() || !token.value || token.value !== localStorage.getItem('access_token')) return
    const requestToken = token.value
    const generation = sessionGeneration
    // Refresh may rotate the token in this session; login/logout starts a new one.
    const isCurrentSession = () => generation === sessionGeneration &&
      !!token.value && token.value === localStorage.getItem('access_token')

    try {
      const data = await authApi.getMe()
      if (isCurrentSession()) user.value = data
    } catch (err: any) {
      const failedToken = err?.config?._sessionToken ?? requestToken
      if (isCurrentSession() && failedToken === token.value && isInvalidSessionError(err)) {
        logout()
      }
    }
  }

  async function login(username: string, password: string) {
    loading.value = true
    error.value = null

    try {
      const data = await authApi.login({ username, password })
      sessionGeneration++
      accountSession.value++
      token.value = data.access_token
      user.value = data.user
      authMode.value = 'real'
      localStorage.removeItem('refresh_token')
      setSessionToken(data.access_token)
      return data
    } catch (err: any) {
      const msg = err.response?.data?.detail || '登录失败，请稍后重试'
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
      sessionGeneration++
      accountSession.value++
      token.value = data.access_token
      user.value = data.user
      authMode.value = 'real'
      localStorage.removeItem('refresh_token')
      setSessionToken(data.access_token)
      return data
    } catch (err: any) {
      const msg = err.response?.data?.detail || '注册失败，请稍后重试'
      error.value = msg
      throw new Error(msg)
    } finally {
      loading.value = false
    }
  }

  function logout() {
    sessionGeneration++
    accountSession.value++
    token.value = null
    user.value = null
    authMode.value = 'none'
    setSessionToken(null)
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
    accountSession,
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
