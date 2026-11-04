import client from './client'

const API_BASE = import.meta.env.VITE_API_BASE_URL || '/api/v1'

/** Resolve backend-managed uploads for both Vite dev and deployed same-origin builds. */
export function resolveMediaUrl(url?: string | null): string {
  if (!url) return ''
  if (/^(https?:|blob:|data:)/i.test(url)) return url
  if (!url.startsWith('/uploads/')) return url

  if (typeof window === 'undefined') return url
  try {
    return `${new URL(API_BASE, window.location.origin).origin}${url}`
  } catch {
    return url
  }
}

function normalizeMediaItem(item: MediaItem): MediaItem {
  return {
    ...item,
    url: resolveMediaUrl(item.url),
    thumbnail_url: resolveMediaUrl(item.thumbnail_url),
  }
}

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
  thumbnail_url?: string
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
    return client.post<never, MediaUploadResult>(`/pets/${petId}/media/upload`, form, {
      headers: { 'Content-Type': 'multipart/form-data' },
      timeout: 120000,
    })
  },

  async uploadInChunks(petId: string, file: File): Promise<MediaUploadResult> {
    const session = await client.post<never, { id: string; chunk_size: number; received: number[] }>(`/pets/${petId}/media/upload-sessions`, {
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
    return client.post<never, MediaUploadResult>(`/pets/${petId}/media/upload-sessions/${session.id}/complete`)
  },

  list(petId: string): Promise<MediaItem[]> {
    return client.get<never, MediaItem[]>(`/pets/${petId}/photos`).then(items => items.map(normalizeMediaItem))
  },

  create(petId: string, data: Partial<MediaItem>): Promise<MediaItem> {
    return client.post<never, MediaItem>(`/pets/${petId}/photos`, data).then(normalizeMediaItem)
  },

  update(petId: string, id: string, data: Partial<MediaItem>): Promise<MediaItem> {
    return client.put<never, MediaItem>(`/pets/${petId}/photos/${id}`, data).then(normalizeMediaItem)
  },

  delete(petId: string, id: string): Promise<void> {
    return client.delete(`/pets/${petId}/photos/${id}`)
  },
}
