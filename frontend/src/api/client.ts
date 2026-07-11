import axios from 'axios'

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

// 请求拦截器：自动附加 token
client.interceptors.request.use(
  (config) => {
    // 白名单路径跳过 demo 模式检查
    const isAuthRequest = AUTH_WHITELIST.some(path => config.url?.includes(path))
    
    if (!isAuthRequest && isDemoMode()) {
      return Promise.reject(new Error('DEMO_MODE_SKIP'))
    }

    const token = localStorage.getItem('access_token')
    if (token && token !== 'demo-token') {
      config.headers.Authorization = `Bearer ${token}`
    }
    if (config.data instanceof FormData) {
      delete config.headers['Content-Type']
    }
    return config
  },
  (error) => Promise.reject(error),
)

// 响应拦截器：处理 401 + token 刷新
let refreshPromise: Promise<string> | null = null

client.interceptors.response.use(
  (response) => response.data,
  async (error) => {
    // Demo 模式跳过
    if (error.message === 'DEMO_MODE_SKIP') {
      return Promise.reject(error)
    }

    const originalRequest = error.config
    const isAuthRequest = AUTH_WHITELIST.some(path => originalRequest.url?.includes(path))

    // 登录/注册失败不跳转，直接抛出错误
    if (isAuthRequest) {
      return Promise.reject(error)
    }

    if (error.response?.status === 401 && !originalRequest._retry) {
      originalRequest._retry = true
      const refreshToken = localStorage.getItem('refresh_token')

      if (refreshToken) {
        try {
          if (!refreshPromise) {
            refreshPromise = axios.post(`${API_BASE}/auth/refresh`, {
              refresh_token: refreshToken,
            }).then(({ data }) => {
              localStorage.setItem('access_token', data.access_token)
              return data.access_token
            }).finally(() => {
              refreshPromise = null
            })
          }

          const freshToken = await refreshPromise
          originalRequest.headers.Authorization = `Bearer ${freshToken}`
          return client.request(originalRequest)
        } catch {
          localStorage.removeItem('access_token')
          localStorage.removeItem('refresh_token')
          window.location.href = '/login'
        }
      } else {
        localStorage.removeItem('access_token')
        window.location.href = '/login'
      }
    }
    return Promise.reject(error)
  },
)

export default client
