import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { defineComponent, h, nextTick, reactive, ref } from 'vue'
import { flushPromises, mount, type VueWrapper } from '@vue/test-utils'
import { createI18n } from 'vue-i18n'
import type { InternalAxiosRequestConfig } from 'axios'
import client from '@/api/client'
import DatabaseStatsPanel from '@/components/common/DatabaseStatsPanel.vue'
import zh from '@/locales/zh-CN'
import en from '@/locales/en'
import { useDatabaseStats } from './useDatabaseStats'

const mocks = vi.hoisted(() => ({ auth: vi.fn(), pet: vi.fn(), sync: vi.fn() }))
vi.mock('@/stores/auth', () => ({ useAuthStore: mocks.auth }))
vi.mock('@/stores/pet', () => ({ usePetStore: mocks.pet }))
vi.mock('./useAccountSync', () => ({ useAccountSync: mocks.sync }))

interface PendingRequest {
  config: InternalAxiosRequestConfig
  resolve: (data: unknown) => void
  reject: (error: Error) => void
  done: boolean
}

const originalAdapter = client.defaults.adapter
let requests: PendingRequest[]
let storage: Map<string, string>
let auth: { token: string | null; user: { id: string } | null; isReal: boolean; accountSession: number }
let pet: { activePetId: string | null }
let lastSyncTime: ReturnType<typeof ref<string | null>>
let stats: ReturnType<typeof useDatabaseStats>
let wrapper: VueWrapper | undefined

function account(overrides: Record<string, unknown> = {}) {
  return {
    user_id: auth.user?.id, schema_version: 2, pet_count: 1, record_count: 3,
    total_bytes: 180, structured_bytes: 50, account_structured_bytes: 10, media_bytes: 130, media_file_count: 2,
    unassigned_media_bytes: 0, pending_upload_bytes: 0, measurement_complete: true, warnings: [],
    ...overrides,
  }
}

function petStats(overrides: Record<string, unknown> = {}) {
  return {
    pet_id: pet.activePetId, schema_version: 2, record_count: 3, total_bytes: 180,
    structured_bytes: 50, media_bytes: 130, media_file_count: 2,
    measurement_complete: true, warnings: [],
    categories: { weights: { count: 3, bytes: 30 }, media: { count: 1, bytes: 130 }, profile: { count: 1, bytes: 20 } },
    ...overrides,
  }
}

function start() {
  wrapper = mount(defineComponent({ setup() { stats = useDatabaseStats(); return () => h('div') } }))
}

function startPanel(locale = 'zh-CN') {
  wrapper = mount(DatabaseStatsPanel, {
    global: {
      plugins: [createI18n({ legacy: false, locale, fallbackWarn: false, missingWarn: false, messages: { 'zh-CN': zh, en } })],
    },
  })
}

function respond(batch = requests.filter(request => !request.done), accountData = account(), petData = petStats()) {
  for (const request of batch) request.resolve(request.config.url === '/storage/me' ? accountData : petData)
}

beforeEach(() => {
  requests = []
  storage = new Map([['access_token', 'token-A']])
  vi.stubGlobal('localStorage', {
    get length() { return storage.size },
    key: vi.fn((index: number) => [...storage.keys()][index] ?? null),
    getItem: vi.fn((key: string) => storage.get(key) ?? null),
    setItem: vi.fn((key: string, value: string) => { storage.set(key, value) }),
    removeItem: vi.fn((key: string) => { storage.delete(key) }),
    clear: vi.fn(() => { storage.clear() }),
  })
  auth = reactive({ token: 'token-A', user: { id: 'user-A' }, isReal: true, accountSession: 1 })
  pet = reactive({ activePetId: 'pet-A' })
  lastSyncTime = ref(null)
  mocks.auth.mockReturnValue(auth)
  mocks.pet.mockReturnValue(pet)
  mocks.sync.mockReturnValue({ lastSyncTime })
  client.defaults.adapter = config => new Promise((resolve, reject) => {
    const request: PendingRequest = {
      config, done: false,
      resolve(data) { request.done = true; resolve({ data, config, status: 200, statusText: 'OK', headers: {} }) },
      reject(error) { request.done = true; reject(error) },
    }
    requests.push(request)
  })
})

