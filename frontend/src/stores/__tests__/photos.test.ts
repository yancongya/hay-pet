import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { reactive, ref } from 'vue'
import type { PetConfig } from '@/api/petConfig'
import type { UserTag } from '@/api/userTags'
import { usePhotosStore, type Photo } from '@/stores/photos'
import { usePetStore } from '@/stores/pet'

const client = vi.hoisted(() => ({ get: vi.fn(), post: vi.fn(), put: vi.fn(), delete: vi.fn() }))
vi.mock('@/api/client', () => ({ default: client }))
vi.mock('@/stores/auth', () => ({ useAuthStore: () => auth }))
vi.mock('@/stores/userTags', () => ({ useUserTagsStore: () => userTags }))
vi.mock('@/composables/usePetConfig', () => ({
  usePetConfig: () => ({ config, loadPetConfig: async () => {} }),
}))

const auth = reactive({ user: { id: 'user-a' } as { id: string } | null, token: 'token-a', isDemo: false, isReal: true })
const userTags = reactive({
  activeTags: [] as UserTag[],
  fetchAll: async () => {},
  byScope: (scope: string) => ({ value: userTags.activeTags.filter(tag => tag.scope === scope) }),
})
const config = ref<PetConfig | null>(null)
let pinia: ReturnType<typeof createPinia>
let token: string | null

function photo(overrides: Partial<Photo> = {}): Photo {
  return {
    id: 'photo-1', pet_id: 'pet-a', name: 'Original', url: '/uploads/photo.jpg', type: 'image',
    source: 'manual', tags: [], is_favorite: false, created_at: '2026-11-03T01:30:00', ...overrides,
  }
}

function tag(overrides: Partial<UserTag> = {}): UserTag {
  return {
    id: 'tag-private', user_id: 'user-a', name: 'Outdoors', normalized_name: 'outdoors',
    scope: 'photo', color: '#22c55e', sort: 10, enabled: true, version: 1,
    created_at: '2026-11-03T01:30:00', updated_at: '2026-11-03T01:30:00', ...overrides,
  }
}

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (reason: Error) => void
  const promise = new Promise<T>((yes, no) => { resolve = yes; reject = no })
  return { promise, resolve, reject }
}

function switchSession(nextToken = 'token-b', userId = 'user-b') {
  token = nextToken
  auth.token = nextToken
  auth.user = { id: userId }
}

beforeEach(() => {
  vi.resetAllMocks()
  token = 'token-a'
  Object.assign(auth, { token, user: { id: 'user-a' }, isReal: true, isDemo: false })
  userTags.activeTags = []
  config.value = null
  vi.mocked(localStorage.getItem).mockImplementation(key => key === 'access_token' ? token : null)
  client.get.mockResolvedValue([])
  pinia = createPinia()
  setActivePinia(pinia)
  usePetStore().setActivePet('pet-a')
})
afterEach(() => disposePinia(pinia))

