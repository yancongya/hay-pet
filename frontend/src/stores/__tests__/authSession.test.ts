import axios, { AxiosError, type AxiosAdapter, type AxiosResponse, type InternalAxiosRequestConfig } from 'axios'
import { flushPromises } from '@vue/test-utils'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { afterEach, beforeEach, describe, expect, it, vi, type Mock } from 'vitest'
import client from '@/api/client'
import type { AuthTokenResponse, UserResponse } from '@/api/auth'
import { useAuthStore } from '@/stores/auth'
import { resolveMediaAccess } from '@/api/mediaAccess'

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (reason: unknown) => void
  const promise = new Promise<T>((res, rej) => { resolve = res; reject = rej })
  return { promise, resolve, reject }
}

function account(name: string): AuthTokenResponse {
  return {
    access_token: `test-token-${name}`, token_type: 'bearer',
    user: {
      id: name, username: name, email: `${name}@example.test`, is_active: true,
      is_admin: false, is_enabled: true, created_at: '2026-11-03T00:00:00Z',
    },
  }
}

const disabledDetail = '\u8d26\u53f7\u5df2\u88ab\u7981\u7528'
const sessionErrors = [
  { status: 401, detail: 'Session expired' },
  { status: 403, detail: disabledDetail },
]
const originalAdapter = client.defaults.adapter
let pinia: ReturnType<typeof createPinia>
let adapter: Mock<AxiosAdapter>
let storage: Map<string, string>
let location: { href: string }
let mediaInterceptor: number

beforeEach(() => {
  storage = new Map()
  vi.stubGlobal('localStorage', {
    getItem: (key: string) => storage.get(key) ?? null,
    setItem: (key: string, value: string) => storage.set(key, value),
    removeItem: (key: string) => storage.delete(key),
  })
  location = { href: '/settings' }
  vi.stubGlobal('window', { location })
  pinia = createPinia()
  setActivePinia(pinia)
  adapter = vi.fn<AxiosAdapter>()
  client.defaults.adapter = adapter
  mediaInterceptor = client.interceptors.request.use(config => {
    if (config.url === '/media/read-urls') {
      expect(config.adapter).toBe('fetch')
      expect(config.fetchOptions?.redirect).toBe('error')
      config.adapter = adapter
    }
    return config
  })
})

afterEach(() => {
  disposePinia(pinia)
  client.defaults.adapter = originalAdapter
  client.interceptors.request.eject(mediaInterceptor)
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

function response(config: InternalAxiosRequestConfig, data: unknown): AxiosResponse {
  return { config, data, status: 200, statusText: 'OK', headers: {} }
}

function failure(config: InternalAxiosRequestConfig, status: number, detail: string) {
  return new AxiosError('Request failed', 'ERR_BAD_REQUEST', config, undefined, {
    ...response(config, { detail }), status, statusText: 'Failed',
  })
}

async function login(name: string) {
  const store = useAuthStore()
  const data = account(name)
  adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) => Promise.resolve(response(config, data)))
  expect(await store.login(name, 'test-password')).toEqual(data)
  return store
}

async function pendingRequest(path = '/pets') {
  const sent = deferred<InternalAxiosRequestConfig>()
  const result = deferred<AxiosResponse>()
  adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) => {
    sent.resolve(config)
    return result.promise
  })
  // Attach the rejection handler before resolving any controlled transport.
  const request = client.get(path).then(data => ({ data }), error => ({ error }))
  return { config: await sent.promise, result, request }
}

function expectAccount(name: string) {
  const store = useAuthStore()
  expect(storage.get('access_token')).toBe(account(name).access_token)
  expect(store.token).toBe(account(name).access_token)
  expect(store.user).toEqual(account(name).user)
  expect(store.authMode).toBe('real')
  expect(location.href).toBe('/settings')
}

