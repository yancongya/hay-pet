import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import client, { setSessionToken } from '@/api/client'
import { clearMediaAccess } from '@/api/mediaAccess'
import { prepareMediaExport } from '@/composables/useMediaSource'
import MediaDisplay from './MediaDisplay.vue'
import RecordRow from './RecordRow.vue'
import LazyImage from '@/components/photo/LazyImage.vue'

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: (key: string) => key }) }))
const wrappers: ReturnType<typeof mount>[] = []
let storage: Map<string, string>
let grants = 0

beforeEach(() => {
  storage = new Map([['access_token', 'account-a']])
  vi.stubGlobal('localStorage', {
    getItem: (key: string) => storage.get(key) ?? null,
    setItem: (key: string, value: string) => storage.set(key, value),
    removeItem: (key: string) => storage.delete(key),
  })
  grants = 0
  clearMediaAccess()
  vi.spyOn(client, 'post').mockImplementation(async (_url, data: any) => ({ items: data.paths.map((path: string) => ({
    path, url: `${path}?access=grant-${++grants}`, expires_at: new Date(Date.now() + 600_000).toISOString(),
  })) }))
  vi.spyOn(HTMLMediaElement.prototype, 'pause').mockImplementation(() => {})
  vi.spyOn(HTMLMediaElement.prototype, 'play').mockResolvedValue()
})

afterEach(() => {
  wrappers.splice(0).forEach(wrapper => wrapper.unmount())
  clearMediaAccess()
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  vi.useRealTimers()
})