describe('album persistence', () => {
  it('persists deletion before removing only the target pet photo', async () => {
    const store = usePhotosStore()
    store.photos = [photo(), photo({ pet_id: 'pet-b' })]
    const pending = deferred<void>()
    client.delete.mockReturnValueOnce(pending.promise)
    const deletion = store.deletePhoto('photo-1')
    expect(client.delete).toHaveBeenCalledExactlyOnceWith('/pets/pet-a/photos/photo-1')
    expect(store.photos).toHaveLength(2)
    usePetStore().setActivePet('pet-b')
    pending.resolve()
    expect(await deletion).toBe(true)
    expect(store.photos).toEqual([photo({ pet_id: 'pet-b' })])
    client.get.mockResolvedValueOnce([])
    usePetStore().setActivePet('pet-a')
    await store.fetchPhotos()
    expect(store.currentPhotos).toEqual([])
  })

  it('preserves deletion failure and forbids deleting record attachments', async () => {
    const store = usePhotosStore()
    store.photos = [photo()]
    client.delete.mockRejectedValueOnce(new Error('Delete failed'))
    await expect(store.deletePhoto('photo-1')).rejects.toThrow('Delete failed')
    expect(store.photos).toEqual([photo()])
    store.photos = [photo({ source: 'record' })]
    expect(await store.deletePhoto('photo-1')).toBe(false)
    expect(client.delete).toHaveBeenCalledTimes(1)
  })

  it('persists favorite changes, uses the server result and reads it back', async () => {
    const store = usePhotosStore()
    store.photos = [photo()]
    const pending = deferred<Photo>()
    client.put.mockReturnValueOnce(pending.promise)
    const mutation = store.toggleFavorite('photo-1')
    expect(client.put).toHaveBeenCalledExactlyOnceWith('/pets/pet-a/photos/photo-1', { is_favorite: true })
    expect(store.currentPhotos[0]?.is_favorite).toBe(false)
    pending.resolve(photo({ is_favorite: true, name: 'Server result' }))
    await mutation
    expect(store.currentPhotos[0]).toMatchObject({ is_favorite: true, name: 'Server result' })
    client.get.mockResolvedValueOnce([photo({ is_favorite: true })])
    await store.fetchPhotos()
    expect(store.favoritePhotos).toHaveLength(1)
    client.put.mockResolvedValueOnce(photo())
    await store.toggleFavorite('photo-1')
    expect(client.put).toHaveBeenLastCalledWith('/pets/pet-a/photos/photo-1', { is_favorite: false })
    expect(store.favoritePhotos).toHaveLength(0)
  })

  it('retains favorite/tag data on rejected updates', async () => {
    const store = usePhotosStore()
    store.photos = [photo({ tags: ['old'] })]
    client.put.mockRejectedValue(new Error('Save failed'))
    await expect(store.toggleFavorite('photo-1')).rejects.toThrow('Save failed')
    await expect(store.addTagToPhoto('photo-1', 'new')).rejects.toThrow('Save failed')
    await expect(store.removeTagFromPhoto('photo-1', 'old')).rejects.toThrow('Save failed')
    expect(store.photos).toEqual([photo({ tags: ['old'] })])
  })

  it('does not submit duplicate concurrent favorite changes', async () => {
    const store = usePhotosStore()
    store.photos = [photo()]
    const pending = deferred<Photo>()
    client.put.mockReturnValueOnce(pending.promise)
    const first = store.toggleFavorite('photo-1')
    const second = store.toggleFavorite('photo-1')
    expect(client.put).toHaveBeenCalledTimes(1)
    pending.resolve(photo({ is_favorite: true }))
    await Promise.all([first, second])
  })

  it.each([{ id: 'wrong' }, { pet_id: 'pet-b' }])('rejects mismatched response identity %j', async identity => {
    const store = usePhotosStore()
    store.photos = [photo()]
    client.put.mockResolvedValueOnce(photo({ ...identity, is_favorite: true }))
    await expect(store.toggleFavorite('photo-1')).rejects.toThrow()
    expect(store.photos).toEqual([photo()])
  })

  it('preserves a failed refresh and filters audio only at the album boundary', async () => {
    const store = usePhotosStore()
    store.photos = [photo()]
    client.get.mockRejectedValueOnce(new Error('Offline'))
    await expect(store.fetchPhotos()).rejects.toThrow('Offline')
    expect(store.photos).toEqual([photo()])
    expect(store.loading).toBe(false)
    client.get.mockResolvedValueOnce([photo(), photo({ id: 'audio', type: 'audio' })])
    await store.fetchPhotos()
    expect(store.currentPhotos.map(item => item.id)).toEqual(['photo-1'])
  })

  it('does not fabricate records when upload or create fails and can retry successfully', async () => {
    const store = usePhotosStore()
    store.photos = [photo()]
    client.post.mockRejectedValueOnce(new Error('Upload failed'))
    await expect(store.uploadPhoto(new File(['image'], 'new.jpg', { type: 'image/jpeg' }))).rejects.toThrow('Upload failed')
    expect(client.post).toHaveBeenCalledTimes(1)
    expect(store.photos).toEqual([photo()])
    client.post.mockRejectedValueOnce(new Error('Create failed'))
    await expect(store.addPhoto(photo())).rejects.toThrow('Create failed')
    expect(store.photos).toEqual([photo()])
    client.post.mockResolvedValueOnce(photo({ id: 'persisted-id' }))
    expect(await store.addPhoto(photo())).toMatchObject({ id: 'persisted-id' })
    expect(store.photos).toHaveLength(2)
  })

  it('uses the same record ID for favorite changes on backend attachments', async () => {
    const store = usePhotosStore()
    store.photos = [photo({ id: 'server-record-photo', source: 'record', record_id: 'record-1' })]
    client.put.mockResolvedValueOnce(photo({ id: 'server-record-photo', source: 'record', is_favorite: true }))
    await store.toggleFavorite('server-record-photo')
    expect(client.put).toHaveBeenCalledWith('/pets/pet-a/photos/server-record-photo', { is_favorite: true })
    expect(client.post).not.toHaveBeenCalled()
  })
})

