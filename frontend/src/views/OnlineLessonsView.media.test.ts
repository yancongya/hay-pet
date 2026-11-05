import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { reactive, ref } from 'vue'
import client, { setSessionToken } from '@/api/client'
import { clearMediaAccess } from '@/api/mediaAccess'
import OnlineLessonsView from './OnlineLessonsView.vue'
import type { MediaItem } from '@/api/media'

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: (key: string) => key }) }))
vi.mock('@/stores/auth', () => ({ useAuthStore: () => auth }))
vi.mock('@/stores/pet', () => ({ usePetStore: () => pets }))
vi.mock('@/stores/onlineLessons', () => ({ useOnlineLessonsStore: () => lessons }))
vi.mock('@/composables/useUserTags', () => ({ useUserTags: () => ({
  tags: ref([]), allTags: ref([]), load: async () => {}, resolve: (value: string) => value,
}) }))

const audio: MediaItem = {
  id: 'audio-a', pet_id: 'pet-a', name: 'Lesson.wav', url: '/uploads/account-a/pet-a/lesson.wav',
  type: 'audio', source: 'course', category: 'course_audio', tags: [],
  size_bytes: 42, is_favorite: false, created_at: '2026-11-05T00:00:00Z',
}
const auth = reactive({ token: 'account-a', user: { id: 'a' } })
const pets = reactive({ activePetId: 'pet-a' })
const lessons = reactive({
  stats: { totalSeconds: 0, totalAudio: 1, totalSessions: 0, activeDays: 0 },
  currentAudio: [audio], currentEvents: [], loading: false, error: null as string | null,
  fetchAll: vi.fn(async () => {}), recordPlayback: vi.fn(async () => {}),
  uploadAudio: vi.fn(), updateAudioTags: vi.fn(), deleteAudio: vi.fn(),
})
let wrapper: ReturnType<typeof mount>
let token: string | null
let grant = 0

beforeEach(() => {
  token = 'account-a'
  grant = 0
  Object.assign(auth, { token, user: { id: 'a' } })
  pets.activePetId = 'pet-a'
  lessons.error = null
  lessons.recordPlayback.mockClear()
  lessons.recordPlayback.mockResolvedValue()
  vi.stubGlobal('localStorage', {
    getItem: (key: string) => key === 'access_token' ? token : null,
    setItem: (key: string, value: string) => { if (key === 'access_token') token = value },
    removeItem: (key: string) => { if (key === 'access_token') token = null },
  })
  clearMediaAccess()
  vi.spyOn(client, 'post').mockImplementation(async (_url, data: any) => ({ items: data.paths.map((path: string) => ({
    path, url: `${path}?access=grant-${++grant}`, expires_at: new Date(Date.now() + 600_000).toISOString(),
  })) }))
  vi.spyOn(HTMLMediaElement.prototype, 'pause').mockImplementation(() => {})
  vi.spyOn(HTMLMediaElement.prototype, 'play').mockResolvedValue()
  wrapper = mount(OnlineLessonsView, { global: { stubs: { MediaUpload: true, TagSelector: true, TagChips: true, TagManager: true } } })
})

afterEach(() => {
  wrapper.unmount()
  clearMediaAccess()
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  vi.useRealTimers()
})

function start() {
  return wrapper.findAll('button').find(button => button.text().includes('开始播放'))!.trigger('click')
}

