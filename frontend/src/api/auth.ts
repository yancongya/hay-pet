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

export interface UserResponse {
  id: string
  username: string
  email: string
  is_active: boolean
  is_admin: boolean
  is_enabled: boolean
  created_at: string
}

export interface AuthTokenResponse {
  access_token: string
  token_type: string
  user: UserResponse
}

export interface PasswordChangeRequest {
  old_password: string
  new_password: string
}

export interface MemberCreateRequest {
  username: string
  email: string
  password: string
  is_admin?: boolean
}

export interface MemberUpdateRequest {
  is_admin?: boolean
  is_enabled?: boolean
}

export const authApi = {
  login(data: LoginRequest): Promise<AuthTokenResponse> {
    return client.post('/auth/login', data)
  },

  register(data: RegisterRequest): Promise<AuthTokenResponse> {
    return client.post('/auth/register', data)
  },

  getMe(): Promise<UserResponse> {
    return client.get('/auth/me')
  },

  changePassword(data: PasswordChangeRequest): Promise<{ message: string }> {
    return client.post('/auth/change-password', data)
  },

  resetMemberPassword(memberId: string, newPassword: string): Promise<{ message: string }> {
    return client.post(`/auth/members/${memberId}/password`, { new_password: newPassword })
  },

  listMembers(): Promise<UserResponse[]> {
    return client.get('/auth/members')
  },

  createMember(data: MemberCreateRequest): Promise<UserResponse> {
    return client.post('/auth/members', data)
  },

  updateMember(memberId: string, data: MemberUpdateRequest): Promise<UserResponse> {
    return client.patch(`/auth/members/${memberId}`, data)
  },

  deleteMember(memberId: string): Promise<{ message: string }> {
    return client.delete(`/auth/members/${memberId}`)
  },
}
