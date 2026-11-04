import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { flushPromises } from '@vue/test-utils'
import { reactive } from 'vue'
import type { MediaItem, MediaUploadResult } from '@/api/media'
import { useOnlineLessonsStore } from '@/stores/onlineLessons'

const api = vi.hoisted(() => ({
  list: vi.fn(), upload: vi.fn(), create: vi.fn(), update: vi.fn(), delete: vi.fn(),
  get: vi.fn(), post: vi.fn(),
}))
vi.mock('@/api/media', () => ({ mediaApi: api }))
vi.mock('@/api/client', () => ({ default: api }))
vi.mock('@/stores/auth', () => ({ useAuthStore: () => auth }))
vi.mock('@/stores/pet', () => ({ usePetStore: () => pets }))

const auth = reactive({ token: 'token-a' as string | null, user: { id: 'user-a' } as { id: string } | null,
  isReal: true, isDemo: false })
const pets = reactive({ activePetId: 'pet-a' as string | null })
let pinia: ReturnType<typeof createPinia>
let token: string | null
const file = new File(['wav'], 'practice.wav', { type: 'audio/wav' })
const playback = { played_seconds: 60, loop_count: 1, completed: true, stopped_reason: 'completed' as const }

function audio(overrides: Partial<MediaItem> = {}): MediaItem {
  return { id: 'audio-a', pet_id: 'pet-a', name: 'practice.wav', url: '/uploads/a.wav', type: 'audio',
    source: 'course', category: 'course_audio', tags: ['old'], is_favorite: false,
    created_at: '2026-11-05T01:00:00Z', ...overrides }
}

function event(overrides = {}) {
  return { id: 'event-a', pet_id: 'pet-a', record_type: 'online_lesson',
    date: '2026-11-05T01:00:00Z', metadata: { audio_id: 'audio-a', ...playback }, ...overrides }
}

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (cause: Error) => void
  const promise = new Promise<T>((yes, no) => { resolve = yes; reject = no })
  return { promise, resolve, reject }
}

function switchSession(nextToken = 'token-b', id = 'user-b') {
  token = nextToken
  auth.token = token
  auth.user = { id }
}

async function seeded() {
  const store = useOnlineLessonsStore()
  api.list.mockResolvedValueOnce([audio()])
  api.get.mockResolvedValueOnce([event()])
  await store.fetchAll()
  return store
}

beforeEach(() => {
  vi.resetAllMocks()
  token = 'token-a'
  Object.assign(auth, { token, user: { id: 'user-a' }, isReal: true, isDemo: false })
  pets.activePetId = 'pet-a'
  vi.mocked(localStorage.getItem).mockImplementation(key => key === 'access_token' ? token : null)
  api.list.mockResolvedValue([])
  api.get.mockResolvedValue([])
  api.upload.mockResolvedValue({ name: file.name, url: '/uploads/a.wav', type: 'audio',
    mime_type: 'audio/wav', size_bytes: file.size, storage_key: 'a.wav' } satisfies MediaUploadResult)
  api.create.mockResolvedValue(audio())
  api.update.mockResolvedValue(audio({ tags: [] }))
  api.post.mockResolvedValue(event({ id: 'event-new' }))
  pinia = createPinia()
  setActivePinia(pinia)
})
afterEach(() => disposePinia(pinia))

