import { computed, ref } from 'vue'
import { defineStore } from 'pinia'
import client, { isDemoMode } from '@/api/client'
import { mediaApi, type MediaItem } from '@/api/media'
import { usePetStore } from '@/stores/pet'

export interface OnlineLessonEventMetadata {
  audio_id: string
  audio_name: string
  played_seconds: number
  loop_count: number
  completed: boolean
  stopped_reason: 'completed' | 'timer' | 'manual'
}

export interface OnlineLessonStats {
  totalAudio: number
  totalSessions: number
  totalSeconds: number
  activeDays: number
}

interface PlaybackEvent {
  pet_id: string
  record_type: string
  date: string
  metadata?: Record<string, unknown> | string
}

const DEMO_AUDIO: Record<string, MediaItem[]> = {
  default: [
    {
      id: 'lesson-demo-1',
      pet_id: 'default',
      name: '早安歌练习.mp3',
      url: '/defaults/lesson-demo-morning.mp3',
      type: 'audio',
      source: 'course',
      category: 'course_audio',
      tags: [],
      mime_type: 'audio/mpeg',
      size_bytes: 2480000,
      duration_seconds: 96,
      storage_key: 'demo/morning.mp3',
      is_favorite: false,
      created_at: '2026-07-01T08:00:00Z',
    },
  ],
}

function normalizeTags(tags: MediaItem['tags']): string[] {
  if (Array.isArray(tags)) return tags
  if (!tags) return []
  try {
    const parsed = JSON.parse(tags)
    return Array.isArray(parsed) ? parsed : []
  } catch {
    return []
  }
}

function normalizeMetadata(metadata: MediaItem['metadata']): Record<string, unknown> {
  if (!metadata) return {}
  if (typeof metadata === 'object') return metadata
  try {
    const parsed = JSON.parse(metadata)
    return parsed && typeof parsed === 'object' ? parsed : {}
  } catch {
    return {}
  }
}

function parseEventMetadata(metadata: unknown): Record<string, unknown> {
  if (!metadata) return {}
  if (typeof metadata === 'object') return metadata as Record<string, unknown>
  if (typeof metadata !== 'string') return {}
  try {
    const parsed = JSON.parse(metadata)
    return parsed && typeof parsed === 'object' ? parsed : {}
  } catch {
    return {}
  }
}

