import client from './client'

export interface MediaUploadResult {
  name: string
  url: string
  type: 'image' | 'video' | 'audio'
  mime_type: string
  size_bytes: number
  storage_key: string
  thumbnail_url?: string
  thumbnail_storage_key?: string
  original_size_bytes?: number
  compressed?: boolean
  width?: number
  height?: number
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
  async upload(petId: string, file: File): Promise<MediaUploadResult> {
    if (file.size > 8 * 1024 * 1024) {
      return this.uploadInChunks(petId, file)
    }
    const form = new FormData()
    form.append('file', file)
    return client.post(`/pets/${petId}/media/upload`, form, {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 120000,
    })
  },

  async uploadInChunks(petId: string, file: File): Promise<MediaUploadResult> {
    const session = await client.post(`/pets/${petId}/media/upload-sessions`, {
      filename: file.name,
      content_type: file.type || 'application/octet-stream',
      size_bytes: file.size,
    }) as { id: string; chunk_size: number; received: number[] }
    const received = new Set(session.received)
    const chunks = Math.ceil(file.size / session.chunk_size)
    for (let index = 0; index < chunks; index += 1) {
      if (received.has(index)) continue
      const chunk = file.slice(index * session.chunk_size, Math.min(file.size, (index + 1) * session.chunk_size))
      await client.put(
        `/pets/${petId}/media/upload-sessions/${session.id}/chunks/${index}`,
        chunk,
        { headers: { 'Content-Type': 'application/octet-stream' }, timeout: 120000 },
      )
    }
    return client.post(`/pets/${petId}/media/upload-sessions/${session.id}/complete`)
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
