import client from './client'

export interface MediaUploadResult {
  name: string
  url: string
  type: 'image' | 'video' | 'audio'
  mime_type: string
  size_bytes: number
  storage_key: string
}

export interface MediaItem {
  id: string
  pet_id: string
  name: string
  url: string
  type: 'image' | 'video' | 'audio'
  source: string
  record_id?: string
  record_type?: string
  category?: string
  tags?: string[] | string
  mime_type?: string
  size_bytes?: number
  duration_seconds?: number
  storage_key?: string
  metadata?: Record<string, unknown> | string
  is_favorite: boolean
  taken_at?: string
  created_at: string
}

export const mediaApi = {
  upload(petId: string, file: File): Promise<MediaUploadResult> {
    const form = new FormData()
    form.append('file', file)
    return client.post(`/pets/${petId}/media/upload`, form, {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 120000,
    })
  },

  list(petId: string): Promise<MediaItem[]> {
    return client.get(`/pets/${petId}/photos`)
  },

  create(petId: string, data: Partial<MediaItem>): Promise<MediaItem> {
    return client.post(`/pets/${petId}/photos`, data)
  },

  update(petId: string, id: string, data: Partial<MediaItem>): Promise<MediaItem> {
    return client.put(`/pets/${petId}/photos/${id}`, data)
  },

  delete(petId: string, id: string): Promise<void> {
    return client.delete(`/pets/${petId}/photos/${id}`)
  },
}
