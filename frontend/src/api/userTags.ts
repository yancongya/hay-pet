import client from './client'

export type UserTagScope = 'photo' | 'event' | 'online_lesson'

export interface UserTag {
  id: string
  user_id: string
  scope: UserTagScope
  name: string
  normalized_name: string
  icon?: string | null
  color?: string | null
  sort: number
  enabled: boolean
  version: number
  created_at: string
  updated_at: string
  deleted_at?: string | null
}

export interface CreateUserTag {
  scope: UserTagScope
  name: string
  icon?: string | null
  color?: string | null
  sort?: number
  enabled?: boolean
}

export type UpdateUserTag = Partial<Omit<CreateUserTag, 'scope'> & { scope: UserTagScope }>

export const userTagsApi = {
  list(scope?: UserTagScope): Promise<UserTag[]> {
    return client.get('/tags', { params: scope ? { scope } : undefined })
  },
  create(data: CreateUserTag): Promise<UserTag> {
    return client.post('/tags', data)
  },
  update(id: string, data: UpdateUserTag): Promise<UserTag> {
    return client.put(`/tags/${id}`, data)
  },
  delete(id: string): Promise<void> {
    return client.delete(`/tags/${id}`)
  },
}
