import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { toPng } from 'html-to-image'
import client, { setSessionToken } from '@/api/client'
import { clearMediaAccess } from '@/api/mediaAccess'
import MediaDisplay from '@/components/common/MediaDisplay.vue'
import { exportAndDownloadPng, exportToPng } from './share'

vi.mock('html-to-image', () => ({ toPng: vi.fn(async () => 'data:image/png;base64,exported') }))
let wrapper: ReturnType<typeof mount>
let token: string | null
const fetcher = vi.fn()

beforeEach(async () => {
  token = 'account-a'
  vi.stubGlobal('localStorage', {
    getItem: (key: string) => key === 'access_token' ? token : null,
    setItem: (key: string, value: string) => { if (key === 'access_token') token = value },
    removeItem: (key: string) => { if (key === 'access_token') token = null },
  })
  clearMediaAccess()
  vi.mocked(toPng).mockClear()
  fetcher.mockReset().mockResolvedValue({ ok: true, blob: async () => new Blob(['verified image']) })
  vi.stubGlobal('fetch', fetcher)
  vi.spyOn(client, 'post').mockImplementation(async (_url, data: any) => ({ items: data.paths.map((path: string) => ({
    path, url: `${path}?access=report-grant`, expires_at: new Date(Date.now() + 600_000).toISOString(),
  })) }))
  vi.spyOn(HTMLImageElement.prototype, 'complete', 'get').mockReturnValue(true)
  vi.spyOn(HTMLImageElement.prototype, 'naturalWidth', 'get').mockReturnValue(16)
  vi.spyOn(URL, 'createObjectURL').mockReturnValue('blob:export-bytes')
  vi.spyOn(URL, 'revokeObjectURL').mockImplementation(() => {})
  wrapper = mount({ components: { MediaDisplay }, template: '<div><MediaDisplay src="/uploads/account-a/pet/image.jpg" /></div>' })
  await flushPromises()
})

afterEach(() => {
  wrapper.unmount()
  clearMediaAccess()
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  vi.useRealTimers()
})

describe('private report exports', () => {
  it('awaits verified private bytes and gives the renderer only a local source', async () => {
    let finish!: (value: unknown) => void
    fetcher.mockImplementationOnce(() => new Promise(resolve => { finish = resolve }))
    vi.mocked(toPng).mockImplementationOnce(async element => {
      expect(element.querySelector('img')!.src).toBe('blob:export-bytes')
      return 'data:image/png;base64,exported'
    })
    const exported = exportToPng(wrapper.element as HTMLElement)
    await flushPromises()
    expect(toPng).not.toHaveBeenCalled()
    finish({ ok: true, blob: async () => new Blob(['image']) })
    await expect(exported).resolves.toContain('exported')
    expect(fetcher).toHaveBeenCalledWith(expect.stringContaining('?access=report-grant'), expect.objectContaining({
      credentials: 'omit', redirect: 'error', referrerPolicy: 'no-referrer',
    }))
    expect(wrapper.get('img').attributes('src')).toContain('?access=report-grant')
    expect(wrapper.attributes('src')).toBeUndefined()
    expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:export-bytes')
  })

  it('fails instead of silently exporting a missing or revoked private image', async () => {
    fetcher.mockResolvedValue({ ok: false, status: 403 })
    await expect(exportToPng(wrapper.element as HTMLElement)).rejects.toThrow('download failed')
    expect(fetcher).toHaveBeenCalledTimes(2)
    expect(toPng).not.toHaveBeenCalled()
  })

  it('refuses an export completed after logout and never restores old signed sources', async () => {
    let finish!: (value: string) => void
    vi.mocked(toPng).mockImplementationOnce(() => new Promise(resolve => { finish = resolve }))
    const exported = exportToPng(wrapper.element as HTMLElement).catch(error => error)
    await flushPromises()
    expect(toPng).toHaveBeenCalledOnce()
    setSessionToken(null)
    await flushPromises()
    finish('data:image/png;base64,old-account')
    expect(await exported).toBeInstanceOf(Error)
    expect(wrapper.html()).not.toContain('access=')
    expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:export-bytes')
  })

  it('serializes exports of the same root so no revoked Blob URL is restored', async () => {
    let finish!: (value: string) => void
    vi.mocked(toPng).mockImplementationOnce(() => new Promise(resolve => { finish = resolve }))
    const first = exportToPng(wrapper.element as HTMLElement)
    await flushPromises()
    const second = exportToPng(wrapper.element as HTMLElement)
    await flushPromises()
    expect(toPng).toHaveBeenCalledOnce()
    finish('data:image/png;base64,first')
    await Promise.all([first, second])
    expect(toPng).toHaveBeenCalledTimes(2)
    expect(wrapper.get('img').attributes('src')).toContain('?access=report-grant')
  })

  it('rejects changed canonical media while the renderer is working', async () => {
    let finish!: (value: string) => void
    vi.mocked(toPng).mockImplementationOnce(() => new Promise(resolve => { finish = resolve }))
    const exported = exportToPng(wrapper.element as HTMLElement).catch(error => error)
    await flushPromises()
    wrapper.get('img').element.dataset.mediaSource = '/uploads/another-pet.jpg'
    finish('data:image/png;base64,stale')
    expect(await exported).toBeInstanceOf(Error)
  })

  it('bounds stalled rendering and releases the temporary sources', async () => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] })
    vi.mocked(toPng).mockImplementationOnce(() => new Promise(() => {}))
    const exported = exportToPng(wrapper.element as HTMLElement).catch(error => error)
    await flushPromises()
    await vi.advanceTimersByTimeAsync(30_000)
    expect(await exported).toEqual(expect.objectContaining({ message: 'Report export timed out' }))
    expect(wrapper.get('img').attributes('src')).toContain('?access=report-grant')
    expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:export-bytes')
  })

  it('keeps a queued export bound to its initiating session and never downloads after logout', async () => {
    vi.mocked(toPng).mockImplementationOnce(() => new Promise(() => {}))
    const click = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {})
    const first = exportAndDownloadPng(wrapper.element as HTMLElement).catch(error => error)
    await flushPromises()
    const second = exportAndDownloadPng(wrapper.element as HTMLElement).catch(error => error)
    setSessionToken(null)
    expect(await first).toBeInstanceOf(Error)
    expect(await second).toBeInstanceOf(Error)
    expect(toPng).toHaveBeenCalledOnce()
    expect(click).not.toHaveBeenCalled()
  })
})
