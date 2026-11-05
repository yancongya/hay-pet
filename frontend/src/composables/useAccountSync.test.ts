import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { defineComponent, h, nextTick, reactive, ref } from 'vue'
import { flushPromises, mount, type VueWrapper } from '@vue/test-utils'
import { provideAccountSync, useAccountSync } from './useAccountSync'
import type { SyncMessage } from './useSyncSocket'

const mocks = vi.hoisted(() => ({
  auth: vi.fn(), pet: vi.fn(), photo: vi.fn(), tag: vi.fn(),
  weight: vi.fn(), expense: vi.fn(), event: vi.fn(), lesson: vi.fn(), settings: vi.fn(), socket: vi.fn(),
}))
vi.mock('@/stores/auth', () => ({ useAuthStore: mocks.auth }))
vi.mock('@/stores/pet', () => ({ usePetStore: mocks.pet }))
vi.mock('@/stores/photos', () => ({ usePhotosStore: mocks.photo }))
vi.mock('@/stores/userTags', () => ({ useUserTagsStore: mocks.tag }))
vi.mock('@/stores/weight', () => ({ useWeightStore: mocks.weight }))
vi.mock('@/stores/expenses', () => ({ useExpensesStore: mocks.expense }))
vi.mock('@/stores/events', () => ({ useEventsStore: mocks.event }))
vi.mock('@/stores/onlineLessons', () => ({ useOnlineLessonsStore: mocks.lesson }))
vi.mock('@/stores/settings', () => ({ useSettingsStore: mocks.settings }))
vi.mock('./useSyncSocket', () => ({ useSyncSocket: mocks.socket }))

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (cause: Error) => void
  const promise = new Promise<T>((ok, fail) => { resolve = ok; reject = fail })
  return { promise, resolve, reject }
}

let token: string | null
let auth: { token: string | null; isReal: boolean; user: { id: string } | null }
let pet: {
  activePetId: string | null
  error: string | null
  refreshPets: ReturnType<typeof vi.fn>
}
let connection: {
  isConnected: ReturnType<typeof ref<boolean>>
  lastMessage: ReturnType<typeof ref<SyncMessage | null>>
  connect: ReturnType<typeof vi.fn>
  disconnect: ReturnType<typeof vi.fn>
}
let loaders: Record<string, ReturnType<typeof vi.fn>>
let owner: ReturnType<typeof provideAccountSync>
let consumer: NonNullable<ReturnType<typeof useAccountSync>>
let wrapper: VueWrapper
const showPage = ref(true)

beforeEach(() => {
  vi.useFakeTimers()
  token = 'token-A'
  vi.stubGlobal('localStorage', { getItem: () => token })
  auth = reactive({ token, isReal: true, user: { id: 'user-A' } })
  connection = {
    isConnected: ref(false), lastMessage: ref(null),
    connect: vi.fn(), disconnect: vi.fn(() => { connection.isConnected.value = false }),
  }
  loaders = Object.fromEntries(['pet', 'photo', 'user_tag', 'weight', 'expense', 'event', 'lesson', 'settings']
    .map(target => [target, vi.fn().mockResolvedValue(undefined)]))
  loaders.pet.mockResolvedValue(true)
  loaders.settings.mockResolvedValue(true)
  pet = reactive({ activePetId: 'pet-A', error: null, refreshPets: loaders.pet })
  mocks.auth.mockReturnValue(auth)
  mocks.pet.mockReturnValue(pet)
  mocks.socket.mockReturnValue(connection)
  mocks.photo.mockReturnValue({ fetchPhotos: loaders.photo })
  mocks.tag.mockReturnValue({ fetchAll: loaders.user_tag })
  mocks.lesson.mockReturnValue({ fetchAll: loaders.lesson })
  mocks.settings.mockReturnValue({ synchronize: loaders.settings, error: null })
  for (const target of ['weight', 'expense', 'event'] as const) {
    mocks[target].mockReturnValue({ fetchRecords: loaders[target], error: ref(null) })
  }
  showPage.value = true
  const Page = defineComponent({ setup() { consumer = useAccountSync()!; return () => h('div') } })
  wrapper = mount(defineComponent({
    setup() { owner = provideAccountSync(); return () => showPage.value ? h(Page) : h('div') },
  }))
})