describe('HTTP session ownership', () => {
  it.each(['login', 'register'] as const)('does not carry A refresh credentials into B %s', async action => {
    const store = await login('A')
    storage.set('refresh_token', 'refresh-A')
    if (action === 'login') await login('B')
    else {
      adapter.mockImplementationOnce(config => Promise.resolve(response(config, account('B'))))
      await store.register('B', 'b@example.test', 'test-password')
    }
    expectAccount('B')
    expect(storage.has('refresh_token')).toBe(false)
  })

  it.each(sessionErrors)('clears the active session on $status / $detail', async ({ status, detail }) => {
    const store = await login('A')
    storage.set('refresh_token', 'unused-refresh')
    if (status === 401) storage.delete('refresh_token')
    const refresh = vi.spyOn(axios, 'post').mockRejectedValue(new Error('Unexpected refresh'))
    const pending = await pendingRequest()
    pending.result.reject(failure(pending.config, status, detail))
    expect(await pending.request).toHaveProperty('error.response.status', status)
    expect(store.token).toBeNull()
    expect(store.user).toBeNull()
    expect(store.authMode).toBe('none')
    expect(storage.has('access_token')).toBe(false)
    expect(storage.has('refresh_token')).toBe(false)
    expect(location.href).toBe('/login')
    expect(refresh).not.toHaveBeenCalled()
  })

  it.each(sessionErrors)('ignores late A $status / $detail after B logs in', async ({ status, detail }) => {
    await login('A')
    const pending = await pendingRequest()
    await login('B')
    storage.set('refresh_token', 'refresh-B')
    const refresh = vi.spyOn(axios, 'post').mockRejectedValue(new Error('Unexpected refresh'))
    pending.result.reject(failure(pending.config, status, detail))
    await pending.request
    expectAccount('B')
    expect(storage.get('refresh_token')).toBe('refresh-B')
    expect(refresh).not.toHaveBeenCalled()
  })

  it.each([403, 500])('preserves the session for ordinary HTTP %s errors', async status => {
    await login('A')
    const pending = await pendingRequest()
    pending.result.reject(failure(pending.config, status, 'Permission denied'))
    await pending.request
    expectAccount('A')
  })

  it('preserves network errors, including errors without request config', async () => {
    await login('A')
    const pending = await pendingRequest()
    const error = new Error('Network unavailable')
    pending.result.reject(error)
    expect(await pending.request).toEqual({ error })
    expectAccount('A')
  })

  it.each([
    { action: 'login', status: 401, detail: 'Invalid credentials' },
    { action: 'login', status: 403, detail: disabledDetail },
    { action: 'register', status: 400, detail: 'Username already exists' },
    { action: 'register', status: 401, detail: 'Invalid credentials' },
    { action: 'register', status: 403, detail: disabledDetail },
  ])('keeps $action $status errors available to the page without logging out', async ({ action, status, detail }) => {
    const store = await login('A')
    adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) =>
      Promise.reject(failure(config, status, detail)))
    const result = action === 'login'
      ? store.login('B', 'bad-password')
      : store.register('B', 'b@example.test', 'bad-password')
    await expect(result).rejects.toThrow(detail)
    expect(store.error).toBe(detail)
    expect(store.loading).toBe(false)
    expectAccount('A')
  })

  it('does not exempt authenticated public API requests from invalidation', async () => {
    const store = await login('A')
    const pending = await pendingRequest('/pet-config')
    pending.result.reject(failure(pending.config, 403, disabledDetail))
    await pending.request
    expect(store.token).toBeNull()
    expect(location.href).toBe('/login')
  })

  it('does not clear a session for an anonymous request that finishes after login', async () => {
    const pending = await pendingRequest('/pet-config')
    await login('B')
    pending.result.reject(failure(pending.config, 401, 'Unauthorized'))
    await pending.request
    expectAccount('B')
  })

  it('does not invalidate a demo session whose token was not sent', async () => {
    const store = useAuthStore()
    store.enterDemoMode('Preview')
    const pending = await pendingRequest('/pet-config')
    expect(pending.config.headers.Authorization).toBeUndefined()
    pending.result.reject(failure(pending.config, 401, 'Unauthorized'))
    await pending.request
    expect(store.token).toBe('demo-token')
    expect(store.authMode).toBe('demo')
    expect(location.href).toBe('/settings')
  })
})

