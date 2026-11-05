import { nextTick, onScopeDispose, ref, toValue, watch, type MaybeRefOrGetter, type Ref } from 'vue'
import { captureMediaSession, mediaSessionVersion, ownedUploadPath, publicMediaSource, resolveMediaAccess } from '@/api/mediaAccess'

const wakeVersion = ref(0)
if (typeof window !== 'undefined') {
  const wake = () => { if (document.visibilityState !== 'hidden') wakeVersion.value++ }
  window.addEventListener('online', wake)
  window.addEventListener('focus', wake)
  document.addEventListener('visibilitychange', wake)
}

export function useMediaSource(source: MaybeRefOrGetter<string | null | undefined>) {
  const src = ref('')
  const loading = ref(false)
  const error = ref(false)
  let sequence = 0
  let disposed = false
  let retried = false
  let renewal: ReturnType<typeof setTimeout> | undefined
  let expiration: ReturnType<typeof setTimeout> | undefined
  let expiresAt = 0

  async function ready(failedUrl?: string, background = false) {
    const input = toValue(source) || ''
    const current = captureMediaSession()
    const request = ++sequence
    clearTimeout(renewal)
    loading.value = !!input && !(background && src.value)
    error.value = false
    try {
      const access = await resolveMediaAccess(input, failedUrl)
      if (disposed || request !== sequence || !current() || input !== (toValue(source) || '')) {
        throw new Error('Media source changed')
      }
      src.value = access.url
      error.value = false
      expiresAt = access.expiresAt || 0
      clearTimeout(expiration)
      if (access.expiresAt) {
        expiration = setTimeout(() => {
          if (current() && expiresAt <= Date.now()) {
            src.value = ''
            error.value = true
            loading.value = false
          }
        }, Math.max(0, expiresAt - Date.now()))
        renewal = setTimeout(() => { void ready(undefined, true).catch(() => {}) },
          Math.max(1000, access.expiresAt - Date.now() - 30_000))
      }
      return access.url
    } catch (failure) {
      if (!disposed && request === sequence && current()) {
        if (!failedUrl && src.value && expiresAt > Date.now()) {
          renewal = setTimeout(() => { void ready(undefined, true).catch(() => {}) },
            Math.min(5000, expiresAt - Date.now()))
        } else {
          src.value = ''
          error.value = true
        }
      }
      throw failure
    } finally {
      if (request === sequence) loading.value = false
    }
  }

  async function retry() {
    clearTimeout(renewal)
    clearTimeout(expiration)
    expiresAt = 0
    if (retried || !ownedUploadPath(toValue(source))) {
      error.value = true
      src.value = ''
      return
    }
    retried = true
    const failedUrl = src.value
    const input = toValue(source)
    const current = captureMediaSession()
    const request = ++sequence
    // A same-second reissue may return an identical grant. Remove the failed
    // transport source for one render so assigning it again performs a load.
    src.value = ''
    loading.value = true
    await nextTick()
    if (disposed || request !== sequence || !current() || input !== toValue(source)) return
    await ready(failedUrl).catch(() => {})
  }

  watch([() => toValue(source), mediaSessionVersion], () => {
    sequence++
    clearTimeout(renewal)
    clearTimeout(expiration)
    expiresAt = 0
    retried = false
    const input = toValue(source) || ''
    // Public defaults and object URLs remain synchronous for upload previews.
    src.value = publicMediaSource(input)
    void ready().catch(() => {})
  }, { immediate: true, flush: 'sync' })

  watch(wakeVersion, () => {
    if (ownedUploadPath(toValue(source)) && (!src.value || error.value || expiresAt <= Date.now() + 30_000)) {
      retried = false
      void ready(undefined, true).catch(() => {})
    }
  })

  onScopeDispose(() => {
    disposed = true
    sequence++
    clearTimeout(renewal)
    clearTimeout(expiration)
  })

  return { src, loading, error, ready, retry, loaded: () => { retried = false } }
}

