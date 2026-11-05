import { flushPromises } from '@vue/test-utils'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { afterEach, beforeEach, describe, expect, it, vi, type MockInstance } from 'vitest'
import zh from '@/locales/zh-CN'
import { authApi, type AuthTokenResponse } from '@/api/auth'
import client from '@/api/client'
import {
  SETTINGS_DEFAULTS, SettingsRejectedError, changeValue, parseSettingsReceipt, settingsApi, settingsBackend, utcMicros,
  type FieldVersion, type SettingsChange, type SettingsLeaf, type SettingsSession, type SettingsSnapshot,
} from '@/api/settings'
import { useAuthStore } from '../auth'
import { settingsStorageKey, useSettingsStore } from '../settings'

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (cause: unknown) => void
  const promise = new Promise<T>((ok, fail) => { resolve = ok; reject = fail })
  return { promise, resolve, reject }
}
function account(name: string): AuthTokenResponse {
  return { access_token: `token-${name}`, token_type: 'bearer', user: { id: name, username: name,
    email: `${name}@example.test`, is_active: true, is_enabled: true, is_admin: false, created_at: '2026-11-05T00:00:00Z' } }
}
function snapshot(): SettingsSnapshot { return { values: { ...SETTINGS_DEFAULTS }, field_versions: {} } }
function copy<T>(value: T): T { return JSON.parse(JSON.stringify(value)) }

let pinia: ReturnType<typeof createPinia>
let storage: Map<string, string>
let server: Map<string, SettingsSnapshot>
let revision: number
let get: MockInstance<typeof settingsApi.get>
let push: MockInstance<typeof settingsApi.push>
const originalBase = client.defaults.baseURL

function remote(session: Pick<SettingsSession, 'backend' | 'userId'>) {
  const key = settingsStorageKey(session.backend, session.userId)
  if (!server.has(key)) server.set(key, snapshot())
  return server.get(key)!
}
function accepted(session: SettingsSession, request: SettingsChange): FieldVersion {
  const version = { revision: ++revision, updated_at: request.updated_at }
  const data = remote(session)
  data.values[request.entity_id] = changeValue(request)
  data.field_versions[request.entity_id] = version
  return version
}
function remoteEdit(field: SettingsLeaf, value: string | boolean | number, userId = 'A') {
  const data = remote({ backend: settingsBackend(), userId })
  data.values[field] = value
  data.field_versions[field] = { revision: ++revision, updated_at: `2026-11-05T00:00:00.${String(revision).padStart(6, '0')}Z` }
}
async function login(name = 'A') {
  await useAuthStore().login(name, 'test-password')
  await flushPromises()
}
async function start() {
  await login()
  const store = useSettingsStore()
  await flushPromises()
  return store
}