describe('private lesson player', () => {
  it('awaits the accessible source before playing and records only actual completion', async () => {
    let finish!: (value: unknown) => void
    vi.mocked(client.post).mockImplementationOnce(() => new Promise(resolve => { finish = resolve }))
    await wrapper.get('.audio-card').trigger('click')
    await start()
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled()
    expect(wrapper.get('audio').attributes('src')).toBeUndefined()
    finish({ items: [{ path: audio.url, url: `${audio.url}?access=play`, expires_at: new Date(Date.now() + 600_000).toISOString() }] })
    await flushPromises()
    expect(wrapper.get('audio').attributes('src')).toContain('?access=play')
    expect(wrapper.get('audio').attributes('crossorigin')).toBe('anonymous')
    expect(wrapper.get('audio').attributes('referrerpolicy')).toBe('no-referrer')
    expect(HTMLMediaElement.prototype.play).toHaveBeenCalledOnce()
    expect(lessons.recordPlayback).not.toHaveBeenCalled()
    Object.defineProperty(wrapper.get('audio').element, 'ended', { configurable: true, value: true })
    await wrapper.get('audio').trigger('ended')
    expect(lessons.recordPlayback).toHaveBeenCalledWith(audio, expect.objectContaining({ completed: true }))
    expect(audio.url).not.toContain('access=')
  })

  it('claims completion once even when ended fires again during or after persistence', async () => {
    let finish!: () => void
    lessons.recordPlayback.mockImplementationOnce(() => new Promise<void>(resolve => { finish = resolve }))
    await wrapper.get('.audio-card').trigger('click')
    await flushPromises()
    await start()
    await flushPromises()
    Object.defineProperty(wrapper.get('audio').element, 'ended', { configurable: true, value: true })
    await wrapper.get('audio').trigger('ended')
    await wrapper.get('audio').trigger('ended')
    expect(lessons.recordPlayback).toHaveBeenCalledOnce()
    finish()
    await flushPromises()
    await wrapper.get('audio').trigger('ended')
    expect(lessons.recordPlayback).toHaveBeenCalledOnce()
  })

  it('does not double-count an ended event while restarting a loop', async () => {
    await wrapper.get('.audio-card').trigger('click')
    await flushPromises()
    await wrapper.get('input[type="number"]').setValue(2)
    await start()
    await flushPromises()
    Object.defineProperty(wrapper.get('audio').element, 'ended', { configurable: true, value: true })
    let finish!: () => void
    vi.mocked(HTMLMediaElement.prototype.play).mockImplementationOnce(() => new Promise<void>(resolve => { finish = resolve }))
    await wrapper.get('audio').trigger('ended')
    await wrapper.get('audio').trigger('ended')
    expect(lessons.recordPlayback).not.toHaveBeenCalled()
    finish()
    await flushPromises()
    await wrapper.get('audio').trigger('ended')
    expect(lessons.recordPlayback).toHaveBeenCalledOnce()
  })

  it('claims timer completion before a duplicate ended event and does not retry a failed POST', async () => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'Date'] })
    lessons.recordPlayback.mockRejectedValueOnce(new Error('Response lost'))
    await wrapper.get('.audio-card').trigger('click')
    await flushPromises()
    await wrapper.findAll('input[type="number"]')[1]!.setValue(1)
    await start()
    await flushPromises()
    Object.defineProperty(wrapper.get('audio').element, 'paused', { configurable: true, value: false })
    await vi.advanceTimersByTimeAsync(60_000)
    Object.defineProperty(wrapper.get('audio').element, 'ended', { configurable: true, value: true })
    await wrapper.get('audio').trigger('ended')
    expect(lessons.recordPlayback).toHaveBeenCalledOnce()
    expect(lessons.recordPlayback).toHaveBeenCalledWith(audio, expect.objectContaining({ stopped_reason: 'timer' }))
    expect(lessons.error).toContain('保存失败')
  })

  it('records native-control playback, but ignores play events from URL restoration', async () => {
    await wrapper.get('.audio-card').trigger('click')
    await flushPromises()
    await wrapper.get('audio').trigger('play')
    Object.defineProperty(wrapper.get('audio').element, 'ended', { configurable: true, value: true })
    await wrapper.get('audio').trigger('ended')
    expect(lessons.recordPlayback).toHaveBeenCalledOnce()
    await wrapper.get('audio').trigger('error')
    await flushPromises()
    await wrapper.get('audio').trigger('loadedmetadata')
    await wrapper.get('audio').trigger('ended')
    expect(lessons.recordPlayback).toHaveBeenCalledOnce()
  })

  it('renews after an error without restarting the lesson or logging another record', async () => {
    await wrapper.get('.audio-card').trigger('click')
    await flushPromises()
    await start()
    await flushPromises()
    const player = wrapper.get('audio').element
    player.currentTime = 37
    player.volume = 0.25
    player.playbackRate = 1.25
    Object.defineProperty(player, 'paused', { configurable: true, value: false })
    await wrapper.get('audio').trigger('error')
    await flushPromises()
    expect(player.src).toContain('grant-2')
    player.currentTime = 0
    await wrapper.get('audio').trigger('loadedmetadata')
    expect(player.currentTime).toBe(37)
    expect(player.volume).toBe(0.25)
    expect(player.playbackRate).toBe(1.25)
    expect(lessons.recordPlayback).not.toHaveBeenCalled()
    expect(lessons.uploadAudio).not.toHaveBeenCalled()
    expect(client.post).toHaveBeenCalledTimes(2)
  })

  it('does not play or record on access failure', async () => {
    vi.mocked(client.post).mockRejectedValue(new Error('Forbidden'))
    await wrapper.get('.audio-card').trigger('click')
    await flushPromises()
    await start()
    await flushPromises()
    expect(HTMLMediaElement.prototype.play).not.toHaveBeenCalled()
    expect(lessons.recordPlayback).not.toHaveBeenCalled()
    expect(wrapper.get('audio').attributes('src')).toBeUndefined()
    expect(wrapper.findAll('.error-text').length).toBeGreaterThan(0)
  })

  it('clears active playback on account or pet switch without a completion event', async () => {
    await wrapper.get('.audio-card').trigger('click')
    await flushPromises()
    setSessionToken('account-b')
    auth.user = { id: 'b' }
    auth.token = 'account-b'
    await flushPromises()
    expect(wrapper.find('audio').exists()).toBe(false)
    expect(lessons.recordPlayback).not.toHaveBeenCalled()
  })
})