/** Preserve a media element's transport state without firing business actions. */
export function useMediaPlayback(
  source: MaybeRefOrGetter<string | null | undefined>,
  element: Ref<HTMLMediaElement | null>,
) {
  const access = useMediaSource(source)
  let identity = toValue(source)
  let version = mediaSessionVersion.value
  let disposed = false
  const restoring = ref(false)
  let saved: { time: number; paused: boolean; ended: boolean; volume: number; muted: boolean; rate: number } | null = null

  watch(access.src, (_next, previous) => {
    const same = identity === toValue(source) && version === mediaSessionVersion.value
    const player = element.value
    if (!same) {
      saved = null
      player?.pause()
    } else if (previous && player) {
      saved = {
        time: player.currentTime, paused: player.paused, ended: player.ended, volume: player.volume,
        muted: player.muted, rate: player.playbackRate,
      }
    }
    identity = toValue(source)
    version = mediaSessionVersion.value
  }, { flush: 'sync' })

  watch([() => toValue(source), mediaSessionVersion], () => {
    saved = null
    element.value?.pause()
  }, { flush: 'sync' })
  onScopeDispose(() => {
    disposed = true
    saved = null
    if (element.value && !element.value.paused) element.value.pause()
  })

  async function loadedMetadata() {
    const player = element.value
    const state = saved
    saved = null
    if (!player || !state) return
    const current = captureMediaSession()
    const input = toValue(source)
    const url = access.src.value
    if (state.paused || state.ended) player.pause()
    player.volume = state.volume
    player.muted = state.muted
    player.playbackRate = state.rate
    player.currentTime = Number.isFinite(player.duration) ? Math.min(state.time, player.duration) : state.time
    if (!state.paused && !state.ended) {
      restoring.value = true
      try {
        await player.play()
        if (disposed || !current() || input !== toValue(source) || url !== access.src.value || player !== element.value) player.pause()
      } catch { /* Native controls remain available when autoplay is denied. */ }
      finally { restoring.value = false }
    }
  }

  async function ready() {
    const current = captureMediaSession()
    const input = toValue(source)
    const url = await access.ready()
    await nextTick()
    if (disposed || !current() || input !== toValue(source) || url !== access.src.value || !url || !element.value) {
      throw new Error('Media unavailable')
    }
    return element.value
  }

  return { ...access, ready, sourceReady: access.ready, loadedMetadata, restoring }
}

const exportReadiness = new WeakMap<Element, () => Promise<unknown>>()

export function registerMediaExport(element: Element, ready: () => Promise<unknown>) {
  exportReadiness.set(element, ready)
  return () => exportReadiness.delete(element)
}

export async function prepareMediaExport(root: HTMLElement) {
  const current = captureMediaSession()
  await nextTick()
  const sources = [...root.querySelectorAll<HTMLElement>('[data-media-source]')]
  if (root.matches('[data-media-source]')) sources.push(root)
  await Promise.all(sources.map(element => exportReadiness.get(element)?.()))
  await nextTick()
  if (!current()) throw new Error('Media session changed')
  for (const element of root.querySelectorAll<HTMLElement>('[data-media-source]')) {
    if (element.dataset.mediaSource && element.dataset.mediaState !== 'ready') throw new Error('Media unavailable for export')
  }
  await Promise.all([...root.querySelectorAll('img')].map(image => new Promise<void>((resolve, reject) => {
    const cleanup = () => {
      clearTimeout(timer)
      image.removeEventListener('load', loaded)
      image.removeEventListener('error', failed)
    }
    const failed = () => { cleanup(); reject(new Error('Image unavailable for export')) }
    const loaded = () => { cleanup(); resolve() }
    const timer = setTimeout(failed, 15_000)
    if (image.complete) {
      if (image.naturalWidth) loaded()
      else failed()
    } else {
      image.addEventListener('load', loaded, { once: true })
      image.addEventListener('error', failed, { once: true })
    }
  })))
  if (!current()) throw new Error('Media session changed')
}