describe('lesson catalog and playback synchronization', () => {
  it('reads only course audio and lesson events from shared media/event APIs', async () => {
    api.list.mockResolvedValueOnce([audio({ tags: '["tag-a"]', metadata: '{"origin":"online_lessons"}' }),
      audio({ id: 'image', type: 'image' }), audio({ id: 'other', category: 'other' })])
    api.get.mockResolvedValueOnce([event(), event({ id: 'event-b', metadata: JSON.stringify(playback) }),
      event({ id: 'care', record_type: 'care' })])
    const store = useOnlineLessonsStore()
    await store.fetchAll()
    expect(api.list).toHaveBeenCalledExactlyOnceWith('pet-a')
    expect(api.get).toHaveBeenCalledExactlyOnceWith('/pets/pet-a/events')
    expect(store.currentAudio).toHaveLength(1)
    expect(store.currentAudio[0]).toMatchObject({ tags: ['tag-a'], metadata: { origin: 'online_lessons' } })
    expect(store.stats).toEqual({ totalAudio: 1, totalSessions: 2, totalSeconds: 120, activeDays: 1 })
    api.list.mockResolvedValueOnce([])
    api.get.mockResolvedValueOnce([])
    await store.fetchAll()
    expect(store.stats).toEqual({ totalAudio: 0, totalSessions: 0, totalSeconds: 0, activeDays: 0 })
  })

  it.each(['list', 'get'] as const)('retains cached data and surfaces %s failure to sync owner', async endpoint => {
    const store = await seeded()
    api[endpoint].mockRejectedValueOnce(new Error('Offline'))
    await expect(store.fetchAll({ throwOnError: true })).rejects.toThrow('Offline')
    expect(store.currentAudio).toHaveLength(1)
    expect(store.currentEvents).toHaveLength(1)
    expect(store.error).toBe('Offline')
    expect(store.loading).toBe(false)
    api[endpoint].mockRejectedValueOnce(new Error('Still offline'))
    await expect(store.fetchAll()).resolves.toBeUndefined()
    expect(store.error).toBe('Still offline')
  })

  it.each(['audio', 'event'])('rejects mismatched %s ownership before changing either snapshot', async kind => {
    const store = await seeded()
    api.list.mockResolvedValueOnce([audio({ pet_id: kind === 'audio' ? 'pet-b' : 'pet-a' })])
    api.get.mockResolvedValueOnce([event({ pet_id: kind === 'event' ? 'pet-b' : 'pet-a' })])
    await expect(store.fetchAll({ throwOnError: true })).rejects.toThrow('当前宠物不一致')
    expect(store.currentAudio[0]?.pet_id).toBe('pet-a')
    expect(store.currentEvents[0]?.pet_id).toBe('pet-a')
  })

  it('ignores an older refresh and its error after a newer result', async () => {
    const store = useOnlineLessonsStore()
    const old = deferred<MediaItem[]>()
    api.list.mockReturnValueOnce(old.promise).mockResolvedValue([audio({ name: 'Newest' })])
    const first = store.fetchAll({ throwOnError: true })
    await store.fetchAll()
    expect(store.loading).toBe(true)
    old.reject(new Error('Old failure'))
    await first
    expect(store.currentAudio[0]?.name).toBe('Newest')
    expect(store.error).toBeNull()
    expect(store.loading).toBe(false)
  })

  it.each(['create', 'update', 'delete', 'playback'])('old fetch cannot undo confirmed %s', async action => {
    const store = await seeded()
    const old = deferred<MediaItem[]>()
    const finalAudio = action === 'create' ? [audio(), audio({ id: 'audio-new' })]
      : action === 'update' ? [audio({ tags: [] })] : action === 'delete' ? [] : [audio()]
    const finalEvents = action === 'playback' ? [event(), event({ id: 'event-new' })] : [event()]
    api.list.mockReturnValueOnce(old.promise).mockResolvedValue(finalAudio)
    api.get.mockResolvedValueOnce([event()]).mockResolvedValue(finalEvents)
    const loading = store.fetchAll()
    if (action === 'create') {
      api.create.mockResolvedValueOnce(audio({ id: 'audio-new' }))
      await store.uploadAudio(file)
    } else if (action === 'update') await store.updateAudioTags('audio-a', [])
    else if (action === 'delete') await store.deleteAudio('audio-a')
    else await store.recordPlayback(audio(), playback)
    old.resolve([audio()])
    await loading
    if (action === 'create') expect(store.currentAudio).toHaveLength(2)
    else if (action === 'update') expect(store.currentAudio[0]?.tags).toEqual([])
    else if (action === 'delete') expect(store.currentAudio).toEqual([])
    else expect(store.currentEvents).toHaveLength(2)
  })

  it('deduplicates a creation already observed by realtime refresh', async () => {
    const store = useOnlineLessonsStore()
    const created = deferred<MediaItem>()
    const persisted = audio({ tags: ['tag-new'] })
    api.create.mockReturnValueOnce(created.promise)
    const uploading = store.uploadAudio(file, ['tag-new'])
    await vi.waitFor(() => expect(api.create).toHaveBeenCalled())
    api.list.mockResolvedValue([persisted])
    await store.fetchAll()
    created.resolve(persisted)
    await uploading
    expect(store.currentAudio).toHaveLength(1)
    expect(api.create).toHaveBeenCalledWith('pet-a', expect.objectContaining({ tags: ['tag-new'],
      source: 'course', category: 'course_audio', size_bytes: file.size }))
  })

  it('deduplicates a playback event already observed by realtime refresh', async () => {
    const store = await seeded()
    const saved = deferred<ReturnType<typeof event>>()
    api.post.mockReturnValueOnce(saved.promise)
    const recording = store.recordPlayback(audio(), playback)
    api.list.mockResolvedValue([audio()])
    api.get.mockResolvedValue([event(), event({ id: 'event-new' })])
    await store.fetchAll()
    saved.resolve(event({ id: 'event-new' }))
    await recording
    expect(store.stats.totalSessions).toBe(2)
    expect(api.post).toHaveBeenCalledWith('/pets/pet-a/events', expect.objectContaining({
      metadata: { audio_id: 'audio-a', audio_name: 'practice.wav', ...playback },
    }))
  })

  it.each(['upload', 'create'] as const)('does not fabricate audio after %s failure', async stage => {
    const store = await seeded()
    api[stage].mockRejectedValueOnce(new Error('Save failed'))
    expect(await store.uploadAudio(file)).toBeNull()
    expect(store.currentAudio).toHaveLength(1)
    expect(store.error).toBe('Save failed')
    expect(store.loading).toBe(false)
  })

  it.each(['update', 'delete'] as const)('preserves audio on %s failure', async stage => {
    const store = await seeded()
    api[stage].mockRejectedValueOnce(new Error('Save failed'))
    await expect(stage === 'update' ? store.updateAudioTags('audio-a', []) : store.deleteAudio('audio-a'))
      .rejects.toThrow('Save failed')
    expect(store.currentAudio[0]?.tags).toEqual(['old'])
  })

  it('rejects wrong-owner and wrong-type mutation responses', async () => {
    const store = await seeded()
    api.create.mockResolvedValueOnce(audio({ pet_id: 'pet-b' }))
    expect(await store.uploadAudio(file)).toBeNull()
    api.update.mockResolvedValueOnce(audio({ id: 'wrong' }))
    await expect(store.updateAudioTags('audio-a', [])).rejects.toThrow('音频响应')
    api.upload.mockResolvedValueOnce({ type: 'image' })
    expect(await store.uploadAudio(file)).toBeNull()
    expect(api.create).toHaveBeenCalledTimes(1)
    expect(store.currentAudio[0]?.tags).toEqual(['old'])
  })
})