describe('existing refresh path', () => {
  it.each(sessionErrors)('clears only the current session after refresh $status / $detail', async ({ status, detail }) => {
    const store = await login('A')
    storage.set('refresh_token', 'refresh-A')
    const pending = await pendingRequest()
    const refreshError = failure(pending.config, status, detail)
    vi.spyOn(axios, 'post').mockRejectedValueOnce(refreshError)
    pending.result.reject(failure(pending.config, 401, 'Expired'))
    expect(await pending.request).toEqual({ error: refreshError })
    expect(store.token).toBeNull()
    expect(storage.has('refresh_token')).toBe(false)
    expect(location.href).toBe('/login')
  })

  it('shares refresh only within the same token and preserves unwrapped response data', async () => {
    const store = await login('A')
    storage.set('refresh_token', 'refresh-A')
    const refreshing = deferred<{ data: { access_token: string } }>()
    const started = deferred<void>()
    const refresh = vi.spyOn(axios, 'post').mockImplementationOnce(() => {
      started.resolve()
      return refreshing.promise
    })
    const first = await pendingRequest()
    const second = await pendingRequest()
    first.result.reject(failure(first.config, 401, 'Expired'))
    second.result.reject(failure(second.config, 401, 'Expired'))
    await started.promise
    adapter.mockImplementation((config: InternalAxiosRequestConfig) => {
      expect(config.headers.Authorization).toBe('Bearer fresh-A')
      return Promise.resolve(response(config, { id: 'unchanged-shape' }))
    })
    refreshing.resolve({ data: { access_token: 'fresh-A' } })
    expect(await first.request).toEqual({ data: { id: 'unchanged-shape' } })
    expect(await second.request).toEqual({ data: { id: 'unchanged-shape' } })
    expect(refresh).toHaveBeenCalledTimes(1)
    expect(storage.get('access_token')).toBe('fresh-A')
    expect(store.token).toBe('fresh-A')
    expect(location.href).toBe('/settings')
  })

  it.each(['success', 'unauthorized', 'network'])('ignores old A refresh %s after B login', async outcome => {
    await login('A')
    storage.set('refresh_token', 'refresh-A')
    const refreshing = deferred<{ data: { access_token: string } }>()
    const started = deferred<void>()
    vi.spyOn(axios, 'post').mockImplementationOnce(() => {
      started.resolve()
      return refreshing.promise
    })
    const pending = await pendingRequest()
    pending.result.reject(failure(pending.config, 401, 'Expired'))
    await started.promise
    await login('B')
    storage.set('refresh_token', 'refresh-B')
    const requestsBefore = adapter.mock.calls.length
    if (outcome === 'success') refreshing.resolve({ data: { access_token: 'fresh-A' } })
    else refreshing.reject(outcome === 'network' ? new Error('Offline') : failure(pending.config, 401, 'Expired'))
    await pending.request
    expectAccount('B')
    expect(storage.get('refresh_token')).toBe('refresh-B')
    expect(adapter).toHaveBeenCalledTimes(requestsBefore)
  })

  it('keeps a getMe session on refresh network failure', async () => {
    const store = await login('A')
    storage.set('refresh_token', 'refresh-A')
    vi.spyOn(axios, 'post').mockRejectedValueOnce(new Error('Offline'))
    adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) =>
      Promise.reject(failure(config, 401, 'Expired')))
    await store.fetchCurrentUser()
    expectAccount('A')
    expect(storage.get('refresh_token')).toBe('refresh-A')
  })

  it('does not let a late old-token getMe error log out a refreshed session', async () => {
    const store = await login('A')
    storage.set('refresh_token', 'refresh-A')
    const sent = deferred<InternalAxiosRequestConfig>()
    const result = deferred<AxiosResponse>()
    adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) => { sent.resolve(config); return result.promise })
    const me = store.fetchCurrentUser()
    const config = await sent.promise
    const other = await pendingRequest()
    vi.spyOn(axios, 'post').mockResolvedValueOnce({ data: { access_token: 'fresh-A' } })
    adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) => Promise.resolve(response(config, [])))
    other.result.reject(failure(other.config, 401, 'Expired'))
    await other.request
    result.reject(failure(config, 401, 'Expired'))
    await me
    expect(store.token).toBe('fresh-A')
    expect(store.user).toEqual(account('A').user)
    expect(storage.get('access_token')).toBe('fresh-A')
    expect(location.href).toBe('/settings')
  })

  it('rejects a retry queued before B logs in without sending it as B', async () => {
    await login('A')
    storage.set('refresh_token', 'refresh-A')
    const pending = await pendingRequest()
    vi.spyOn(axios, 'post').mockResolvedValueOnce({ data: { access_token: 'fresh-A' } })
    const request = client.request.bind(client)
    vi.spyOn(client, 'request').mockImplementationOnce(async config => {
      await login('B')
      return request(config)
    })
    const previousRequests = adapter.mock.calls.length
    pending.result.reject(failure(pending.config, 401, 'Expired'))
    expect(await pending.request).toHaveProperty('error.code', 'ERR_CANCELED')
    expectAccount('B')
    expect(adapter).toHaveBeenCalledTimes(previousRequests + 1)
  })

  it('starts a separate B refresh while an old A refresh is pending', async () => {
    await login('A')
    storage.set('refresh_token', 'refresh-A')
    const refreshA = deferred<{ data: { access_token: string } }>()
    const refreshB = deferred<{ data: { access_token: string } }>()
    const startedA = deferred<void>()
    const startedB = deferred<void>()
    const refresh = vi.spyOn(axios, 'post')
      .mockImplementationOnce(() => { startedA.resolve(); return refreshA.promise })
      .mockImplementationOnce(() => { startedB.resolve(); return refreshB.promise })
    const requestA = await pendingRequest()
    requestA.result.reject(failure(requestA.config, 401, 'Expired'))
    await startedA.promise
    const store = await login('B')
    storage.set('refresh_token', 'refresh-B')
    const requestB = await pendingRequest()
    requestB.result.reject(failure(requestB.config, 401, 'Expired'))
    await startedB.promise
    refreshA.resolve({ data: { access_token: 'fresh-A' } })
    await requestA.request
    expectAccount('B')

    const secondB = await pendingRequest()
    secondB.result.reject(failure(secondB.config, 401, 'Expired'))
    await flushPromises()
    adapter.mockImplementation((config: InternalAxiosRequestConfig) => {
      expect(config.headers.Authorization).toBe('Bearer fresh-B')
      return Promise.resolve(response(config, []))
    })
    refreshB.resolve({ data: { access_token: 'fresh-B' } })
    await requestB.request
    await secondB.request
    expect(refresh).toHaveBeenCalledTimes(2)
    expect(store.token).toBe('fresh-B')
    expect(storage.get('access_token')).toBe('fresh-B')
    expect(store.user).toEqual(account('B').user)
  })

  it('clears the current session when its single retry is also unauthorized', async () => {
    const store = await login('A')
    storage.set('refresh_token', 'refresh-A')
    const refresh = vi.spyOn(axios, 'post').mockResolvedValueOnce({ data: { access_token: 'fresh-A' } })
    adapter.mockImplementation((config: InternalAxiosRequestConfig) => Promise.reject(failure(config, 401, 'Expired')))
    await expect(client.get('/pets')).rejects.toMatchObject({ response: { status: 401 } })
    expect(refresh).toHaveBeenCalledTimes(1)
    expect(store.token).toBeNull()
    expect(storage.has('access_token')).toBe(false)
    expect(location.href).toBe('/login')
  })
})

