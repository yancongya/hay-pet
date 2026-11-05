import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises } from '@vue/test-utils'
import type { AxiosAdapter, AxiosResponse, InternalAxiosRequestConfig } from 'axios'
import client, { setSessionToken } from './client'
import { clearMediaAccess, downloadMedia, ownedUploadPath, readMediaBlob, resolveMediaAccess } from './mediaAccess'
import { resolveMediaUrl } from './media'

const originalAdapter = client.defaults.adapter
let storage: Map<string, string>
const adapter = vi.fn<AxiosAdapter>()
let interceptor: number

function result(config: InternalAxiosRequestConfig, data: unknown): AxiosResponse {
  return { config, data, status: 200, statusText: 'OK', headers: {} }
}

function grant(path: string, name = 'grant') {
  return { path, url: `${path}?access=${name}`, expires_at: new Date(Date.now() + 600_000).toISOString() }
}

function deferred<T>() {
  let resolve!: (value: T) => void
  const promise = new Promise<T>(yes => { resolve = yes })
  return { promise, resolve }
}

beforeEach(() => {
  storage = new Map([['access_token', 'account-a']])
  vi.stubGlobal('localStorage', {
    getItem: (key: string) => storage.get(key) ?? null,
    setItem: (key: string, value: string) => storage.set(key, value),
    removeItem: (key: string) => storage.delete(key),
  })
  adapter.mockReset()
  adapter.mockImplementation(async config => result(config, {
    items: (JSON.parse(config.data).paths as string[]).map(path => grant(path)),
  }))
  client.defaults.adapter = adapter
  interceptor = client.interceptors.request.use(config => {
    expect(config.adapter).toBe('fetch')
    expect(config.fetchOptions).toEqual({ redirect: 'error', referrerPolicy: 'no-referrer' })
    config.adapter = adapter
    return config
  })
  clearMediaAccess()
})

afterEach(() => {
  clearMediaAccess()
  client.defaults.adapter = originalAdapter
  client.interceptors.request.eject(interceptor)
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  vi.useRealTimers()
})