describe('lesson mutation and realtime response ordering', () => {
  it.each(['mutation-first', 'refresh-first'] as const)('retains remote playback across a tag receipt and pending refresh (%s)', async order => {
    const store = await seeded()
    const receipt = deferred<MediaItem>()
    const snapshot = deferred<MediaItem[]>()
    const updated = audio({ tags: ['local'] })
    const remoteEvent = event({ id: 'event-remote' })
    api.update.mockReturnValueOnce(receipt.promise)
    api.list.mockReturnValueOnce(snapshot.promise).mockResolvedValue([updated])
    api.get.mockResolvedValue([event(), remoteEvent])

    const earlyUpdate = order === 'mutation-first' ? store.updateAudioTags('audio-a', ['local']) : null
    const refreshing = store.fetchAll({ throwOnError: true })
    const updating = earlyUpdate ?? store.updateAudioTags('audio-a', ['local'])
    receipt.resolve(updated)
    await updating
    snapshot.resolve([updated])
    await refreshing

    expect(store.currentAudio[0]?.tags).toEqual(['local'])
    expect(store.currentEvents.map(item => item.id).sort()).toEqual(['event-a', 'event-remote'])
    expect(store.stats).toEqual({ totalAudio: 1, totalSessions: 2, totalSeconds: 120, activeDays: 1 })
    expect(store.error).toBeNull()
    expect(store.loading).toBe(false)
  })

  it('does not resurrect remotely deleted audio when its tag update receipt arrives late', async () => {
    const store = await seeded()
    const receipt = deferred<MediaItem>()
    api.update.mockReturnValueOnce(receipt.promise)
    const updating = store.updateAudioTags('audio-a', ['local'])

    api.list.mockResolvedValue([])
    api.get.mockResolvedValue([event()])
    await store.fetchAll()
    expect(store.currentAudio).toEqual([])

    receipt.resolve(audio({ tags: ['local'] }))
    await updating
    expect(store.currentAudio).toEqual([])
    expect(store.stats.totalAudio).toBe(0)
    expect(store.currentEvents.map(item => item.id)).toEqual(['event-a'])
    expect(store.error).toBeNull()
    expect(store.loading).toBe(false)
  })

  it.each(['create-first', 'delete-first'] as const)('keeps a realtime-observed creation deleted regardless of receipt order (%s)', async order => {
    const store = await seeded()
    const created = audio({ id: 'audio-new' })
    const createReceipt = deferred<MediaItem>()
    const deleteReceipt = deferred<void>()
    api.create.mockReturnValueOnce(createReceipt.promise)
    api.delete.mockReturnValueOnce(deleteReceipt.promise)
    const uploading = store.uploadAudio(file)
    await vi.waitFor(() => expect(api.create).toHaveBeenCalled())

    api.list.mockResolvedValue([audio(), created])
    api.get.mockResolvedValue([event()])
    await store.fetchAll()
    expect(store.currentAudio.map(item => item.id).sort()).toEqual(['audio-a', 'audio-new'])
    const deleting = store.deleteAudio(created.id)
    expect(api.delete).toHaveBeenCalledExactlyOnceWith('pet-a', created.id)
    api.list.mockResolvedValue([audio()])

    if (order === 'create-first') {
      createReceipt.resolve(created)
      await uploading
      deleteReceipt.resolve()
      await deleting
    } else {
      deleteReceipt.resolve()
      await deleting
      createReceipt.resolve(created)
      await uploading
    }

    expect(store.currentAudio.map(item => item.id)).toEqual(['audio-a'])
    expect(store.stats.totalAudio).toBe(1)
    expect(store.currentEvents.map(item => item.id)).toEqual(['event-a'])
    expect(store.error).toBeNull()
    expect(store.loading).toBe(false)
  })

  it.each(['resolve', 'reject'] as const)('strict superseded refresh inherits mutation revalidation failure after its old request %s', async result => {
    const store = await seeded()
    const receipt = deferred<MediaItem>()
    const old = deferred<MediaItem[]>()
    const replacement = deferred<MediaItem[]>()
    const failure = new Error('Replacement catalog unavailable')
    const settled = vi.fn()
    api.update.mockReturnValueOnce(receipt.promise)
    api.list.mockReturnValueOnce(old.promise).mockReturnValueOnce(replacement.promise)
    api.get.mockResolvedValue([event()])

    const updating = store.updateAudioTags('audio-a', ['local'])
    const refreshing = store.fetchAll({ throwOnError: true })
    const observed = refreshing.then(
      () => { settled(); return { error: null } },
      cause => { settled(); return { error: cause } },
    )
    receipt.resolve(audio({ tags: ['local'] }))
    await vi.waitFor(() => expect(api.list).toHaveBeenCalledTimes(3))

    if (result === 'resolve') old.resolve([audio()])
    else old.reject(new Error('Obsolete request failure'))
    await flushPromises()
    expect(settled).not.toHaveBeenCalled()

    replacement.reject(failure)
    await updating
    expect((await observed).error).toBe(failure)
    expect(settled).toHaveBeenCalledTimes(1)
    expect(store.error).toBe(failure.message)
    expect(store.currentAudio[0]?.tags).toEqual(['old'])
    expect(store.currentEvents.map(item => item.id)).toEqual(['event-a'])
    expect(store.loading).toBe(false)
  })
})