describe('album session and request isolation', () => {
  it.each(['user', 'token'])('clears cached state immediately on %s switching', kind => {
    const store = usePhotosStore()
    store.photos = [photo()]
    store.searchQuery = 'private search'
    store.filterTags = ['private tag']
    store.tagColorOverrides.set('private tag', '#123456')
    if (kind === 'user') auth.user = { id: 'user-b' }
    else switchSession('token-b', 'user-a')
    expect(store.photos).toEqual([])
    expect(store.currentPhotos).toEqual([])
    expect(store.searchQuery).toBe('')
    expect(store.filterTags).toEqual([])
    expect(store.tagColorOverrides.size).toBe(0)
  })

  it('ignores old list results and preserves the new session loading state', async () => {
    const store = usePhotosStore()
    const old = deferred<Photo[]>()
    const current = deferred<Photo[]>()
    client.get.mockReturnValueOnce(old.promise).mockReturnValueOnce(current.promise)
    const first = store.fetchPhotos()
    switchSession()
    const second = store.fetchPhotos()
    old.resolve([photo({ name: 'Old account' })])
    await first
    expect(store.photos).toEqual([])
    expect(store.loading).toBe(true)
    current.resolve([photo({ name: 'New account' })])
    await second
    expect(store.currentPhotos[0]?.name).toBe('New account')
    expect(store.loading).toBe(false)
  })

  it('ignores a superseded refresh within the same session', async () => {
    const store = usePhotosStore()
    const old = deferred<Photo[]>()
    client.get.mockReturnValueOnce(old.promise).mockResolvedValueOnce([photo({ name: 'Newest' })])
    const first = store.fetchPhotos()
    await store.fetchPhotos()
    old.resolve([photo({ name: 'Stale' })])
    await first
    expect(store.currentPhotos[0]?.name).toBe('Newest')
  })

  it('prevents an older refresh from undoing an acknowledged mutation', async () => {
    const store = usePhotosStore()
    store.photos = [photo()]
    const pending = deferred<Photo[]>()
    client.get.mockReturnValueOnce(pending.promise)
    const refresh = store.fetchPhotos()
    client.put.mockResolvedValueOnce(photo({ is_favorite: true }))
    await store.toggleFavorite('photo-1')
    pending.resolve([photo()])
    await refresh
    expect(store.favoritePhotos).toHaveLength(1)
  })

  it('updates only the original pet after switching pets during an update', async () => {
    const store = usePhotosStore()
    store.photos = [photo(), photo({ pet_id: 'pet-b' })]
    const pending = deferred<Photo>()
    client.put.mockReturnValueOnce(pending.promise)
    const update = store.toggleFavorite('photo-1')
    usePetStore().setActivePet('pet-b')
    pending.resolve(photo({ is_favorite: true }))
    await update
    expect(store.currentPhotos).toEqual([photo({ pet_id: 'pet-b' })])
    expect(store.photos.find(item => item.pet_id === 'pet-a')?.is_favorite).toBe(true)
  })

  it('checks the actual request token again before applying results', async () => {
    const store = usePhotosStore()
    store.photos = [photo()]
    const pending = deferred<Photo>()
    client.put.mockReturnValueOnce(pending.promise)
    const update = store.toggleFavorite('photo-1')
    token = 'externally-replaced-token'
    pending.resolve(photo({ is_favorite: true }))
    await update
    expect(store.photos).toEqual([photo()])
  })

  it.each(['favorite', 'delete', 'create', 'tag'])('does not apply stale %s results to a replacement account', async action => {
    const store = usePhotosStore()
    store.photos = [photo()]
    const pending = deferred<Photo>()
    client.put.mockReturnValueOnce(pending.promise)
    client.delete.mockReturnValueOnce(pending.promise)
    client.post.mockReturnValueOnce(pending.promise)
    const mutation = action === 'favorite' ? store.toggleFavorite('photo-1')
      : action === 'delete' ? store.deletePhoto('photo-1')
        : action === 'tag' ? store.addTagToPhoto('photo-1', 'old-account-tag')
          : store.addPhoto(photo())
    switchSession()
    store.photos = [photo({ name: 'New account' })]
    pending.resolve(photo({ name: 'Old response', is_favorite: true }))
    await mutation
    expect(store.photos).toEqual([photo({ name: 'New account' })])
  })

  it('pins a two-stage upload to its original pet', async () => {
    const store = usePhotosStore()
    const pending = deferred<object>()
    client.post.mockReturnValueOnce(pending.promise).mockResolvedValueOnce(photo({ type: 'video' }))
    const upload = store.uploadPhoto(new File(['video'], 'clip.mp4', { type: 'video/mp4' }))
    usePetStore().setActivePet('pet-b')
    pending.resolve({ name: 'clip.mp4', url: '/uploads/clip.mp4', type: 'video', mime_type: 'video/mp4' })
    await upload
    expect(client.post.mock.calls[1]?.[0]).toBe('/pets/pet-a/photos')
    expect(client.post.mock.calls[1]?.[1]).toMatchObject({ type: 'video', mime_type: 'video/mp4' })
    expect(store.currentPhotos).toEqual([])
  })

  it('does not create media metadata after the upload session switches', async () => {
    const store = usePhotosStore()
    const pending = deferred<object>()
    client.post.mockReturnValueOnce(pending.promise)
    const upload = store.uploadPhoto(new File(['video'], 'clip.mp4', { type: 'video/mp4' }))
    switchSession()
    pending.resolve({ name: 'clip.mp4', url: '/uploads/clip.mp4', type: 'video' })
    expect(await upload).toBeNull()
    expect(client.post).toHaveBeenCalledTimes(1)
  })
})