export const useOnlineLessonsStore = defineStore('onlineLessons', () => {
  const petStore = usePetStore()
  const loading = ref(false)
  const error = ref<string | null>(null)
  const audioItems = ref<MediaItem[]>([])
  const playbackEvents = ref<any[]>([])

  const currentAudio = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    const source = isDemoMode()
      ? (DEMO_AUDIO[petId] || DEMO_AUDIO.default).map(item => ({ ...item, pet_id: petId }))
      : audioItems.value.filter(item => item.pet_id === petId)
    return source
      .filter(item => item.type === 'audio' && item.category === 'course_audio')
      .map(item => ({
        ...item,
        tags: normalizeTags(item.tags),
        metadata: normalizeMetadata(item.metadata),
      }))
      .sort((a, b) => b.created_at.localeCompare(a.created_at))
  })

  const currentEvents = computed(() => {
    const petId = petStore.activePetId
    return playbackEvents.value
      .filter(event => event.pet_id === petId && event.record_type === 'online_lesson')
      .sort((a, b) => b.date.localeCompare(a.date))
  })

  const stats = computed<OnlineLessonStats>(() => {
    const days = new Set<string>()
    let totalSeconds = 0
    for (const event of currentEvents.value) {
      days.add(String(event.date).slice(0, 10))
      const metadata = parseEventMetadata(event.metadata)
      totalSeconds += Number(metadata.played_seconds || 0)
    }
    return {
      totalAudio: currentAudio.value.length,
      totalSessions: currentEvents.value.length,
      totalSeconds,
      activeDays: days.size,
    }
  })

  async function fetchAll(): Promise<void> {
    if (isDemoMode()) return
    const petId = petStore.activePetId
    if (!petId) return
    loading.value = true
    error.value = null
    try {
      const [media, eventsResponse] = await Promise.all([
        mediaApi.list(petId),
        client.get(`/pets/${petId}/events`),
      ])
      const events = eventsResponse as unknown as PlaybackEvent[]
      audioItems.value = [
        ...audioItems.value.filter(item => item.pet_id !== petId),
        ...media.filter(item => item.type === 'audio' && item.category === 'course_audio'),
      ]
      playbackEvents.value = [
        ...playbackEvents.value.filter(event => event.pet_id !== petId),
        ...events.filter((event: any) => event.record_type === 'online_lesson'),
      ]
    } catch (err: any) {
      error.value = err.message || '加载网课数据失败'
    } finally {
      loading.value = false
    }
  }

  async function uploadAudio(file: File, tagIds: string[] = []): Promise<MediaItem | null> {
    const petId = petStore.activePetId
    if (!petId) return null
    loading.value = true
    error.value = null
    try {
      if (isDemoMode()) {
        const item: MediaItem = {
          id: `lesson-${Date.now()}`,
          pet_id: petId,
          name: file.name,
          url: URL.createObjectURL(file),
          type: 'audio',
          source: 'course',
          category: 'course_audio',
          tags: tagIds,
          mime_type: file.type || 'audio/mpeg',
          size_bytes: file.size,
          storage_key: `demo/${file.name}`,
          is_favorite: false,
          created_at: new Date().toISOString(),
        }
        audioItems.value.unshift(item)
        return item
      }

      const uploaded = await mediaApi.upload(petId, file)
      const item = await mediaApi.create(petId, {
        name: uploaded.name,
        url: uploaded.url,
        type: 'audio',
        source: 'course',
        category: 'course_audio',
        tags: tagIds,
        mime_type: uploaded.mime_type,
        size_bytes: uploaded.size_bytes,
        storage_key: uploaded.storage_key,
        metadata: { origin: 'online_lessons' },
        is_favorite: false,
      })
      audioItems.value.unshift(item)
      return item
    } catch (err: any) {
      error.value = err.message || '上传音频失败'
      return null
    } finally {
      loading.value = false
    }
  }

  async function recordPlayback(audio: MediaItem, metadata: Omit<OnlineLessonEventMetadata, 'audio_id' | 'audio_name'>): Promise<void> {
    const petId = petStore.activePetId
    if (!petId) return
    const payloadMetadata: OnlineLessonEventMetadata = {
      audio_id: audio.id,
      audio_name: audio.name,
      ...metadata,
    }
    const minutes = Math.max(1, Math.round(payloadMetadata.played_seconds / 60))
    const data = {
      record_type: 'online_lesson',
      event_category: 'normal',
      description: `播放《${audio.name}》${minutes} 分钟`,
      date: new Date().toISOString(),
      notes: payloadMetadata.completed ? '网课播放完成' : '网课播放中止',
      metadata: payloadMetadata,
    }

    if (isDemoMode()) {
      playbackEvents.value.unshift({
        ...data,
        id: `lesson-event-${Date.now()}`,
        pet_id: petId,
        created_at: new Date().toISOString(),
      })
      return
    }

    const created = await client.post(`/pets/${petId}/events`, data)
    playbackEvents.value.unshift(created)
  }

  async function deleteAudio(id: string): Promise<void> {
    const petId = petStore.activePetId
    if (!petId) return
    if (!isDemoMode()) await mediaApi.delete(petId, id)
    audioItems.value = audioItems.value.filter(item => item.id !== id)
  }

  async function updateAudioTags(id: string, tagIds: string[]): Promise<void> {
    const item = audioItems.value.find(audio => audio.id === id)
    if (!item) return
    if (!isDemoMode()) await mediaApi.update(item.pet_id, id, { tags: tagIds })
    item.tags = tagIds
  }

  return {
    loading,
    error,
    currentAudio,
    currentEvents,
    stats,
    fetchAll,
    uploadAudio,
    recordPlayback,
    deleteAudio,
    updateAudioTags,
  }
})