afterEach(() => {
  wrapper.unmount()
  vi.useRealTimers()
  vi.unstubAllGlobals()
  vi.clearAllMocks()
})

async function emit(entityType: string, action?: string) {
  connection.lastMessage.value = { type: 'sync_change', entity_type: entityType, action }
  await nextTick()
}

describe('application-owned account synchronization', () => {
  it('refreshes settings from realtime independently of the pet selection', async () => {
    pet.activePetId = null
    await flushPromises()
    Object.values(loaders).forEach(loader => loader.mockClear())
    await emit('settings')
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.settings).toHaveBeenCalledExactlyOnceWith()
    expect(loaders.pet).not.toHaveBeenCalled()
    expect(mocks.socket).toHaveBeenCalledTimes(1)
    loaders.settings.mockResolvedValueOnce(false)
    expect(await owner.refresh(['settings'])).toBe(false)
    expect(owner.error.value).toContain('设置同步失败')
    expect(await owner.refresh(['settings'])).toBe(true)
  })

  it.each(['create', 'update', 'delete'])('reloads the existing pet catalog for a pet %s notification', async action => {
    await emit('pet', action)
    await vi.advanceTimersByTimeAsync(249)
    expect(loaders.pet).not.toHaveBeenCalled()
    await vi.advanceTimersByTimeAsync(1)
    expect(loaders.pet).toHaveBeenCalledExactlyOnceWith()
    for (const [target, loader] of Object.entries(loaders)) {
      if (target !== 'pet') expect(loader).not.toHaveBeenCalled()
    }
    expect(owner.error.value).toBeNull()
    expect(owner.lastSyncTime.value).not.toBeNull()
  })

  it.each([
    { result: false, storeError: 'Pet unavailable', expected: 'Pet unavailable' },
    { result: false, storeError: null, expected: '宠物档案同步失败，请稍后重试' },
    { result: true, storeError: 'Pet reload incomplete', expected: 'Pet reload incomplete' },
  ])('fails the drain for pet result=$result error=$storeError and allows retry', async ({ result, storeError, expected }) => {
    loaders.pet.mockImplementationOnce(async () => {
      pet.error = storeError
      return result
    })
    expect(await owner.refresh()).toBe(false)
    expect(owner.error.value).toBe(expected)
    expect(owner.lastSyncTime.value).toBeNull()
    expect(owner.syncing.value).toBe(false)
    pet.error = null
    expect(await owner.refresh()).toBe(true)
    expect(loaders.pet).toHaveBeenCalledTimes(2)
    expect(owner.error.value).toBeNull()
    expect(owner.lastSyncTime.value).not.toBeNull()
  })

  it('catches rejected pet notifications without marking them synchronized', async () => {
    loaders.pet.mockRejectedValueOnce(new Error('Pet transport failed'))
    await emit('pet', 'update')
    await vi.advanceTimersByTimeAsync(250)
    expect(owner.error.value).toBe('Pet transport failed')
    expect(owner.lastSyncTime.value).toBeNull()
    expect(owner.syncing.value).toBe(false)
    expect(await owner.refresh()).toBe(true)
    expect(owner.error.value).toBeNull()
  })

  it.each(['pet-B', null])('drains new selection %s after pet reconciliation without another pet reload', async nextPetId => {
    const catalog = deferred<boolean>()
    loaders.pet.mockImplementationOnce(async () => {
      const result = await catalog.promise
      pet.activePetId = nextPetId
      return result
    })
    const refresh = owner.refresh()
    await flushPromises()
    for (const loader of Object.values(loaders)) expect(loader).toHaveBeenCalledTimes(1)
    catalog.resolve(true)
    expect(await refresh).toBe(true)
    await flushPromises()
    expect(loaders.pet).toHaveBeenCalledTimes(1)
    for (const [target, loader] of Object.entries(loaders)) {
      if (target !== 'pet' && target !== 'settings') expect(loader).toHaveBeenCalledTimes(2)
    }
    expect(owner.syncing.value).toBe(false)
    await vi.advanceTimersByTimeAsync(1000)
    expect(loaders.pet).toHaveBeenCalledTimes(1)
    expect(vi.getTimerCount()).toBe(0)
  })

  it('refreshes active-pet consumers without requesting the pet catalog', async () => {
    pet.activePetId = 'pet-B'
    await nextTick()
    await flushPromises()
    expect(loaders.pet).not.toHaveBeenCalled()
    for (const [target, loader] of Object.entries(loaders)) {
      if (target !== 'pet' && target !== 'settings') expect(loader).toHaveBeenCalledTimes(1)
    }
    expect(owner.syncing.value).toBe(false)
  })

  it('coalesces in-flight pet notifications and does not latch their trailing timer', async () => {
    const delayed = deferred<boolean>()
    loaders.pet.mockReturnValueOnce(delayed.promise)
    await emit('pet', 'create')
    await vi.advanceTimersByTimeAsync(250)
    await emit('pet', 'update')
    await emit('pet', 'delete')
    expect(loaders.pet).toHaveBeenCalledTimes(1)
    delayed.resolve(true)
    await flushPromises()
    expect(loaders.pet).toHaveBeenCalledTimes(2)
    await vi.advanceTimersByTimeAsync(250)
    expect(owner.syncing.value).toBe(false)
    await emit('pet', 'create')
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.pet).toHaveBeenCalledTimes(3)
  })

  it.each(['success', 'false', 'error'])('ignores old-session pet %s without ending the new drain', async outcome => {
    const oldCatalog = deferred<boolean>()
    loaders.pet.mockReturnValueOnce(oldCatalog.promise)
    const oldRefresh = owner.refresh(['pet'])
    await emit('pet', 'delete')
    token = 'token-B'
    auth.token = token
    auth.user = { id: 'user-B' }
    await nextTick()
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.pet).toHaveBeenCalledTimes(1)
    expect(owner.lastSyncTime.value).toBeNull()

    const newCatalog = deferred<boolean>()
    loaders.pet.mockReturnValueOnce(newCatalog.promise)
    const newRefresh = owner.refresh(['pet'])
    if (outcome === 'error') oldCatalog.reject(new Error('Late pet error'))
    else oldCatalog.resolve(outcome === 'success')
    expect(await oldRefresh).toBe(false)
    expect(owner.syncing.value).toBe(true)
    expect(owner.error.value).toBeNull()
    expect(owner.lastSyncTime.value).toBeNull()

    newCatalog.resolve(true)
    expect(await newRefresh).toBe(true)
    expect(loaders.pet).toHaveBeenCalledTimes(2)
    expect(owner.syncing.value).toBe(false)
    expect(owner.error.value).toBeNull()
    expect(owner.lastSyncTime.value).not.toBeNull()
  })

  it('shares one connection with pages and does not disconnect on page navigation', async () => {
    expect(mocks.socket).toHaveBeenCalledTimes(1)
    expect(connection.connect).toHaveBeenCalledTimes(1)
    expect(consumer).toBe(owner)
    connection.disconnect.mockClear()
    showPage.value = false
    await nextTick()
    expect(connection.disconnect).not.toHaveBeenCalled()
    wrapper.unmount()
    expect(connection.disconnect).toHaveBeenCalledTimes(1)
  })

  it('debounces photo notifications and refreshes album and course consumers', async () => {
    await emit('photo')
    await emit('photo')
    await vi.advanceTimersByTimeAsync(249)
    expect(loaders.photo).not.toHaveBeenCalled()
    await vi.advanceTimersByTimeAsync(1)
    expect(loaders.photo).toHaveBeenCalledTimes(1)
    expect(loaders.lesson).toHaveBeenCalledExactlyOnceWith({ throwOnError: true })
    expect(loaders.user_tag).not.toHaveBeenCalled()
    expect(loaders.weight).not.toHaveBeenCalled()
    expect(owner.error.value).toBeNull()
    expect(owner.lastSyncTime.value).not.toBeNull()
  })

  it('coalesces photo and event changes into one lesson catalog/stat refresh', async () => {
    await emit('photo')
    await emit('event')
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.photo).toHaveBeenCalledTimes(1)
    expect(loaders.event).toHaveBeenCalledTimes(1)
    expect(loaders.lesson).toHaveBeenCalledTimes(1)
  })

  it('does not report synchronization success when the lesson catalog fails', async () => {
    loaders.lesson.mockRejectedValueOnce(new Error('Lesson unavailable'))
    await emit('photo')
    await vi.advanceTimersByTimeAsync(250)
    expect(owner.error.value).toBe('Lesson unavailable')
    expect(owner.lastSyncTime.value).toBeNull()
    expect(await owner.refresh()).toBe(true)
    expect(owner.error.value).toBeNull()
  })

  it('refreshes record attachments with a record change and tags by their own stream', async () => {
    await emit('weight')
    await emit('user_tag')
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.weight).toHaveBeenCalledTimes(1)
    expect(loaders.photo).toHaveBeenCalledTimes(1)
    expect(loaders.user_tag).toHaveBeenCalledExactlyOnceWith(true)
    expect(loaders.expense).not.toHaveBeenCalled()
  })

  it('catches up all current snapshots on connect, reconnect and manual sync', async () => {
    connection.isConnected.value = true
    await nextTick()
    await flushPromises()
    for (const loader of Object.values(loaders)) expect(loader).toHaveBeenCalledTimes(1)
    connection.isConnected.value = false
    await nextTick()
    connection.isConnected.value = true
    await nextTick()
    await flushPromises()
    expect(await consumer.refresh()).toBe(true)
    for (const loader of Object.values(loaders)) expect(loader).toHaveBeenCalledTimes(3)
  })

  it('does one trailing refresh for notifications received during a load', async () => {
    const delayed = deferred<void>()
    loaders.photo.mockReturnValueOnce(delayed.promise)
    await emit('photo')
    await vi.advanceTimersByTimeAsync(250)
    expect(owner.syncing.value).toBe(true)
    await emit('photo')
    await emit('photo')
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.photo).toHaveBeenCalledTimes(1)
    delayed.resolve()
    await flushPromises()
    expect(loaders.photo).toHaveBeenCalledTimes(2)
    expect(owner.syncing.value).toBe(false)
  })

  it('exposes failures and permits explicit retry without unhandled rejections', async () => {
    loaders.photo.mockRejectedValueOnce(new Error('Offline'))
    await emit('photo')
    await vi.advanceTimersByTimeAsync(250)
    expect(owner.error.value).toBe('Offline')
    expect(owner.syncing.value).toBe(false)
    expect(await owner.refresh()).toBe(true)
    expect(owner.error.value).toBeNull()
  })

  it('does not latch a completed task when a trailing refresh beats its debounce timer', async () => {
    const delayed = deferred<void>()
    loaders.photo.mockReturnValueOnce(delayed.promise)
    await emit('photo')
    await vi.advanceTimersByTimeAsync(250)
    await emit('photo')
    delayed.resolve()
    await flushPromises()
    expect(loaders.photo).toHaveBeenCalledTimes(2)
    await vi.advanceTimersByTimeAsync(250)
    expect(owner.syncing.value).toBe(false)
    await emit('photo')
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.photo).toHaveBeenCalledTimes(3)
  })

  it('drops queued old-session work and ignores old completion/error status', async () => {
    const oldRequest = deferred<void>()
    loaders.photo.mockReturnValueOnce(oldRequest.promise)
    await emit('photo')
    await vi.advanceTimersByTimeAsync(250)
    await emit('weight')
    token = 'token-B'
    auth.token = token
    auth.user = { id: 'user-B' }
    await nextTick()
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.weight).not.toHaveBeenCalled()
    expect(owner.lastSyncTime.value).toBeNull()
    const newRequest = deferred<void>()
    loaders.photo.mockReturnValueOnce(newRequest.promise)
    await emit('photo')
    await vi.advanceTimersByTimeAsync(250)
    oldRequest.reject(new Error('Late A failure'))
    await flushPromises()
    expect(owner.syncing.value).toBe(true)
    expect(owner.error.value).toBeNull()
    newRequest.resolve()
    await flushPromises()
    expect(owner.syncing.value).toBe(false)
  })

  it('does not make real requests for logout/demo, unknown messages or after disposal', async () => {
    await emit('unsupported')
    connection.lastMessage.value = { type: 'pong' }
    await nextTick()
    await vi.advanceTimersByTimeAsync(250)
    for (const loader of Object.values(loaders)) expect(loader).not.toHaveBeenCalled()
    token = null
    auth.token = null
    auth.user = null
    auth.isReal = false
    await nextTick()
    await emit('photo')
    expect(await owner.refresh()).toBe(false)
    await vi.advanceTimersByTimeAsync(250)
    expect(loaders.photo).not.toHaveBeenCalled()
    wrapper.unmount()
    expect(await owner.refresh()).toBe(false)
    expect(vi.getTimerCount()).toBe(0)
  })
})
