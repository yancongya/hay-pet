import client from './client'

export interface LoginRequest {
  username: string
  password: string
}

export interface RegisterRequest {
  username: string
  email: string
  password: string
}

export interface TokenResponse {
  access_token: string
  token_type?: string
}

export interface UserResponse {
  id: string
  username: string
  email: string
  is_active: boolean
  created_at: string
}

export const authApi = {
  login(data: LoginRequest): Promise<TokenResponse> {
    return client.post('/auth/login', data)
  },

  register(data: RegisterRequest): Promise<TokenResponse> {
    return client.post('/auth/register', data)
  },

  getMe(): Promise<UserResponse> {
    return client.get('/auth/me')
  },
}
