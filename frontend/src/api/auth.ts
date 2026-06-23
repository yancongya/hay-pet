import client from './client'

export interface LoginRequest {
  email: string
  password: string
}

export interface RegisterRequest {
  email: string
  password: string
  display_name?: string
}

export interface TokenResponse {
  access_token: string
  refresh_token: string
  token_type: string
}

export const authApi = {
  login(data: LoginRequest): Promise<TokenResponse> {
    return client.post('/auth/login', data)
  },

  register(data: RegisterRequest): Promise<TokenResponse> {
    return client.post('/auth/register', data)
  },

  refresh(refreshToken: string): Promise<TokenResponse> {
    return client.post('/auth/refresh', { refresh_token: refreshToken })
  },

  logout() {
    return client.post('/auth/logout')
  },
}
