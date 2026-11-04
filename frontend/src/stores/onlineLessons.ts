import { computed, ref, watch } from 'vue'
import { defineStore } from 'pinia'
import client from '@/api/client'
import { mediaApi, type MediaItem } from '@/api/media'
import type { EventRecord as PlaybackEvent } from '@/api/events'
import { usePetStore } from '@/stores/pet'
import { useAuthStore } from '@/stores/auth'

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
  const auth = useAuthStore()
  const pendingLoads = ref(0)
  const loading = computed(() => pendingLoads.value > 0)
  const error = ref<string | null>(null)
  const audioItems = ref<MediaItem[]>([])
  const playbackEvents = ref<PlaybackEvent[]>([])
  let sessionGeneration = 0
  let fetchSequence = 0
  const latestFetch = new Map<string, number>()
  const latestLoad = new Map<string, Promise<void>>()
  const catalogRevision = new Map<string, number>()
  const isDemoMode = () => auth.isDemo && auth.token === 'demo-token'

  watch([() => auth.user?.id, () => auth.token, () => auth.isReal], () => {
    sessionGeneration++
    audioItems.value = []
    playbackEvents.value = []
    pendingLoads.value = 0
    error.value = null
    latestFetch.clear()
    latestLoad.clear()
    catalogRevision.clear()
  }, { flush: 'sync' })

  function canPersist() {
    return auth.isReal && !!auth.user?.id && !!auth.token &&
      auth.token === localStorage.getItem('access_token')
  }

  function captureSession() {
    const generation = sessionGeneration
    const token = auth.token
    return () => generation === sessionGeneration && token === auth.token &&
      token === localStorage.getItem('access_token')
  }

  function validateAudio(item: MediaItem, petId: string, id?: string) {
    if (item.pet_id !== petId || (id && item.id !== id) || !item.id ||
        item.type !== 'audio' || item.category !== 'course_audio') {
      throw new Error('音频响应与当前记录不一致，请刷新后重试')
    }
  }

  function saveAudio(item: MediaItem) {
    audioItems.value = [item, ...audioItems.value.filter(audio =>
      audio.pet_id !== item.pet_id || audio.id !== item.id,
    )]
  }

  function captureCatalog(petId: string) {
    const revision = catalogRevision.get(petId)
    const fetch = latestFetch.get(petId)
    return () => revision === catalogRevision.get(petId) && fetch === latestFetch.get(petId)
  }

  function advanceCatalog(petId: string) {
    catalogRevision.set(petId, (catalogRevision.get(petId) || 0) + 1)
  }

  async function reconcileMutation(petId: string, unchanged: () => boolean, apply: () => void) {
    const canApply = unchanged()
    advanceCatalog(petId)
    if (canApply) apply()
    // A response can be older than an intervening read/delete. Ask the server
    // instead of replaying it, and let in-flight reads retry changed snapshots.
    else await fetchAll({ petId })
  }

  const currentAudio = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    const source = isDemoMode()
      ? (DEMO_AUDIO[petId] || DEMO_AUDIO.default).map(item => ({ ...item, pet_id: petId }))
      : canPersist() ? audioItems.value.filter(item => item.pet_id === petId) : []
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
    if (!isDemoMode() && !canPersist()) return []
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

  async function fetchAll(options: { throwOnError?: boolean; petId?: string } = {}): Promise<void> {
    const petId = options.petId ?? petStore.activePetId
    if (!petId || !canPersist()) return
    const isCurrent = captureSession()
    const request = ++fetchSequence
    latestFetch.set(petId, request)
    const task = loadCatalog(petId, request, isCurrent)
    latestLoad.set(petId, task)
    try {
      await task
    } catch (cause) {
      if (options.throwOnError) throw cause
    }
  }

  async function loadCatalog(petId: string, request: number, isCurrent: () => boolean): Promise<void> {
    pendingLoads.value++
    error.value = null
    try {
      while (isCurrent() && latestFetch.get(petId) === request) {
        const revision = catalogRevision.get(petId)
        const [media, events] = await Promise.all([
          mediaApi.list(petId),
          client.get<never, PlaybackEvent[]>(`/pets/${petId}/events`),
        ])
        if (!isCurrent()) return
        if (latestFetch.get(petId) !== request) return await latestLoad.get(petId)
        if (revision !== catalogRevision.get(petId)) continue
        if (media.some(item => item.pet_id !== petId) || events.some(event => event.pet_id !== petId)) {
          throw new Error('网课响应与当前宠物不一致，请刷新后重试')
        }
        audioItems.value = [
          ...audioItems.value.filter(item => item.pet_id !== petId),
          ...media.filter(item => item.type === 'audio' && item.category === 'course_audio'),
        ]
        playbackEvents.value = [
          ...playbackEvents.value.filter(event => event.pet_id !== petId),
          ...events.filter(event => event.record_type === 'online_lesson'),
        ]
        advanceCatalog(petId)
        return
      }
    } catch (cause) {
      if (!isCurrent()) return
      if (latestFetch.get(petId) !== request) return await latestLoad.get(petId)
      error.value = cause instanceof Error ? cause.message : '加载网课数据失败'
      throw cause
    } finally {
      if (isCurrent()) pendingLoads.value--
    }
  }

  async function uploadAudio(file: File, tagIds: string[] = []): Promise<MediaItem | null> {
    const petId = petStore.activePetId
    if (!petId || (!canPersist() && !isDemoMode())) return null
    const isCurrent = captureSession()
    const unchanged = captureCatalog(petId)
    pendingLoads.value++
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
      if (!isCurrent()) return null
      if (uploaded.type !== 'audio') throw new Error('请选择音频文件')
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
      if (!isCurrent()) return null
      validateAudio(item, petId)
      await reconcileMutation(petId, unchanged, () => saveAudio(item))
      return isCurrent() ? item : null
    } catch (cause) {
      if (isCurrent()) error.value = cause instanceof Error ? cause.message : '上传音频失败'
      return null
    } finally {
      if (isCurrent()) pendingLoads.value--
    }
  }

  async function recordPlayback(audio: MediaItem, metadata: Omit<OnlineLessonEventMetadata, 'audio_id' | 'audio_name'>): Promise<void> {
    const petId = petStore.activePetId
    if (!petId || audio.pet_id !== petId || (!canPersist() && !isDemoMode()) ||
        !currentAudio.value.some(item => item.id === audio.id)) return
    const isCurrent = captureSession()
    const unchanged = captureCatalog(petId)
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
      metadata: { ...payloadMetadata },
    }

    if (isDemoMode()) {
      playbackEvents.value.unshift({
        ...data,
        id: `lesson-event-${Date.now()}`,
        pet_id: petId,
        tag_ids: [],
        created_at: new Date().toISOString(),
      })
      return
    }

    try {
      const created = await client.post<never, PlaybackEvent>(`/pets/${petId}/events`, data)
      if (!isCurrent()) return
      if (!created.id || created.pet_id !== petId || created.record_type !== 'online_lesson') {
        throw new Error('播放记录响应不一致，请刷新后重试')
      }
      await reconcileMutation(petId, unchanged, () => {
        playbackEvents.value = [created, ...playbackEvents.value.filter(event =>
          event.pet_id !== petId || event.id !== created.id,
        )]
      })
    } catch (cause) {
      if (isCurrent()) throw cause
    }
  }

  async function deleteAudio(id: string): Promise<void> {
    const petId = petStore.activePetId
    if (!petId || (!canPersist() && !isDemoMode()) ||
        !currentAudio.value.some(item => item.id === id)) return
    const isCurrent = captureSession()
    const unchanged = captureCatalog(petId)
    try {
      if (!isDemoMode()) await mediaApi.delete(petId, id)
      if (!isCurrent()) return
      await reconcileMutation(petId, unchanged, () => {
        audioItems.value = audioItems.value.filter(item => item.pet_id !== petId || item.id !== id)
      })
    } catch (cause) {
      if (isCurrent()) throw cause
    }
  }

  async function updateAudioTags(id: string, tagIds: string[]): Promise<void> {
    const item = currentAudio.value.find(audio => audio.id === id)
    if (!item) return
    const isCurrent = captureSession()
    const unchanged = captureCatalog(item.pet_id)
    try {
      const updated = isDemoMode() ? { ...item, tags: tagIds }
        : await mediaApi.update(item.pet_id, id, { tags: tagIds })
      if (!isCurrent()) return
      validateAudio(updated, item.pet_id, id)
      await reconcileMutation(item.pet_id, unchanged, () => saveAudio(updated))
    } catch (cause) {
      if (isCurrent()) throw cause
    }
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