beforeEach(() => {
  storage = new Map()
  server = new Map()
  revision = 0
  vi.stubGlobal('localStorage', {
    getItem: (key: string) => storage.get(key) ?? null,
    setItem: (key: string, value: string) => storage.set(key, value),
    removeItem: (key: string) => storage.delete(key),
  })
  pinia = createPinia()
  setActivePinia(pinia)
  vi.spyOn(authApi, 'login').mockImplementation(async data => account(data.username))
  vi.spyOn(authApi, 'getMe').mockImplementation(async () => account(storage.get('access_token')!.slice(6)).user)
  get = vi.spyOn(settingsApi, 'get').mockImplementation(async session => copy(remote(session)))
  push = vi.spyOn(settingsApi, 'push').mockImplementation(async (session, request) => accepted(session, request))
})
afterEach(() => {
  disposePinia(pinia)
  client.defaults.baseURL = originalBase
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

describe('account settings field persistence', () => {
  it('binds the actual authenticated user and saves without any pet or global legacy preference migration', async () => {
    storage.set('theme', 'dark')
    storage.set('weightUnit', 'lb')
    storage.set('mediaSettings', '{"maxVideoSize":99}')
    const store = await start()
    expect(store.theme).toBe('system')
    expect(store.weightUnit).toBe('g')
    expect(await store.setWeightUnit('kg')).toBe(true)
    expect(push).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({ userId: 'A', token: 'token-A' }),
      expect.objectContaining({ entity_id: 'weight_unit', data: { protocol_version: 2, settings: { weight_unit: 'kg' } } }))
    expect(storage.get('weightUnit')).toBe('lb')
    expect(storage.has(settingsStorageKey(settingsBackend(), 'A'))).toBe(true)
  })

  it('keeps local preferences separate and refuses account writes before /auth/me verifies the owner', async () => {
    const store = useSettingsStore()
    expect(await store.setTheme('dark')).toBe(true)
    await login()
    expect(store.theme).toBe('system')
    useAuthStore().logout()
    expect(store.theme).toBe('dark')
    disposePinia(pinia)
    storage.set('access_token', 'token-B')
    const me = deferred<AuthTokenResponse['user']>()
    vi.mocked(authApi.getMe).mockReturnValueOnce(me.promise)
    pinia = createPinia(); setActivePinia(pinia)
    const checking = useSettingsStore()
    expect(await checking.setTheme('light')).toBe(false)
    expect(push).not.toHaveBeenCalled()
    me.resolve(account('B').user)
    await flushPromises()
    expect(checking.accountScope).toBe(settingsStorageKey(settingsBackend(), 'B'))
    expect(checking.theme).toBe('system')
  })

  it('queues only actually changed media leaves and validates the entire edit before persistence', async () => {
    const store = await start()
    expect(await store.setMediaSettings({ maxAvatarSize: 5, maxVideoSize: 61, allowVideo: false })).toBe(true)
    expect(push.mock.calls.map(([, request]) => request.data.settings)).toEqual([
      { media: { max_video_size: 61 } }, { media: { allow_video: false } },
    ])
    expect(store.mediaSettings.maxCoverSize).toBe(5)
    expect(store.mediaSettings.maxVideoSize).toBe(61)
    expect(await store.setMediaSettings({ maxAvatarSize: 7, maxCoverSize: 11 })).toBe(false)
    expect(store.mediaSettings.maxAvatarSize).toBe(5)
    expect(push).toHaveBeenCalledTimes(2)
    expect(await store.setMediaSettings({})).toBe(true)
    expect(push).toHaveBeenCalledTimes(2)
  })

  it('merges concurrent different leaves without a whole-document overwrite', async () => {
    const store = await start()
    const first = deferred<FieldVersion>()
    push.mockImplementationOnce((session, request) => { accepted(session, request); return first.promise })
    const weight = store.setWeightUnit('kg')
    expect(await store.setLanguage('en')).toBe(true)
    expect(store.weightUnit).toBe('kg')
    expect(store.language).toBe('en')
    first.resolve(remote({ backend: settingsBackend(), userId: 'A' }).field_versions.weight_unit!)
    expect(await weight).toBe(true)
    expect(store.pendingCount).toBe(0)
    expect(store.weightUnit).toBe('kg')
    expect(store.language).toBe('en')
  })

  it('protects a newer same-leaf edit against an older receipt while serializing that leaf', async () => {
    const store = await start()
    const old = deferred<FieldVersion>()
    push.mockReturnValueOnce(old.promise)
    const first = store.setTheme('dark')
    const second = store.setTheme('light')
    expect(push).toHaveBeenCalledTimes(1)
    expect(store.theme).toBe('light')
    old.resolve({ revision: ++revision, updated_at: push.mock.calls[0]![1].updated_at })
    expect(await first).toBe(true)
    expect(await second).toBe(true)
    expect(push).toHaveBeenCalledTimes(2)
    expect(store.theme).toBe('light')
    expect(utcMicros(push.mock.calls[1]![1].updated_at)).toBeGreaterThan(utcMicros(push.mock.calls[0]![1].updated_at))
  })

  it('merges an unrelated leaf from stale GET but never overwrites an edit or a newer revision', async () => {
    const store = await start()
    const delayed = deferred<SettingsSnapshot>()
    get.mockReturnValueOnce(delayed.promise)
    const fetch = store.fetchEffective()
    expect(await store.setTheme('dark')).toBe(true)
    const stale = snapshot()
    stale.values.language = 'en'
    stale.field_versions.language = { revision: ++revision, updated_at: '2026-11-05T00:00:00Z' }
    delayed.resolve(stale)
    expect(await fetch).toBe(true)
    expect(store.theme).toBe('dark')
    expect(store.language).toBe('en')
    get.mockResolvedValueOnce(snapshot())
    expect(await store.fetchEffective()).toBe(true)
    expect(store.theme).toBe('dark')
    expect(store.language).toBe('en')
  })

  it('ignores stale GET revisions and stale receipts after a newer remote revision', async () => {
    const store = await start()
    remoteEdit('theme', 'light')
    const oldSnapshot = copy(remote({ backend: settingsBackend(), userId: 'A' }))
    remoteEdit('theme', 'dark')
    await store.fetchEffective()
    get.mockResolvedValueOnce(oldSnapshot)
    await store.fetchEffective()
    expect(store.theme).toBe('dark')
    const old = deferred<FieldVersion>()
    push.mockReturnValueOnce(old.promise)
    const edit = store.setTheme('light')
    remoteEdit('theme', 'system')
    await store.fetchEffective()
    expect(store.theme).toBe('light')
    old.resolve(oldSnapshot.field_versions.theme!)
    expect(await edit).toBe(true)
    expect(store.theme).toBe('system')
  })

  it('keeps failed original requests durable across logout/relogin, including lost-response replay', async () => {
    const store = await start()
    push.mockImplementationOnce(async (session, request) => {
      accepted(session, request)
      throw new Error('Response lost')
    })
    expect(await store.setTheme('dark')).toBe(false)
    expect(store.theme).toBe('system')
    expect(store.error).toBe(zh.settings.sync.failed)
    const original = copy(push.mock.calls[0]![1])
    const oldVersion = remote({ backend: settingsBackend(), userId: 'A' }).field_versions.theme!
    remoteEdit('theme', 'light')
    useAuthStore().logout()
    await login('B')
    expect(store.pendingCount).toBe(0)
    expect(store.theme).toBe('system')
    push.mockResolvedValueOnce(oldVersion)
    await login('A')
    expect(push.mock.calls[1]![1]).toEqual(original)
    expect(store.pendingCount).toBe(0)
    expect(store.theme).toBe('light')
    expect(store.error).toBeNull()
  })

  it('preserves account pending and refuses old-session receipt or fetch after switching accounts', async () => {
    const store = await start()
    const oldReceipt = deferred<FieldVersion>()
    const oldGet = deferred<SettingsSnapshot>()
    push.mockReturnValueOnce(oldReceipt.promise)
    get.mockReturnValueOnce(oldGet.promise)
    const fetch = store.fetchEffective()
    const save = store.setLanguage('en')
    await login('B')
    oldReceipt.resolve({ revision: 900, updated_at: '2026-11-05T00:00:00Z' })
    oldGet.resolve({ ...snapshot(), values: { ...SETTINGS_DEFAULTS, theme: 'dark' } })
    expect(await save).toBe(false)
    expect(await fetch).toBe(false)
    expect(store.theme).toBe('system')
    expect(store.language).toBe('zh-CN')
    expect(store.fieldVersions).toEqual({})
    expect(JSON.parse(storage.get(settingsStorageKey(settingsBackend(), 'A'))!).pending).toHaveLength(1)
    expect(JSON.parse(storage.get(settingsStorageKey(settingsBackend(), 'B'))!).pending).toHaveLength(0)
  })

  it('isolates the same user ID on different backends and invalidates old backend responses', async () => {
    const store = await start()
    expect(await store.setTheme('dark')).toBe(true)
    const previous = settingsBackend()
    client.defaults.baseURL = 'https://second.test/api/v1'
    expect(await store.setLanguage('en')).toBe(false)
    await login('A')
    expect(store.accountScope).toBe(settingsStorageKey(settingsBackend(), 'A'))
    expect(store.theme).toBe('system')
    expect(JSON.parse(storage.get(settingsStorageKey(previous, 'A'))!).values.theme).toBe('dark')
  })

  it('resets one leaf with null and never turns an empty patch or empty string into a reset', async () => {
    const store = await start()
    await store.setTheme('dark')
    await store.setLanguage('en')
    expect(await store.resetField('theme')).toBe(true)
    expect(push.mock.lastCall![1].data.settings).toEqual({ theme: null })
    expect(store.theme).toBe('system')
    expect(store.language).toBe('en')
    expect(store.fieldVersions.theme!.revision).toBe(3)
    expect(await store.setLanguage('' as never)).toBe(false)
    expect(store.language).toBe('en')
    expect(push).toHaveBeenCalledTimes(3)
    expect(await store.setMediaSettings({})).toBe(true)
    expect(push).toHaveBeenCalledTimes(3)
  })

  it('reports GET errors and allows explicit retry; unknown outcomes resend exactly the original request', async () => {
    const store = await start()
    get.mockRejectedValueOnce(new Error('GET offline'))
    expect(await store.synchronize()).toBe(false)
    expect(store.error).toBe(zh.settings.sync.failed)
    expect(await store.retryPending()).toBe(true)
    expect(store.error).toBeNull()
    push.mockRejectedValueOnce(new Error('POST offline'))
    expect(await store.setMediaSettings({ allowVideo: false })).toBe(false)
    const original = copy(push.mock.lastCall![1])
    expect(store.mediaSettings.allowVideo).toBe(true)
    expect(await store.retryPending()).toBe(true)
    expect(push.mock.lastCall![1]).toEqual(original)
    expect(store.mediaSettings.allowVideo).toBe(false)
    expect(store.pendingCount).toBe(0)
    expect(store.error).toBeNull()
  })

  it('keeps an incomplete receipt pending across a full store reload and replays its original bytes', async () => {
    const store = await start()
    push.mockImplementationOnce(async (_session, request) => parseSettingsReceipt({ results: [{
      entity_type: 'settings', entity_id: request.entity_id, status: 'accepted',
    }] }, request))
    expect(await store.setTheme('dark')).toBe(false)
    const original = copy(push.mock.lastCall![1])
    expect(store.pendingCount).toBe(1)
    expect(store.error).toBe(zh.settings.sync.protocol)
    disposePinia(pinia)
    pinia = createPinia(); setActivePinia(pinia)
    const restored = useSettingsStore()
    await flushPromises()
    expect(push.mock.lastCall![1]).toEqual(original)
    expect(restored.theme).toBe('dark')
    expect(restored.pendingCount).toBe(0)
  })

  it('reselecting a failed value retries the same request rather than making a second timestamp', async () => {
    const store = await start()
    push.mockRejectedValueOnce(new Error('Network unavailable'))
    expect(await store.setTheme('dark')).toBe(false)
    const original = copy(push.mock.lastCall![1])
    expect(await store.setTheme('dark')).toBe(true)
    expect(push).toHaveBeenCalledTimes(2)
    expect(push.mock.lastCall![1]).toEqual(original)
    expect(store.pendingCount).toBe(0)
  })

  it('does not let a stale fetch failure replace the recovered status of a newer fetch', async () => {
    const store = await start()
    const old = deferred<SettingsSnapshot>()
    get.mockReturnValueOnce(old.promise)
    const first = store.fetchEffective()
    expect(await store.fetchEffective()).toBe(true)
    old.reject(new Error('Late failure'))
    expect(await first).toBe(false)
    expect(store.error).toBeNull()
  })

  it('only rebases a known rejected request on explicit retry, with microsecond ordering', async () => {
    const store = await start()
    vi.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-11-05T00:00:00Z'))
    const data = remote({ backend: settingsBackend(), userId: 'A' })
    data.field_versions.theme = { revision: ++revision, updated_at: '2026-11-05T00:00:00.654321Z' }
    await store.fetchEffective()
    push.mockRejectedValueOnce(new SettingsRejectedError('version_conflict'))
    expect(await store.setTheme('dark')).toBe(false)
    expect(push.mock.lastCall![1].updated_at).toBe('2026-11-05T00:00:00.654322Z')
    expect(await store.synchronize()).toBe(false)
    expect(push).toHaveBeenCalledTimes(1)
    expect(await store.retryPending()).toBe(true)
    expect(push.mock.lastCall![1].updated_at).toBe('2026-11-05T00:00:00.654323Z')
  })

  it('does not overwrite corrupt owned cache or lose pending work when persistence fails', async () => {
    storage.set(settingsStorageKey(settingsBackend(), 'A'), '{broken')
    const store = await start()
    expect(store.error).toBe(zh.settings.sync.cache)
    expect(await store.setTheme('dark')).toBe(false)
    expect(push).not.toHaveBeenCalled()
    expect(storage.get(settingsStorageKey(settingsBackend(), 'A'))).toBe('{broken')
  })
})
