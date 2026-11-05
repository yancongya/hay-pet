import axios, { type InternalAxiosRequestConfig } from 'axios'

// Demo 模式检测
export function isDemoMode(): boolean {
  const token = localStorage.getItem('access_token')
  return !token || token === 'demo-token' || token.startsWith('dev-mock-')
}

// API 基础 URL（可通过环境变量配置）
const API_BASE = import.meta.env.VITE_API_BASE_URL || '/api/v1'

const client = axios.create({
  baseURL: API_BASE,
  timeout: 10000,
  headers: {
    'Content-Type': 'application/json',
  },
})

// 不需要认证的白名单路径
const AUTH_WHITELIST = [
  '/auth/login',
  '/auth/register',
  '/auth/refresh',
  '/ai-chat/chat',
  '/pet-config',
]

interface SessionRequestConfig extends InternalAxiosRequestConfig {
  _retry?: boolean
  _sessionBound?: boolean
  _sessionToken?: string | null
}

type SessionListener = (previousToken: string | null, nextToken: string | null) => void
const sessionListeners = new Set<SessionListener>()

export function onSessionTokenChange(listener: SessionListener) {
  sessionListeners.add(listener)
  return () => { sessionListeners.delete(listener) }
}

export function isInvalidSessionError(error: unknown): boolean {
  const response = (error as { response?: { status?: number; data?: { detail?: unknown } } } | null)?.response
  return response?.status === 401 ||
    (response?.status === 403 && response.data?.detail === '账号已被禁用')
}

export function setSessionToken(nextToken: string | null) {
  replaceSessionToken(localStorage.getItem('access_token'), nextToken)
}

function replaceSessionToken(expectedToken: string | null, nextToken: string | null): boolean {
  if (localStorage.getItem('access_token') !== expectedToken) return false
  if (nextToken) {
    localStorage.setItem('access_token', nextToken)
  } else {
    localStorage.removeItem('access_token')
    localStorage.removeItem('refresh_token')
    localStorage.removeItem('demo_username')
  }
  sessionListeners.forEach(listener => listener(expectedToken, nextToken))
  return true
}

function invalidateSession(expectedToken: string) {
  if (replaceSessionToken(expectedToken, null)) window.location.href = '/login'
}

// 请求拦截器：自动附加 token
client.interceptors.request.use(
  (config) => {
    const request = config as SessionRequestConfig
    const token = localStorage.getItem('access_token')
    // A queued retry must never be re-authorized as a newly logged-in account.
    if ((request._retry || request._sessionBound) && request._sessionToken !== token) {
      return Promise.reject(new axios.CanceledError('Session changed', config))
    }
    // 白名单路径跳过 demo 模式检查
    const isAuthRequest = AUTH_WHITELIST.some(path => config.url?.includes(path))
    
    if (!isAuthRequest && isDemoMode()) {
      return Promise.reject(new Error('DEMO_MODE_SKIP'))
    }

    request._sessionToken = token && token !== 'demo-token' ? token : null
    if (token && token !== 'demo-token') {
      config.headers.Authorization = `Bearer ${token}`
    } else {
      delete config.headers.Authorization
    }
    if (config.data instanceof FormData) {
      delete config.headers['Content-Type']
    }
    return config
  },
  (error) => Promise.reject(error),
)

// 响应拦截器：处理 401 + token 刷新
let refreshRequest: {
  token: string
  refreshToken: string
  promise: Promise<string | null>
} | null = null

client.interceptors.response.use(
  (response) => response.data,
  async (error) => {
    // Demo 模式跳过
    if (error.message === 'DEMO_MODE_SKIP') {
      return Promise.reject(error)
    }

    const originalRequest = error.config as SessionRequestConfig | undefined
    if (!originalRequest || !isInvalidSessionError(error)) return Promise.reject(error)

    const pathname = new URL(originalRequest.url ?? '', 'http://localhost').pathname.replace(/\/+$/, '')
    const isAuthRequest = ['/auth/login', '/auth/register', '/auth/refresh'].some(path => pathname.endsWith(path))

    // 登录/注册失败不跳转，直接抛出错误
    if (isAuthRequest) {
      return Promise.reject(error)
    }

    const requestToken = originalRequest._sessionToken
    if (!requestToken || requestToken !== localStorage.getItem('access_token')) {
      return Promise.reject(error)
    }

    if (error.response?.status === 401 && !originalRequest._retry) {
      originalRequest._retry = true
      const refreshToken = localStorage.getItem('refresh_token')

      if (refreshToken) {
        try {
          if (!refreshRequest || refreshRequest.token !== requestToken || refreshRequest.refreshToken !== refreshToken) {
            const promise: Promise<string | null> = axios.post(`${API_BASE}/auth/refresh`, {
              refresh_token: refreshToken,
            }).then(({ data }) => {
              const freshToken = data.access_token
              if (typeof freshToken !== 'string' || !freshToken) throw new Error('Invalid refresh response')
              return replaceSessionToken(requestToken, freshToken) ? freshToken : null
            }).finally(() => {
              if (refreshRequest?.promise === promise) refreshRequest = null
            })
            refreshRequest = { token: requestToken, refreshToken, promise }
          }

          const freshToken = await refreshRequest.promise
          if (!freshToken || localStorage.getItem('access_token') !== freshToken) return Promise.reject(error)
          originalRequest._sessionToken = freshToken
          originalRequest.headers.Authorization = `Bearer ${freshToken}`
          return client.request(originalRequest)
        } catch (refreshError) {
          if (isInvalidSessionError(refreshError)) invalidateSession(requestToken)
          return Promise.reject(refreshError)
        }
      }
    }
    invalidateSession(requestToken)
    return Promise.reject(error)
  },
)

export default client