describe('private media access', () => {
  it('deduplicates canonical identities and batches at most 100 without mutating URLs', async () => {
    const paths = Array.from({ length: 101 }, (_, index) => `/uploads/${index}.jpg`)
    const results = await Promise.all([
      ...paths.map(path => resolveMediaAccess(path)),
      resolveMediaAccess(resolveMediaUrl(paths[0])),
    ])
    expect(adapter).toHaveBeenCalledTimes(2)
    expect(adapter.mock.calls.map(([config]) => JSON.parse(config.data).paths.length)).toEqual([100, 1])
    expect(adapter.mock.calls[0]![0].headers.Authorization).toBe('Bearer account-a')
    expect(adapter.mock.calls[0]![0].url).toBe('/media/read-urls')
    expect(results[0]).toEqual(results.at(-1))
    expect(resolveMediaUrl(paths[0])).not.toContain('access=')
    expect(paths[0]).toBe('/uploads/0.jpg')
    await resolveMediaAccess(paths[0])
    expect(adapter).toHaveBeenCalledTimes(2)
    expect([...storage.keys()]).toEqual(['access_token'])
  })

  it('preserves assets, blobs and foreign origins without requesting authorization', async () => {
    for (const source of ['/defaults/avatar.svg', '/assets/avatar.png', 'blob:preview', 'data:image/png;base64,AA',
      'https://foreign.test/uploads/a.png', '//foreign.test/uploads/a.png', 'https://foreign.test/a.jpg']) {
      expect((await resolveMediaAccess(source)).url).toBe(source)
      expect(ownedUploadPath(source)).toBeNull()
    }
    expect(adapter).not.toHaveBeenCalled()
  })

  it.each([
    '/uploads/a/../b.jpg', '/elsewhere/../uploads/b.jpg', '/uploads/../assets/b.jpg',
    '/uploads/%62.jpg', '/%75ploads/b.jpg', '/uploads/a%2fb.jpg', '/uploads/%252e%252e/b.jpg',
    '/uploads/a//b.jpg', '/uploads/a\\b.jpg', '/uploads/a..jpg',
    'https://foreign.test/uploads/a.jpg?access=private',
    '//foreign.test/image.jpg?%61ccess=private',
  ])('never dispatches or displays an unsafe source: %s', async source => {
    expect(ownedUploadPath(source)).toBeNull()
    await expect(resolveMediaAccess(source)).rejects.toThrow()
    expect(adapter).not.toHaveBeenCalled()
  })

  it.each([
    '/uploads/accounts/user-id/file.jpg',
    '/uploads/defaults/accounts/user-id/avatar.svg',
    '/uploads/defaults/global/avatar.webp',
  ])('delegates supported avatar/import namespace ownership to the backend: %s', async path => {
    expect(ownedUploadPath(path)).toBe(path)
    expect((await resolveMediaAccess(path)).url).toContain(`${path}?access=`)
    expect(JSON.parse(adapter.mock.calls[0]![0].data).paths).toEqual([path])
  })

  it.each([
    { url: 'https://foreign.test/uploads/a.jpg?access=leak' },
    { url: '/uploads/other.jpg?access=wrong' },
    { url: '/uploads/a.jpg?access=grant&token=broad-token' },
    { url: '/uploads/a.jpg' },
    { url: '/uploads/a.jpg?access=one&access=two' },
    { url: '/uploads/a.jpg?access=grant#fragment' },
    { url: '/uploads/a.jpg?access=grant#' },
    { url: '/uploads/%61.jpg?access=grant' },
    { url: '/uploads/other/../a.jpg?access=grant' },
    { expires_at: 'invalid' },
    { expires_at: '2000-01-01T00:00:00Z' },
  ])('rejects malformed or foreign grant responses: %j', async patch => {
    adapter.mockImplementationOnce(async config => result(config, { items: [{ ...grant('/uploads/a.jpg'), ...patch }] }))
    await expect(resolveMediaAccess('/uploads/a.jpg')).rejects.toThrow('unavailable')
    expect((await resolveMediaAccess('/uploads/a.jpg')).url).toContain('?access=grant')
    expect(adapter).toHaveBeenCalledTimes(2)
  })

  it('rejects grants beyond the ten-minute contract and non-UTC expiry', async () => {
    for (const expires_at of [new Date(Date.now() + 3_600_000).toISOString(), '2099-01-01T08:00:00+08:00']) {
      adapter.mockImplementationOnce(async config => result(config, { items: [{ ...grant('/uploads/a.jpg'), expires_at }] }))
      await expect(resolveMediaAccess('/uploads/a.jpg')).rejects.toThrow('unavailable')
    }
  })

  it('renews near expiry and coalesces concurrent failed-URL retries', async () => {
    const now = Date.now()
    const clock = vi.spyOn(Date, 'now').mockReturnValue(now)
    const first = await resolveMediaAccess('/uploads/a.jpg')
    clock.mockReturnValue(now + 571_000)
    await resolveMediaAccess('/uploads/a.jpg')
    expect(adapter).toHaveBeenCalledTimes(2)
    await Promise.all([resolveMediaAccess('/uploads/a.jpg', first.url), resolveMediaAccess('/uploads/a.jpg', first.url)])
    expect(adapter).toHaveBeenCalledTimes(3)
  })

  it.each(['hook', 'storage', 'logout'])('refuses old-account responses and invalidates cache via %s', async change => {
    await resolveMediaAccess('/uploads/cached.jpg')
    const delayed = deferred<AxiosResponse>()
    let config!: InternalAxiosRequestConfig
    adapter.mockImplementationOnce(request => { config = request; return delayed.promise })
    const waiting = resolveMediaAccess('/uploads/slow.jpg').catch(error => error)
    await flushPromises()
    if (change === 'hook') setSessionToken('account-b')
    else if (change === 'logout') setSessionToken(null)
    else storage.set('access_token', 'account-b')
    delayed.resolve(result(config, { items: [grant('/uploads/slow.jpg', 'old')] }))
    expect(await waiting).toBeInstanceOf(Error)
    if (change === 'logout') await expect(resolveMediaAccess('/uploads/cached.jpg')).rejects.toThrow('authentication')
    else {
      await resolveMediaAccess('/uploads/cached.jpg')
      expect(adapter.mock.calls.at(-1)![0].headers.Authorization).toBe('Bearer account-b')
    }
  })

  it('does not dispatch queued A requests as account B', async () => {
    const waiting = resolveMediaAccess('/uploads/a.jpg').catch(error => error)
    setSessionToken('account-b')
    expect(await waiting).toBeInstanceOf(Error)
    await flushPromises()
    expect(adapter).not.toHaveBeenCalled()
  })

  it('isolates a denied file from the rest of a batch', async () => {
    adapter.mockImplementationOnce(async () => { throw { response: { status: 404 } } })
    adapter.mockImplementationOnce(async () => { throw { response: { status: 404 } } })
    const [denied, valid] = await Promise.allSettled([
      resolveMediaAccess('/uploads/deleted.jpg'), resolveMediaAccess('/uploads/valid.jpg'),
    ])
    expect(denied.status).toBe('rejected')
    expect(valid.status).toBe('fulfilled')
    expect(adapter).toHaveBeenCalledTimes(3)
  })

  it('downloads only an accessible source without Authorization, cookies or redirects', async () => {
    const fetcher = vi.fn().mockResolvedValue({ ok: true, blob: async () => new Blob(['image']) })
    vi.stubGlobal('fetch', fetcher)
    vi.spyOn(URL, 'createObjectURL').mockReturnValue('blob:download')
    vi.spyOn(URL, 'revokeObjectURL').mockImplementation(() => {})
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {})
    await downloadMedia('/uploads/a.jpg', 'a.jpg')
    expect(fetcher).toHaveBeenCalledWith(`${window.location.origin}/uploads/a.jpg?access=grant`, expect.objectContaining({
      credentials: 'omit', redirect: 'error', referrerPolicy: 'no-referrer',
    }))
    expect(click).toHaveBeenCalledOnce()
  })

  it.each(['headers', 'body'])('bounds stalled download %s with a total timeout', async stage => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] })
    const never = new Promise<Response>(() => {})
    const fetcher = vi.fn().mockResolvedValue({ ok: true, blob: () => never })
    if (stage === 'headers') fetcher.mockReturnValue(never)
    vi.stubGlobal('fetch', fetcher)
    const result = readMediaBlob('/uploads/a.jpg').catch(error => error)
    await flushPromises()
    await vi.advanceTimersByTimeAsync(60_000)
    expect(await result).toEqual(expect.objectContaining({ message: expect.stringContaining('timed out') }))
    expect(fetcher.mock.calls[0]![1].signal.aborted).toBe(true)
  })

  it('aborts an in-flight download on logout without triggering a save', async () => {
    const fetcher = vi.fn().mockReturnValue(new Promise(() => {}))
    vi.stubGlobal('fetch', fetcher)
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {})
    const result = downloadMedia('/uploads/a.jpg', 'a.jpg').catch(error => error)
    await flushPromises()
    setSessionToken(null)
    expect(await result).toBeInstanceOf(Error)
    expect(fetcher.mock.calls[0]![1].signal.aborted).toBe(true)
    expect(click).not.toHaveBeenCalled()
  })

  it('rejects oversized responses before buffering their body', async () => {
    const blob = vi.fn()
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({ ok: true, headers: new Headers({ 'content-length': String(101 * 1024 * 1024) }), blob }))
    await expect(readMediaBlob('/uploads/a.jpg')).rejects.toThrow('size limit')
    expect(blob).not.toHaveBeenCalled()
  })

  it('enforces a streamed byte limit even without a Content-Length', async () => {
    const cancel = vi.fn().mockResolvedValue(undefined)
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({
      ok: true, headers: new Headers(), body: { getReader: () => ({
        read: async () => ({ done: false, value: { byteLength: 101 * 1024 * 1024 } }), cancel,
      }) },
    }))
    await expect(readMediaBlob('/uploads/a.jpg')).rejects.toThrow('size limit')
    expect(cancel).toHaveBeenCalledOnce()
  })

  it('does not download a foreign URL carrying a grant', async () => {
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {})
    await expect(downloadMedia('https://foreign.test/image.jpg?access=secret', 'a.jpg')).rejects.toThrow()
    expect(click).not.toHaveBeenCalled()
    expect(adapter).not.toHaveBeenCalled()
  })
})