describe('lesson account and pet boundaries', () => {
  it.each(['user', 'token', 'logout'])('clears audio, events and errors synchronously on %s change', async kind => {
    const store = await seeded()
    store.error = 'old error'
    if (kind === 'user') auth.user = { id: 'user-b' }
    else if (kind === 'token') switchSession('renewed-token', 'user-a')
    else Object.assign(auth, { token: null, user: null, isReal: false })
    expect(store.currentAudio).toEqual([])
    expect(store.currentEvents).toEqual([])
    expect(store.error).toBeNull()
    expect(store.loading).toBe(false)
  })

  it.each(['resolve', 'reject'] as const)('ignores old fetch %s and preserves new-session loading', async result => {
    const store = useOnlineLessonsStore()
    const old = deferred<MediaItem[]>()
    const current = deferred<MediaItem[]>()
    api.list.mockReturnValueOnce(old.promise).mockReturnValueOnce(current.promise)
    const first = store.fetchAll({ throwOnError: true })
    switchSession()
    const second = store.fetchAll()
    if (result === 'resolve') old.resolve([audio({ name: 'Old account' })])
    else old.reject(new Error('Old account failed'))
    await first
    expect(store.currentAudio).toEqual([])
    expect(store.error).toBeNull()
    expect(store.loading).toBe(true)
    current.resolve([audio({ name: 'New account' })])
    await second
    expect(store.currentAudio[0]?.name).toBe('New account')
    expect(store.loading).toBe(false)
  })

  it('does not start metadata creation after an old-session upload returns', async () => {
    const store = await seeded()
    const uploaded = deferred<MediaUploadResult>()
    api.upload.mockReturnValueOnce(uploaded.promise)
    const saving = store.uploadAudio(file)
    switchSession()
    uploaded.resolve({ name: file.name, url: '/uploads/a.wav', type: 'audio',
      mime_type: 'audio/wav', size_bytes: file.size, storage_key: 'a.wav' })
    expect(await saving).toBeNull()
    expect(api.create).not.toHaveBeenCalled()
    expect(store.currentAudio).toEqual([])
  })

  it.each(['create', 'update', 'delete', 'playback'] as const)('does not publish old %s completion to another session', async action => {
    const store = await seeded()
    const pending = deferred<unknown>()
    const method = action === 'playback' ? 'post' : action
    api[method].mockReturnValueOnce(pending.promise)
    const mutation = action === 'create' ? store.uploadAudio(file)
      : action === 'update' ? store.updateAudioTags('audio-a', [])
      : action === 'delete' ? store.deleteAudio('audio-a') : store.recordPlayback(audio(), playback)
    await vi.waitFor(() => expect(api[method]).toHaveBeenCalled())
    switchSession()
    pending.resolve(action === 'playback' ? event() : audio())
    await mutation
    expect(store.currentAudio).toEqual([])
    expect(store.currentEvents).toEqual([])
    expect(store.loading).toBe(false)
  })

  it('uses the captured pet for upload but rejects playback of another pet audio', async () => {
    const store = await seeded()
    const uploaded = deferred<MediaUploadResult>()
    api.upload.mockReturnValueOnce(uploaded.promise)
    const saving = store.uploadAudio(file)
    pets.activePetId = 'pet-b'
    uploaded.resolve({ name: file.name, url: '/uploads/a.wav', type: 'audio',
      mime_type: 'audio/wav', size_bytes: file.size, storage_key: 'a.wav' })
    await saving
    expect(api.create).toHaveBeenCalledWith('pet-a', expect.anything())
    expect(store.currentAudio).toEqual([])
    await store.recordPlayback(audio(), playback)
    expect(api.post).not.toHaveBeenCalled()
    pets.activePetId = 'pet-a'
    expect(store.currentAudio).toHaveLength(1)
  })

  it('ignores completion if the actual transport token changed before auth state', async () => {
    const store = useOnlineLessonsStore()
    const pending = deferred<MediaItem[]>()
    api.list.mockReturnValueOnce(pending.promise)
    const loading = store.fetchAll()
    token = 'external-token'
    pending.resolve([audio()])
    await loading
    expect(store.currentAudio).toEqual([])
  })

  it('does not request or record audio without an authenticated matching session', async () => {
    const store = await seeded()
    switchSession()
    await store.recordPlayback(audio(), playback)
    expect(api.post).not.toHaveBeenCalled()
    auth.isReal = false
    api.list.mockClear()
    await store.fetchAll()
    expect(await store.uploadAudio(file)).toBeNull()
    await store.deleteAudio('audio-a')
    await store.updateAudioTags('audio-a', [])
    expect(api.list).not.toHaveBeenCalled()
    expect(api.upload).not.toHaveBeenCalled()
    expect(api.delete).not.toHaveBeenCalled()
    expect(api.update).not.toHaveBeenCalled()
  })
})
