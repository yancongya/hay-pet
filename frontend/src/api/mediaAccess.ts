import { shallowRef } from 'vue'
import client, { onSessionTokenChange } from './client'
import { resolveMediaUrl } from './media'

export interface MediaAccess {
  url: string
  expiresAt?: number
}

interface PendingAccess {
  promise: Promise<MediaAccess>
  resolve: (access: MediaAccess) => void
  reject: (error: Error) => void
}

// Grants are transport state only. Never put this cache in Pinia or storage.
const cache = new Map<string, MediaAccess>()
const pending = new Map<string, PendingAccess>()
const queued = new Map<string, PendingAccess>()
const downloads = new Set<AbortController>()
export const mediaSessionVersion = shallowRef(0)
let sessionToken: string | null = null
let sessionGuard: (() => string | null) | null = null
let scheduled = false
const RENEW_WINDOW = 30_000
const MAX_GRANT_TTL = 600_000
const READ_TIMEOUT = 60_000
const MAX_READ_BYTES = 100 * 1024 * 1024

export function bindMediaSession(getToken: () => string | null) {
  sessionGuard = getToken
  clearMediaAccess()
  return () => {
    if (sessionGuard === getToken) {
      sessionGuard = null
      clearMediaAccess()
    }
  }
}

function matchesSession(token: string | null) {
  return token === localStorage.getItem('access_token') && (!sessionGuard || sessionGuard() === token)
}

export function clearMediaAccess() {
  for (const controller of downloads) controller.abort(new Error('Media session changed'))
  cache.clear()
  for (const entry of pending.values()) entry.reject(new Error('Media session changed'))
  pending.clear()
  queued.clear()
  sessionToken = localStorage.getItem('access_token')
  mediaSessionVersion.value++
}

onSessionTokenChange(clearMediaAccess)
if (typeof window !== 'undefined') {
  window.addEventListener('storage', event => {
    if (event.key === 'access_token' || event.key === null) clearMediaAccess()
  })
}

function syncSession() {
  if (sessionToken !== localStorage.getItem('access_token')) clearMediaAccess()
  return mediaSessionVersion.value
}

export function captureMediaSession() {
  const version = syncSession()
  const token = sessionToken
  return () => version === mediaSessionVersion.value && matchesSession(token)
}