describe('current user request ownership', () => {
  it('invalidates private media for direct auth mutations and refuses mismatched stored credentials', async () => {
    Object.assign(location, { origin: 'http://localhost' })
    const store = await login('A')
    const path = '/uploads/A/pet/photo.jpg'
    adapter.mockImplementation(config => Promise.resolve(response(config, { items: [{
      path, url: `${path}?access=test-grant`, expires_at: new Date(Date.now() + 600_000).toISOString(),
    }] })))
    await resolveMediaAccess(path)
    const count = adapter.mock.calls.length
    store.token = 'direct-B'
    await expect(resolveMediaAccess(path)).rejects.toThrow('authentication')
    expect(adapter).toHaveBeenCalledTimes(count)
    storage.set('access_token', 'direct-B')
    await resolveMediaAccess(path)
    expect(adapter).toHaveBeenCalledTimes(count + 1)
    store.logout()
    await expect(resolveMediaAccess(path)).rejects.toThrow('authentication')
  })

  it.each(['success', 'unauthorized', 'disabled'])('ignores late A getMe %s after B login', async outcome => {
    const store = await login('A')
    const sent = deferred<InternalAxiosRequestConfig>()
    const result = deferred<AxiosResponse>()
    adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) => {
      sent.resolve(config)
      return result.promise
    })
    const pending = store.fetchCurrentUser()
    const config = await sent.promise
    await login('B')
    if (outcome === 'success') result.resolve(response(config, { ...account('A').user, username: 'Late A' }))
    else result.reject(failure(config, outcome === 'disabled' ? 403 : 401, disabledDetail))
    await pending
    expectAccount('B')
  })

  it('does not resurrect the current user after logout', async () => {
    const store = await login('A')
    const sent = deferred<InternalAxiosRequestConfig>()
    const result = deferred<AxiosResponse>()
    adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) => { sent.resolve(config); return result.promise })
    const pending = store.fetchCurrentUser()
    const config = await sent.promise
    store.logout()
    result.resolve(response(config, account('A').user))
    await pending
    expect(store.user).toBeNull()
    expect(store.token).toBeNull()
  })

  it('updates the active user from the existing API response shape', async () => {
    const store = await login('A')
    const updated: UserResponse = { ...account('A').user, username: 'Updated' }
    adapter.mockImplementationOnce((config: InternalAxiosRequestConfig) => Promise.resolve(response(config, updated)))
    await store.fetchCurrentUser()
    expect(store.user).toEqual(updated)
  })
})