describe('shared media display', () => {
  it.each(['img', 'video', 'audio'] as const)('private %s sends CORS Origin without leaking a referrer', async type => {
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg', type } })
    wrappers.push(wrapper)
    await flushPromises()
    expect(wrapper.get(type).attributes('crossorigin')).toBe('anonymous')
    expect(wrapper.get(type).attributes('referrerpolicy')).toBe('no-referrer')
    await wrapper.setProps({ src: 'https://public.example/media.jpg' })
    await flushPromises()
    expect(wrapper.get(type).attributes('crossorigin')).toBeUndefined()
    expect(wrapper.get(type).attributes('src')).toBe('https://public.example/media.jpg')
  })

  it('never renders an empty img and switches safely from loading to accessible image', async () => {
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    expect(wrapper.find('img').exists()).toBe(false)
    expect(wrapper.attributes('data-media-state')).toBe('loading')
    await flushPromises()
    expect(wrapper.get('img').attributes('src')).toContain('/uploads/a.jpg?access=grant-1')
    expect(wrapper.attributes('data-media-source')).toBe('/uploads/a.jpg')
    await wrapper.setProps({ src: '' })
    expect(wrapper.find('img').exists()).toBe(false)
  })

  it('shows an error on grant failure and can retry without changing canonical props', async () => {
    vi.mocked(client.post).mockRejectedValueOnce(new Error('Offline'))
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    await flushPromises()
    expect(wrapper.attributes('data-media-state')).toBe('error')
    expect(wrapper.find('img').exists()).toBe(false)
    expect(wrapper.emitted('error')).toHaveLength(1)
    await (wrapper.vm as any).ready()
    await flushPromises()
    expect(wrapper.get('img').attributes('src')).toContain('access=')
    expect(wrapper.props('src')).toBe('/uploads/a.jpg')
  })

  it('retries one failed grant, then renders a normal terminal error', async () => {
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    await flushPromises()
    await wrapper.get('img').trigger('error')
    await flushPromises()
    expect(wrapper.get('img').attributes('src')).toContain('grant-2')
    await wrapper.get('img').trigger('error')
    await flushPromises()
    expect(wrapper.find('img').exists()).toBe(false)
    expect(wrapper.emitted('error')).toHaveLength(1)
    expect(client.post).toHaveBeenCalledTimes(2)
  })

  it('reloads a failed image even when the backend reissues the same grant within one second', async () => {
    vi.mocked(client.post).mockImplementation(async (_url, data: any) => ({ items: data.paths.map((path: string) => ({
      path, url: `${path}?access=same-grant`, expires_at: new Date(Date.now() + 600_000).toISOString(),
    })) }))
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    await flushPromises()
    const failedImage = wrapper.get('img').element
    await wrapper.get('img').trigger('error')
    await flushPromises()
    expect(wrapper.get('img').element).not.toBe(failedImage)
    expect(wrapper.get('img').attributes('src')).toContain('access=same-grant')
    expect(client.post).toHaveBeenCalledTimes(2)
  })

  it('clears the rendered grant on logout, including in-flight replies', async () => {
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    await flushPromises()
    setSessionToken(null)
    await flushPromises()
    expect(wrapper.find('img').exists()).toBe(false)
    expect(wrapper.html()).not.toContain('access=')
  })

  it.each([true, false])('preserves video transport state on renewal (paused=%s)', async paused => {
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.mp4', type: 'video', poster: '/uploads/thumb.jpg' } })
    wrappers.push(wrapper)
    await flushPromises()
    const player = wrapper.get('video').element
    player.currentTime = 42
    player.volume = 0.4
    player.muted = true
    player.playbackRate = 1.5
    Object.defineProperty(player, 'paused', { configurable: true, value: paused })
    const initial = player.src
    expect(player.poster).toContain('/uploads/thumb.jpg?access=')
    await wrapper.get('video').trigger('error')
    await flushPromises()
    expect(wrapper.get('video').element).toBe(player)
    expect(player.src).not.toBe(initial)
    player.currentTime = 0
    await wrapper.get('video').trigger('loadedmetadata')
    expect(player.currentTime).toBe(42)
    expect(player.volume).toBe(0.4)
    expect(player.muted).toBe(true)
    expect(player.playbackRate).toBe(1.5)
    expect(HTMLMediaElement.prototype.play).toHaveBeenCalledTimes(paused ? 0 : 1)
  })

  it('renews displayed sources before expiry', async () => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] })
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    await flushPromises()
    await vi.advanceTimersByTimeAsync(570_000)
    await flushPromises()
    expect(wrapper.get('img').attributes('src')).toContain('grant-2')
  })

  it('retains a valid source on transient renewal failure and retries before expiry', async () => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] })
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    await flushPromises()
    vi.mocked(client.post).mockRejectedValueOnce(new Error('Offline'))
    await vi.advanceTimersByTimeAsync(570_000)
    expect(wrapper.get('img').attributes('src')).toContain('grant-1')
    expect(wrapper.emitted('error')).toBeUndefined()
    await vi.advanceTimersByTimeAsync(5_000)
    expect(wrapper.get('img').attributes('src')).toContain('grant-2')
  })

  it('clears expired media even during a stalled renewal and recovers on focus', async () => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] })
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.mp4', type: 'video' } })
    wrappers.push(wrapper)
    await flushPromises()
    const player = wrapper.get('video').element
    player.currentTime = 42
    Object.defineProperty(player, 'paused', { configurable: true, value: false })
    vi.mocked(client.post).mockRejectedValueOnce(new Error('Offline'))
    await vi.advanceTimersByTimeAsync(570_000)
    vi.mocked(client.post).mockRejectedValue(new Error('Offline'))
    await vi.advanceTimersByTimeAsync(30_000)
    expect(wrapper.get('video').attributes('src')).toBeUndefined()
    vi.mocked(client.post).mockImplementation(async (_url, data: any) => ({ items: data.paths.map((path: string) => ({
      path, url: `${path}?access=recovered`, expires_at: new Date(Date.now() + 600_000).toISOString(),
    })) }))
    window.dispatchEvent(new Event('focus'))
    await flushPromises()
    expect(player.src).toContain('access=recovered')
    player.currentTime = 0
    await wrapper.get('video').trigger('loadedmetadata')
    expect(player.currentTime).toBe(42)
  })

  it('does not resume completed playback on URL renewal', async () => {
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.mp4', type: 'video' } })
    wrappers.push(wrapper)
    await flushPromises()
    const player = wrapper.get('video').element
    Object.defineProperty(player, 'ended', { configurable: true, value: true })
    Object.defineProperty(player, 'paused', { configurable: true, value: false })
    await wrapper.get('video').trigger('error')
    await flushPromises()
    await wrapper.get('video').trigger('loadedmetadata')
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled()
  })

  it('never gives a foreign grant URL to the DOM, including the first synchronous render', async () => {
    const wrapper = mount(MediaDisplay, { props: { src: 'https://foreign.test/image.jpg?access=secret' } })
    wrappers.push(wrapper)
    expect(wrapper.find('img').exists()).toBe(false)
    await flushPromises()
    expect(wrapper.find('img').exists()).toBe(false)
    expect(wrapper.attributes('data-media-state')).toBe('error')
    expect(client.post).not.toHaveBeenCalled()
  })

  it('pauses a renewal resume whose play promise completes after logout', async () => {
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.mp4', type: 'video' } })
    wrappers.push(wrapper)
    await flushPromises()
    const player = wrapper.get('video').element
    Object.defineProperty(player, 'paused', { configurable: true, value: false })
    await wrapper.get('video').trigger('error')
    await flushPromises()
    let finish!: () => void
    vi.mocked(HTMLMediaElement.prototype.play).mockImplementationOnce(() => new Promise<void>(resolve => { finish = resolve }))
    await wrapper.get('video').trigger('loadedmetadata')
    setSessionToken(null)
    await flushPromises()
    vi.mocked(HTMLMediaElement.prototype.pause).mockClear()
    finish()
    await flushPromises()
    expect(HTMLMediaElement.prototype.pause).toHaveBeenCalled()
    expect(wrapper.get('video').attributes('src')).toBeUndefined()
  })

  it('keeps lazy media mounted so an online wake can recover an initial failure', async () => {
    let intersect!: (entries: { isIntersecting: boolean }[]) => void
    vi.stubGlobal('IntersectionObserver', class {
      constructor(callback: typeof intersect) { intersect = callback }
      observe() {}
      disconnect() {}
    })
    vi.mocked(client.post).mockRejectedValueOnce(new Error('Offline'))
    const wrapper = mount(LazyImage, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    intersect([{ isIntersecting: true }])
    await flushPromises()
    expect(wrapper.find('.lazy-error').exists()).toBe(true)
    expect(wrapper.findComponent(MediaDisplay).exists()).toBe(true)
    window.dispatchEvent(new Event('online'))
    await flushPromises()
    await wrapper.get('img').trigger('load')
    expect(wrapper.find('.lazy-error').exists()).toBe(false)
    expect(wrapper.get('img').attributes('src')).toContain('grant-1')
  })

  it('clears a grant at its deadline even while the renewal response is pending', async () => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] })
    const wrapper = mount(MediaDisplay, { props: { src: '/uploads/a.jpg' } })
    wrappers.push(wrapper)
    await flushPromises()
    let finish!: (response: unknown) => void
    vi.mocked(client.post).mockImplementationOnce(() => new Promise(resolve => { finish = resolve }))
    await vi.advanceTimersByTimeAsync(600_000)
    expect(wrapper.find('img').exists()).toBe(false)
    finish({ items: [{ path: '/uploads/a.jpg', url: '/uploads/a.jpg?access=renewed', expires_at: new Date(Date.now() + 600_000).toISOString() }] })
    await flushPromises()
    expect(wrapper.get('img').attributes('src')).toContain('access=renewed')
  })

  it('keeps record identity and payloads canonical while thumbnail and preview share a grant', async () => {
    const images = ['/uploads/a.jpg']
    const wrapper = mount(RecordRow, { props: { title: 'Record', images }, global: { stubs: { teleport: true } } })
    wrappers.push(wrapper)
    await flushPromises()
    await wrapper.get('.image-thumb').trigger('click')
    await flushPromises()
    expect(wrapper.findAll('img')).toHaveLength(2)
    expect(client.post).toHaveBeenCalledTimes(1)
    expect(vi.mocked(client.post).mock.calls[0]![0]).toBe('/media/read-urls')
    expect(images).toEqual(['/uploads/a.jpg'])
    expect(wrapper.emitted('edit')).toBeUndefined()
    expect(wrapper.emitted('update:modelValue')).toBeUndefined()
  })

  it('waits for grant and image load before report export', async () => {
    const wrapper = mount({ components: { MediaDisplay }, template: '<div><MediaDisplay src="/uploads/a.jpg" /></div>' })
    wrappers.push(wrapper)
    await flushPromises()
    const done = vi.fn()
    const pending = prepareMediaExport(wrapper.element as HTMLElement).then(done)
    await flushPromises()
    expect(done).not.toHaveBeenCalled()
    await wrapper.get('img').trigger('load')
    await pending
    expect(done).toHaveBeenCalledOnce()
  })
})