function inspectSource(source: string) {
  const api = new URL(resolveMediaUrl('/uploads/_'), window.location.origin)
  const url = new URL(source, api.origin)
  // Inspect the unnormalized path too: URL parsing erases dot segments and
  // backslashes before we can check the backend's canonical-key contract.
  const rawPath = source.replace(/^(?:https?:)?\/\/[^/?#]*/i, '').split(/[?#]/)[0] || '/'
  let decoded = rawPath
  try { decoded = decodeURIComponent(rawPath) } catch { /* rejected below for private paths */ }
  const privatePath = url.origin === api.origin &&
    [rawPath, decoded, url.pathname].some(path => path.startsWith('/uploads/'))
  const canonical = privatePath && rawPath.startsWith('/uploads/') && rawPath === url.pathname && rawPath.length <= 1024 &&
    !url.username && !url.password && /^https?:$/.test(url.protocol) &&
    rawPath.slice('/uploads/'.length).split('/').every(part =>
      /^[A-Za-z0-9][A-Za-z0-9._-]{0,254}$/.test(part) && !part.includes('..') && !part.endsWith('.'))
  return { url, privatePath, path: canonical ? rawPath : null }
}

/** Only exact canonical keys on our API origin can request grants. */
export function ownedUploadPath(source?: string | null): string | null {
  if (!source) return null
  try { return inspectSource(source).path } catch { return null }
}

export function publicMediaSource(source: string): string {
  // Do not create executable URLs from user-controlled media fields.
  if (/^\s*(javascript|vbscript):/i.test(source)) return ''
  if (!source || /^(blob:|data:)/i.test(source)) return source
  try {
    const { url, privatePath } = inspectSource(source)
    if (privatePath || [...url.searchParams.keys()].some(key => key.toLowerCase() === 'access')) return ''
  } catch { return '' }
  return resolveMediaUrl(source)
}

async function requestBatch(entries: [string, PendingAccess][], version: number, token: string) {
  const current = () => version === mediaSessionVersion.value && matchesSession(token)
  try {
    if (!current()) throw new Error('Media session changed')
    const response = await client.post<never, { items: { path: string; url: string; expires_at: string }[] }>(
      '/media/read-urls', { paths: entries.map(([path]) => path) },
      // Guard the queued request in the existing HTTP interceptor as well.
      { _sessionBound: true, _sessionToken: token, adapter: 'fetch',
        withCredentials: false, fetchOptions: { redirect: 'error', referrerPolicy: 'no-referrer' },
      } as Parameters<typeof client.post>[2],
    )
    if (!current()) throw new Error('Media session changed')
    for (const [path, entry] of entries) {
      const matches = Array.isArray(response.items) ? response.items.filter(item => item?.path === path) : []
      const item = matches.length === 1 ? matches[0] : null
      const expiresAt = Date.parse(item?.expires_at || '')
      const url = item && typeof item.url === 'string' ? new URL(item.url, resolveMediaUrl(path)) : null
      if (!url || ownedUploadPath(item!.url) !== path || item!.url.includes('#') ||
          url.searchParams.size !== 1 || !/^[A-Za-z0-9._~-]{1,4096}$/.test(url.searchParams.get('access') || '') ||
          !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|\+00:00)$/.test(item!.expires_at) ||
          !Number.isFinite(expiresAt) || expiresAt <= Date.now() + RENEW_WINDOW || expiresAt > Date.now() + MAX_GRANT_TTL) {
        entry.reject(new Error('Media access unavailable'))
        continue
      }
      const access = { url: url.href, expiresAt }
      cache.set(path, access)
      entry.resolve(access)
    }
  } catch (error) {
    // A single removed file must not prevent a whole visible album from loading.
    const status = (error as { response?: { status?: number } })?.response?.status
    if (current() && entries.length > 1 && (status === 403 || status === 404)) {
      for (const entry of entries) await requestBatch([entry], version, token)
    } else {
      for (const [, entry] of entries) entry.reject(new Error('Media access unavailable'))
    }
  } finally {
    for (const [path, entry] of entries) {
      if (pending.get(path) === entry) pending.delete(path)
    }
  }
}

function flushQueue() {
  scheduled = false
  const entries = [...queued]
  queued.clear()
  const version = mediaSessionVersion.value
  const token = sessionToken
  if (!token) return
  for (let index = 0; index < entries.length; index += 100) {
    void requestBatch(entries.slice(index, index + 100), version, token)
  }
}

export function resolveMediaAccess(source?: string | null, failedUrl?: string): Promise<MediaAccess> {
  syncSession()
  const path = ownedUploadPath(source)
  if (!path) {
    const url = publicMediaSource(source || '')
    return source && !url ? Promise.reject(new Error('Invalid media source')) : Promise.resolve({ url })
  }
  if (!sessionToken || !matchesSession(sessionToken) || sessionToken === 'demo-token' || sessionToken.startsWith('dev-mock-')) {
    return Promise.reject(new Error('Media authentication required'))
  }
  const cached = cache.get(path)
  if (cached && cached.expiresAt! > Date.now() + RENEW_WINDOW && cached.url !== failedUrl) {
    return Promise.resolve(cached)
  }
  const existing = pending.get(path)
  if (existing) return existing.promise
  cache.delete(path)
  let resolve!: PendingAccess['resolve']
  let reject!: PendingAccess['reject']
  const promise = new Promise<MediaAccess>((res, rej) => { resolve = res; reject = rej })
  const entry = { promise, resolve, reject }
  pending.set(path, entry)
  queued.set(path, entry)
  if (!scheduled) {
    scheduled = true
    queueMicrotask(flushQueue)
  }
  return promise
}

export async function readMediaBlob(source: string) {
  const current = captureMediaSession()
  const controller = new AbortController()
  downloads.add(controller)
  const assertCurrent = () => {
    if (controller.signal.aborted) throw controller.signal.reason
    if (!current()) throw new Error('Media session changed')
  }
  const interrupted = new Promise<never>((_resolve, reject) => {
    controller.signal.addEventListener('abort', () => reject(controller.signal.reason), { once: true })
  })
  const timer = setTimeout(() => controller.abort(new Error('Media download timed out')), READ_TIMEOUT)
  const read = async () => {
    let access = await resolveMediaAccess(source)
    assertCurrent()
    if (!access.url) throw new Error('Media download unavailable')
    const request = (url: string) => fetch(url, {
      credentials: 'omit', redirect: 'error', referrerPolicy: 'no-referrer', signal: controller.signal,
    })
    let response = await request(access.url)
    assertCurrent()
    if (ownedUploadPath(source) && (response.status === 401 || response.status === 403)) {
      void response.body?.cancel().catch(() => {})
      access = await resolveMediaAccess(source, access.url)
      assertCurrent()
      response = await request(access.url)
      assertCurrent()
    }
    if (!response.ok) throw new Error('Media download failed')
    if (Number(response.headers?.get('content-length')) > MAX_READ_BYTES) throw new Error('Media exceeds download size limit')
    let blob: Blob
    if (response.body) {
      const reader = response.body.getReader()
      const chunks: BlobPart[] = []
      let size = 0
      try {
        while (true) {
          const { done, value } = await reader.read()
          assertCurrent()
          if (done) break
          size += value.byteLength
          if (size > MAX_READ_BYTES) throw new Error('Media exceeds download size limit')
          chunks.push(new Uint8Array(value))
        }
      } finally {
        void reader.cancel().catch(() => {})
      }
      blob = new Blob(chunks, { type: response.headers.get('content-type') || '' })
    } else {
      blob = await response.blob()
      if (blob.size > MAX_READ_BYTES) throw new Error('Media exceeds download size limit')
    }
    assertCurrent()
    return blob
  }
  try {
    return await Promise.race([read(), interrupted])
  } finally {
    clearTimeout(timer)
    downloads.delete(controller)
    controller.abort(new Error('Media download closed'))
  }
}

export async function downloadMedia(source: string, filename: string) {
  const current = captureMediaSession()
  if (!ownedUploadPath(source)) {
    const { url } = await resolveMediaAccess(source)
    if (!current()) throw new Error('Media session changed')
    if (!url) throw new Error('Media download unavailable')
    const link = document.createElement('a')
    link.href = url
    link.download = filename
    link.rel = 'noreferrer'
    link.click()
    return
  }
  const blob = await readMediaBlob(source)
  if (!current()) throw new Error('Media session changed')
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = filename
  link.click()
  setTimeout(() => URL.revokeObjectURL(url), 0)
}