describe('album taxonomy and attachment normalization', () => {
  it('counts each semantic tag once per photo and resolves private IDs, names and fixed aliases', () => {
    userTags.activeTags = [tag({ enabled: false }), tag({ id: 'other-scope', scope: 'event', name: 'Event' })]
    const store = usePhotosStore()
    store.photos = [photo({ tags: ['tag-private', 'Outdoors', 'outdoors', 'weight', '\u4f53\u91cd\u8bb0\u5f55'] })]
    expect(store.tagsWithInfo.find(item => item.id === 'tag-private')).toMatchObject({ name: 'Outdoors', count: 1, color: '#22c55e' })
    expect(store.tagsWithInfo.find(item => item.id === 'weight')).toMatchObject({ name: '\u4f53\u91cd\u8bb0\u5f55', count: 1, fixed: true })
    expect(store.tagsWithInfo).toHaveLength(2)
    expect(store.getTagDisplayName('tag-private')).toBe('Outdoors')
    expect(store.getTagColorFromStore('tag-private')).toBe('#22c55e')
    store.filterTags = ['tag-private']
    expect(store.filteredPhotos).toHaveLength(1)
    store.photos = [photo({ tags: ['OUTDOORS'] })]
    expect(store.filteredPhotos).toHaveLength(1)
    store.filterTags = []
    store.photos = [photo({ tags: ['tag-private'] })]
    store.searchQuery = 'outdoors'
    expect(store.filteredPhotos).toHaveLength(1)
  })

  it('ignores tag definitions left over from another account', () => {
    userTags.activeTags = [tag({ user_id: 'user-b' })]
    const store = usePhotosStore()
    store.photos = [photo({ tags: ['tag-private'] })]
    expect(store.getTagDisplayName('tag-private')).toBe('tag-private')
    store.searchQuery = 'Outdoors'
    expect(store.filteredPhotos).toEqual([])
  })

  it('lazily canonicalizes private names and de-duplicates aliases when saving tags', async () => {
    userTags.activeTags = [tag()]
    const store = usePhotosStore()
    store.photos = [photo({ tags: ['Outdoors', 'tag-private', 'weight', '\u4f53\u91cd\u8bb0\u5f55'] })]
    client.put.mockResolvedValueOnce(photo({ tags: ['tag-private', 'weight', 'New'] }))
    await store.addTagToPhoto('photo-1', 'New')
    expect(client.put).toHaveBeenCalledWith('/pets/pet-a/photos/photo-1', { tags: ['tag-private', 'weight', 'New'] })
    client.put.mockResolvedValueOnce(photo({ tags: ['weight', 'New'] }))
    await store.removeTagFromPhoto('photo-1', 'OUTDOORS')
    expect(client.put).toHaveBeenLastCalledWith('/pets/pet-a/photos/photo-1', { tags: ['weight', 'New'] })
  })

  it('canonicalizes historical tag references on other photo updates too', async () => {
    userTags.activeTags = [tag()]
    const store = usePhotosStore()
    store.photos = [photo({ tags: ['Outdoors', 'tag-private'] })]
    client.put.mockResolvedValueOnce(photo({ tags: ['tag-private'], is_favorite: true }))
    await store.toggleFavorite('photo-1')
    expect(client.put).toHaveBeenCalledWith('/pets/pet-a/photos/photo-1', { tags: ['tag-private'], is_favorite: true })
  })

  it('localizes server-generated record names without rewriting or hiding custom names', () => {
    const store = usePhotosStore()
    const generated = photo({ source: 'record', record_type: 'weight', name: 'weight record' })
    expect(store.getPhotoDisplayName(generated)).toBe('\u4f53\u91cd\u8bb0\u5f55')
    expect(store.getPhotoDisplayName({ ...generated, name: 'My title' })).toBe('My title')
    expect(generated.name).toBe('weight record')
  })

  it('protects fixed tags and does not newly assign disabled private tags', async () => {
    userTags.activeTags = [tag({ enabled: false })]
    const store = usePhotosStore()
    store.photos = [photo({ tags: ['weight', '\u4f53\u91cd\u8bb0\u5f55'] })]
    await store.removeTagFromPhoto('photo-1', '\u4f53\u91cd\u8bb0\u5f55')
    await store.addTagToPhoto('photo-1', 'tag-private')
    expect(client.put).not.toHaveBeenCalled()
    expect(store.photos[0]?.tags).toEqual(['weight', '\u4f53\u91cd\u8bb0\u5f55'])
  })

  it('creates localized record names and recognizes video pathname rather than query text', async () => {
    const store = usePhotosStore()
    client.post.mockImplementation(async (_path, data) => photo({ ...data, id: data.url }))
    await store.syncFromRecord({ record_id: 'record-1', record_type: 'weight', images: [
      '/uploads/CLIP.MP4?download=1', '/uploads/photo.jpg?filename=clip.mp4',
    ] })
    expect(client.post.mock.calls.map(call => call[1])).toEqual([
      expect.objectContaining({ name: '\u4f53\u91cd\u8bb0\u5f55', type: 'video', tags: ['weight'], record_id: 'record-1' }),
      expect.objectContaining({ name: '\u4f53\u91cd\u8bb0\u5f55', type: 'image', tags: ['weight'] }),
    ])
  })

  it('reuses persisted record attachments rather than posting another copy', async () => {
    const store = usePhotosStore()
    client.get.mockResolvedValueOnce([photo({ source: 'record', record_id: 'record-1', record_type: 'weight' })])
    await store.syncFromRecord({ record_id: 'record-1', record_type: 'weight', images: ['/uploads/photo.jpg', '/uploads/photo.jpg'] })
    expect(client.post).not.toHaveBeenCalled()
  })
})