afterEach(async () => {
  wrapper?.unmount()
  wrapper = undefined
  respond()
  await flushPromises()
  client.defaults.adapter = originalAdapter
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

describe('storage request ownership and refresh', () => {
  it('uses session-bound requests and server totals without summing categories or pets', async () => {
    start()
    await flushPromises()
    expect(requests).toHaveLength(2)
    for (const { config } of requests) {
      expect(config).toMatchObject({ _sessionBound: true, _sessionToken: 'token-A' })
      expect(config.headers.Authorization).toBe('Bearer token-A')
      expect(config.headers['Cache-Control']).toBe('no-cache')
    }
    respond(requests, account({ total_bytes: 999 }))
    await flushPromises()
    expect(stats.globalStats.value.serverTotalBytes).toBe(999)
    expect(stats.totalSizeBytes.value).toBe(180)
    expect(stats.mediaFileCount.value).toBe(2)
    expect(stats.loading.value).toBe(false)
    expect(stats.warnings.value).toEqual([])
  })

  it('loads account statistics without a selected pet and does not invent pet statistics', async () => {
    pet.activePetId = null
    start()
    await flushPromises()
    expect(requests.map(request => request.config.url)).toEqual(['/storage/me'])
    respond(requests, account({ pet_count: 0, record_count: 0, total_bytes: 40, unassigned_media_bytes: 40 }))
    await flushPromises()
    expect(stats.globalStats.value).toMatchObject({ petCount: 0, recordCount: 0, serverTotalBytes: 40 })
    expect(stats.totalSizeBytes.value).toBeNull()
    expect(stats.recordCount.value).toBeNull()
    expect(stats.categories.value).toEqual([])
    expect(stats.error.value).toBeNull()
  })

  it.each(['none', 'demo-token', 'dev-mock-preview', 'mismatch'])('does not request private stats in %s mode', async mode => {
    auth.token = mode === 'none' ? null : mode
    if (mode !== 'mismatch') storage.set('access_token', auth.token ?? '')
    start()
    await flushPromises()
    expect(requests).toHaveLength(0)
    expect(stats.globalStats.value.serverTotalBytes).toBeNull()
    expect(stats.loading.value).toBe(false)
  })

  it.each(['resolve', 'reject'] as const)('ignores previous-pet %s without ending the current loading state', async outcome => {
    start()
    await flushPromises()
    const old = [...requests]
    pet.activePetId = 'pet-B'
    expect(stats.totalSizeBytes.value).toBeNull()
    await flushPromises()
    const current = requests.slice(2)
    for (const request of old) {
      if (outcome === 'reject') request.reject(new Error('Obsolete pet failure'))
      else request.resolve(request.config.url === '/storage/me' ? account() : petStats({ pet_id: 'pet-A', total_bytes: 1000 }))
    }
    await flushPromises()
    expect(stats.loading.value).toBe(true)
    expect(stats.error.value).toBeNull()
    expect(stats.totalSizeBytes.value).toBeNull()
    respond(current)
    await flushPromises()
    expect(stats.totalSizeBytes.value).toBe(180)
    expect(stats.loading.value).toBe(false)
  })

  it.each(['switch', 'same-token-relogin', 'rotation'] as const)('clears published values synchronously on %s', async transition => {
    start()
    await flushPromises()
    respond()
    await flushPromises()
    const older = stats.reload()
    await flushPromises()
    const old = requests.slice(2)
    if (transition === 'same-token-relogin') auth.accountSession++
    else {
      storage.set('access_token', 'token-B')
      auth.token = 'token-B'
      if (transition === 'switch') auth.user = { id: 'user-B' }
    }
    expect(stats.globalStats.value.serverTotalBytes).toBeNull()
    expect(stats.categories.value).toEqual([])
    expect(stats.error.value).toBeNull()
    await flushPromises()
    const current = requests.slice(4)
    expect(current).toHaveLength(2)
    respond(current, account({ total_bytes: 222 }))
    await flushPromises()
    respond(old, account({ user_id: 'user-A', total_bytes: 111 }))
    expect(await older).toBe(false)
    expect(stats.globalStats.value.serverTotalBytes).toBe(222)
    expect(stats.loading.value).toBe(false)
  })

  it.each(['account', 'pet'] as const)('clears visible data before the next render on a %s change', async changed => {
    start()
    await flushPromises()
    respond()
    await flushPromises()
    expect(stats.totalSizeBytes.value).toBe(180)
    expect(stats.globalStats.value.serverTotalBytes).toBe(180)
    if (changed === 'account') auth.user = { id: 'user-B' }
    else pet.activePetId = 'pet-B'
    expect(stats.totalSizeBytes.value).toBeNull()
    expect(stats.globalStats.value.serverTotalBytes).toBeNull()
    expect(stats.recordCount.value).toBeNull()
    expect(stats.categories.value).toEqual([])
    expect(stats.error.value).toBeNull()
    await flushPromises()
    respond()
    await flushPromises()
    expect(stats.totalSizeBytes.value).toBe(180)
  })

  it('does not let an older refresh settle loading while its replacement is pending', async () => {
    start()
    await flushPromises()
    const old = [...requests]
    const newer = stats.reload()
    await flushPromises()
    respond(old)
    await flushPromises()
    expect(stats.loading.value).toBe(true)
    expect(stats.error.value).toBeNull()
    respond()
    expect(await newer).toBe(true)
    expect(stats.loading.value).toBe(false)
  })

  it('drops logout results and errors even when the same token is later used again', async () => {
    start()
    await flushPromises()
    const old = [...requests]
    auth.accountSession++
    auth.token = null
    auth.user = null
    auth.isReal = false
    storage.delete('access_token')
    expect(stats.loading.value).toBe(false)
    await flushPromises()
    expect(requests).toHaveLength(2)
    for (const request of old) request.reject(new Error('Old session failure'))
    await flushPromises()
    expect(stats.error.value).toBeNull()
    expect(stats.globalStats.value.serverTotalBytes).toBeNull()
    auth.accountSession++
    auth.user = { id: 'user-A' }
    auth.token = 'token-A'
    auth.isReal = true
    storage.set('access_token', 'token-A')
    await flushPromises()
    respond()
    await flushPromises()
    expect(stats.globalStats.value.serverTotalBytes).toBe(180)
  })

  it('never reauthorizes queued requests with a token from another account', async () => {
    start()
    storage.set('access_token', 'token-B')
    await flushPromises()
    expect(requests).toHaveLength(0)
    expect(stats.loading.value).toBe(false)
    expect(stats.error.value).toBeNull()
    expect(stats.globalStats.value.serverTotalBytes).toBeNull()
  })

  it('keeps the latest refresh error, ignores old completion and permits retry', async () => {
    start()
    await flushPromises()
    const old = [...requests]
    const newer = stats.reload()
    await flushPromises()
    for (const request of requests.slice(2)) request.reject(new Error('Current failure'))
    expect(await newer).toBe(false)
    respond(old)
    await flushPromises()
    expect(stats.error.value).toBe('account_unavailable')
    expect(stats.loading.value).toBe(false)
    const retry = stats.reload()
    expect(stats.error.value).toBeNull()
    await flushPromises()
    respond()
    expect(await retry).toBe(true)
    expect(stats.error.value).toBeNull()
  })

  it.each(['account', 'pet'] as const)('retains the other endpoint when %s fails or returns the wrong identity', async failed => {
    start()
    await flushPromises()
    for (const request of requests) {
      if (request.config.url === '/storage/me') request.resolve(account(failed === 'account' ? { user_id: 'wrong-account' } : {}))
      else if (failed === 'pet') request.reject(new Error('Pet not found'))
      else request.resolve(petStats())
    }
    await flushPromises()
    expect(stats.globalStats.value.serverTotalBytes).toBe(failed === 'account' ? null : 180)
    expect(stats.totalSizeBytes.value).toBe(failed === 'pet' ? null : 180)
    expect(stats.warnings.value).toContainEqual({ scope: failed, code: 'unavailable' })
  })

  it('publishes available account data while the pet endpoint is still pending', async () => {
    start()
    await flushPromises()
    requests.find(request => request.config.url === '/storage/me')!.resolve(account())
    await flushPromises()
    expect(stats.globalStats.value.serverTotalBytes).toBe(180)
    expect(stats.totalSizeBytes.value).toBeNull()
    expect(stats.loading.value).toBe(true)
    respond()
    await flushPromises()
    expect(stats.totalSizeBytes.value).toBe(180)
  })

  it('rejects a pet response with an unrelated identity', async () => {
    start()
    await flushPromises()
    respond(requests, account(), petStats({ pet_id: 'another-pet' }))
    await flushPromises()
    expect(stats.totalSizeBytes.value).toBeNull()
    expect(stats.error.value).toBe('pet_unavailable')
    expect(stats.globalStats.value.serverTotalBytes).toBe(180)
  })

  it('refreshes after account sync, focus and manual reload, and cleans up on disposal', async () => {
    start()
    await flushPromises()
    respond()
    await flushPromises()
    lastSyncTime.value = '2026-11-06T01:00:00Z'
    await flushPromises()
    expect(requests).toHaveLength(4)
    respond()
    await flushPromises()
    window.dispatchEvent(new Event('focus'))
    await flushPromises()
    expect(requests).toHaveLength(6)
    respond()
    await flushPromises()
    const reload = stats.reload()
    await flushPromises()
    expect(requests).toHaveLength(8)
    wrapper!.unmount()
    wrapper = undefined
    respond()
    expect(await reload).toBe(false)
    lastSyncTime.value = '2026-11-06T02:00:00Z'
    window.dispatchEvent(new Event('focus'))
    await nextTick()
    expect(await stats.reload()).toBe(false)
    expect(requests).toHaveLength(8)
    expect(stats.loading.value).toBe(false)
    expect(stats.globalStats.value.serverTotalBytes).toBeNull()
  })
})

describe('storage measurements and consumer labels', () => {
  it('keeps nonzero counts when bytes are zero, absent or invalid and hides partial percentages', async () => {
    start()
    await flushPromises()
    respond(requests, account({ measurement_complete: false, warnings: ['media_file_missing'], media_file_count: null }), petStats({
      measurement_complete: false, warnings: ['media_file_missing'],
      categories: { media: { count: 7, bytes: 0 }, events: { count: 2 }, weights: { count: 1, bytes: -1 } },
    }))
    await flushPromises()
    expect(stats.categories.value.map(({ key, count, sizeBytes, percentage }) => ({ key, count, sizeBytes, percentage }))).toEqual([
      { key: 'media', count: 7, sizeBytes: 0, percentage: null },
      { key: 'events', count: 2, sizeBytes: null, percentage: null },
      { key: 'weights', count: 1, sizeBytes: null, percentage: null },
    ])
    expect(stats.globalStats.value.mediaFileCount).toBeNull()
    expect(stats.accountMeasurementComplete.value).toBe(false)
    expect(stats.warnings.value).toContainEqual({ scope: 'account', code: 'partial' })
  })

  it('keeps legacy fields but never treats an absent v2 measurement as complete', async () => {
    start()
    await flushPromises()
    respond(requests, { user_id: 'user-A', pet_count: 1, total_bytes: 128 } as ReturnType<typeof account>, {
      pet_id: 'pet-A', record_count: 4, total_bytes: 128, categories: { weights: { count: 4, bytes: 128 } },
    } as ReturnType<typeof petStats>)
    await flushPromises()
    expect(stats.totalSizeBytes.value).toBe(128)
    expect(stats.recordCount.value).toBe(4)
    expect(stats.globalStats.value.structuredBytes).toBeNull()
    expect(stats.categories.value[0]?.percentage).toBeNull()
    expect(stats.warnings.value).toContainEqual({ scope: 'pet', code: 'unverified' })
  })

  it('counts origin-wide UTF-8 key/value content, including empty keys and values, and refreshes it', async () => {
    storage.set('', '中文')
    storage.set('empty', '')
    start()
    await flushPromises()
    respond()
    await flushPromises()
    expect(stats.globalStats.value.browserOriginLocalStorageBytes).toBe(new Blob(['access_token', 'token-A', '中文', 'empty']).size)
    storage.set('other-account', 'abc')
    window.dispatchEvent(new StorageEvent('storage', { key: 'other-account' }))
    expect(stats.globalStats.value.browserOriginLocalStorageBytes).toBe(new Blob(['access_token', 'token-A', '中文', 'empty', 'other-account', 'abc']).size)
    expect(requests).toHaveLength(2)
    const reload = stats.reload()
    await flushPromises()
    respond()
    await reload
    expect(stats.globalStats.value).not.toHaveProperty('localCacheBytes')
  })

  it('reports inaccessible localStorage as unavailable without losing server statistics', async () => {
    vi.mocked(localStorage.key).mockImplementation(() => { throw new DOMException('Denied', 'SecurityError') })
    start()
    await flushPromises()
    respond()
    await flushPromises()
    expect(stats.globalStats.value.serverTotalBytes).toBe(180)
    expect(stats.globalStats.value.browserOriginLocalStorageBytes).toBeNull()
    expect(stats.warnings.value).toContainEqual({ scope: 'browser', code: 'unavailable' })
  })

  it('invalidates results on an external token change without leaving loading latched', async () => {
    start()
    await flushPromises()
    storage.set('access_token', 'external-token')
    window.dispatchEvent(new StorageEvent('storage', { key: 'access_token' }))
    respond()
    await flushPromises()
    expect(stats.totalSizeBytes.value).toBeNull()
    expect(stats.globalStats.value.serverTotalBytes).toBeNull()
    expect(stats.loading.value).toBe(false)
    expect(stats.error.value).toBeNull()
  })

  it.each(['zh-CN', 'en'])('renders localized partial values, preserved counts and an explicit refresh in %s', async locale => {
    startPanel(locale)
    await nextTick()
    expect(wrapper!.get('button').attributes('disabled')).toBeDefined()
    expect(wrapper!.get('[data-stat="account-total"]').text()).not.toContain('0 B')
    await flushPromises()
    respond(requests, account({ measurement_complete: false, warnings: ['unknown_backend_warning'] }), petStats({
      measurement_complete: false, warnings: ['media_file_missing'],
      categories: { media: { count: 7, bytes: 0 }, events: { count: 2, bytes: null } },
    }))
    await flushPromises()
    expect(wrapper!.get('[data-category="media"]').text()).toContain('7')
    expect(wrapper!.get('[data-category="media"]').text()).toContain(locale === 'en' ? '0 B counted so far' : '已统计 0 B')
    expect(wrapper!.get('[data-category="media"] .db-row-meta').text()).toContain(locale === 'en' ? '7 counted so far' : '已统计 7')
    expect(wrapper!.get('[data-category="events"]').text()).toContain(locale === 'en' ? 'Unavailable' : '暂不可用')
    expect(wrapper!.find('.db-bar').exists()).toBe(false)
    expect(wrapper!.get('.db-warnings').text()).toContain(locale === 'en' ? 'Incomplete measurement' : '统计不完整')
    expect(wrapper!.get('.db-warnings').text()).not.toContain('unknown_backend_warning')
    expect(wrapper!.text()).toContain(locale === 'en' ? 'not account cache, quota' : '非账号缓存或配额')
    expect(wrapper!.get('[data-stat="browser-storage"]').text()).toContain('localStorage')
    expect(wrapper!.get('button').attributes('disabled')).toBeUndefined()
    await wrapper!.get('button').trigger('click')
    await flushPromises()
    expect(requests).toHaveLength(4)
    expect(wrapper!.get('button').attributes('disabled')).toBeDefined()
  })

  it('renders a zero-pet account and a retryable account failure without fictional zeros', async () => {
    pet.activePetId = null
    startPanel('en')
    await flushPromises()
    requests[0]!.reject(new Error('Unavailable'))
    await flushPromises()
    expect(wrapper!.text()).toContain('No pet selected')
    expect(wrapper!.get('[data-stat="account-total"]').text()).toContain('Unavailable')
    expect(wrapper!.get('[data-stat="account-total"]').text()).not.toContain('0 B')
    await wrapper!.get('button').trigger('click')
    await flushPromises()
    respond(requests.slice(1), account({ pet_count: 0, record_count: 0, total_bytes: 0 }))
    await flushPromises()
    expect(wrapper!.get('[data-stat="account-total"]').text()).toContain('0 B')
    expect(wrapper!.find('.db-warnings').exists()).toBe(false)
  })

  it('labels additive totals and subset breakdowns without counting pending or unassigned media twice', async () => {
    startPanel('en')
    await flushPromises()
    respond(requests, account({
      structured_bytes: 100, account_structured_bytes: 30, media_bytes: 200,
      unassigned_media_bytes: 50, pending_upload_bytes: 70, total_bytes: 370,
    }))
    await flushPromises()
    expect(wrapper!.get('[data-stat="account-total"]').text()).toContain('370 B')
    expect(wrapper!.get('[data-stat="account-total"]').text()).toContain('including pending uploads')
    expect(wrapper!.get('[data-stat="account-structured"]').text()).toContain('30 B')
    expect(wrapper!.get('[data-stat="account-structured"]').text()).toContain('Of which:')
    expect(wrapper!.text()).toContain('Of which: media without a pet')
    expect(wrapper!.text()).toContain('Total = all structured data + all media files + pending upload content.')
  })

  it('localizes declared backend warnings and treats legacy sizes as unverified, not measured', async () => {
    startPanel('en')
    await flushPromises()
    respond(requests, account({ measurement_complete: false, warnings: ['structured_row_limit', 'unsafe_or_unreadable_file'] }), {
      pet_id: 'pet-A', total_bytes: 128, record_count: 1,
    } as ReturnType<typeof petStats>)
    await flushPromises()
    expect(wrapper!.text()).toContain('128 B unverified')
    expect(wrapper!.get('.db-warnings').text()).toContain('measurement limit was reached')
    expect(wrapper!.get('.db-warnings').text()).toContain('could not be read safely')
    expect(wrapper!.get('.db-warnings').text()).not.toContain('structured_row_limit')
  })
})
