import { flushPromises, mount } from '@vue/test-utils'
import { createI18n } from 'vue-i18n'
import { nextTick, reactive } from 'vue'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import zh from '@/locales/zh-CN'
import ImageUpload from './ImageUpload.vue'
import RecordRow from '@/components/common/RecordRow.vue'
import PetAvatar from '@/components/common/PetAvatar.vue'

const mocks = vi.hoisted(() => ({
  upload: vi.fn(), error: vi.fn(), warning: vi.fn(),
  pet: { activePetId: 'pet-a' },
}))
vi.mock('@/api/media', () => ({
  mediaApi: { upload: mocks.upload },
  resolveMediaUrl: (url: string) => url?.startsWith('/uploads/') ? `https://media.test${url}` : url || '',
}))
vi.mock('@/stores/pet', () => ({ usePetStore: () => mocks.pet }))
vi.mock('@/api/client', () => ({
  isDemoMode: () => false,
  onSessionTokenChange: () => () => {},
  default: { post: vi.fn(async (_url, data) => ({ items: data.paths.map((path: string) => ({
    path, url: `${path}?access=test-grant`, expires_at: new Date(Date.now() + 600_000).toISOString(),
  })) })) },
}))
vi.mock('@/stores/settings', () => ({ useSettingsStore: () => settings }))
vi.mock('ant-design-vue', () => ({ message: mocks, Modal: { confirm: vi.fn() } }))

const mediaSettings = reactive({ allowVideo: true, maxRecordPhotoSize: 10, maxAlbumSize: 10, maxVideoSize: 50 })
const settings = {
  mediaSettings,
  getMaxFileSize: (context: 'record' | 'album' | 'video') => ({
    record: mediaSettings.maxRecordPhotoSize, album: mediaSettings.maxAlbumSize, video: mediaSettings.maxVideoSize,
  })[context],
}

const global = () => ({
  plugins: [createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } })],
  stubs: { teleport: true },
})
const png = () => new File(['real-file-bytes'], 'image.png', { type: 'image/png' })
async function pick(wrapper: ReturnType<typeof mount>, files: File[]) {
  const input = wrapper.get('input[type="file"]')
  Object.defineProperty(input.element, 'files', { configurable: true, value: files })
  await input.trigger('change')
}

beforeEach(() => {
  vi.clearAllMocks()
  mocks.pet.activePetId = 'pet-a'
  Object.assign(mediaSettings, { allowVideo: true, maxRecordPhotoSize: 10, maxAlbumSize: 10, maxVideoSize: 50 })
  vi.mocked(localStorage.getItem).mockReturnValue('real-token')
})

describe('real record media', () => {
  it.each(['record', 'album'] as const)('enforces the live %s image limit and reports that context in the hint', async context => {
    mediaSettings.maxRecordPhotoSize = 1
    mediaSettings.maxAlbumSize = 3
    mocks.upload.mockResolvedValue({ url: '/uploads/image.png' })
    const wrapper = mount(ImageUpload, { props: { context }, global: global() })
    const max = context === 'record' ? 1 : 3
    expect(wrapper.get('.image-hint').text()).toContain(`图片 ${max} MB`)
    await pick(wrapper, [new File([new Uint8Array(max * 1024 * 1024 + 1)], 'over.png', { type: 'image/png' })])
    expect(mocks.warning).toHaveBeenCalledWith(`图片最大 ${max}MB`)
    expect(mocks.upload).not.toHaveBeenCalled()
    await pick(wrapper, [new File([new Uint8Array(max * 1024 * 1024)], 'exact.png', { type: 'image/png' })])
    await flushPromises()
    expect(mocks.upload).toHaveBeenCalledTimes(1)
    mediaSettings.maxRecordPhotoSize = 2
    mediaSettings.maxAlbumSize = 4
    await nextTick()
    expect(wrapper.get('.image-hint').text()).toContain(`图片 ${context === 'record' ? 2 : 4} MB`)
    wrapper.unmount()
  })

  it('enforces live video enablement and size even when a disallowed file bypasses the picker filter', async () => {
    const wrapper = mount(ImageUpload, { global: global() })
    mediaSettings.allowVideo = false
    await nextTick()
    expect(wrapper.get('input[type=file]').attributes('accept')).toBe('image/*')
    expect(wrapper.get('.image-hint').text()).not.toContain('视频')
    const file = new File([new Uint8Array(2 * 1024 * 1024)], 'clip.mp4', { type: 'video/mp4' })
    await pick(wrapper, [file])
    expect(mocks.warning).toHaveBeenCalledWith(zh.imageUpload.warning.videoNotAllowed)
    expect(mocks.upload).not.toHaveBeenCalled()
    mediaSettings.allowVideo = true
    mediaSettings.maxVideoSize = 1
    await pick(wrapper, [file])
    expect(mocks.warning).toHaveBeenCalledWith('视频最大 1MB')
    expect(mocks.upload).not.toHaveBeenCalled()
    mediaSettings.maxVideoSize = 2
    mocks.upload.mockResolvedValue({ url: '/uploads/clip.mp4' })
    await pick(wrapper, [file])
    await flushPromises()
    expect(mocks.upload).toHaveBeenCalledExactlyOnceWith('pet-a', file)
    expect(wrapper.emitted('update:modelValue')).toEqual([[['/uploads/clip.mp4']]])
    wrapper.unmount()
  })

  it.each(['video-disabled', 'video-limit', 'image-limit'] as const)('rechecks later files when %s changes during a batch', async scenario => {
    let finish!: (result: { url: string }) => void
    mocks.upload.mockReturnValueOnce(new Promise(resolve => { finish = resolve }))
    const wrapper = mount(ImageUpload, { global: global() })
    const later = new File([new Uint8Array(2 * 1024 * 1024)], 'later', {
      type: scenario === 'image-limit' ? 'image/png' : 'video/mp4',
    })
    await pick(wrapper, [png(), later])
    expect(mocks.upload).toHaveBeenCalledTimes(1)
    if (scenario === 'video-disabled') mediaSettings.allowVideo = false
    if (scenario === 'video-limit') mediaSettings.maxVideoSize = 1
    if (scenario === 'image-limit') mediaSettings.maxRecordPhotoSize = 1
    finish({ url: '/uploads/first.png' })
    await flushPromises()
    expect(mocks.upload).toHaveBeenCalledTimes(1)
    expect(mocks.warning).toHaveBeenCalledTimes(1)
    expect(wrapper.emitted('update:modelValue')).toEqual([[['/uploads/first.png']]])
    expect(wrapper.emitted('busy')).toEqual([[true], [false]])
    wrapper.unmount()
  })

  it('uploads before emitting, keeps durable paths, and resolves thumbnail origin', async () => {
    let finish!: (value: { url: string }) => void
    mocks.upload.mockReturnValue(new Promise(resolve => { finish = resolve }))
    const wrapper = mount(ImageUpload, { global: global() })
    const file = png()
    await pick(wrapper, [file])
    expect(mocks.upload).toHaveBeenCalledWith('pet-a', file)
    expect(wrapper.emitted('update:modelValue')).toBeUndefined()
    expect(wrapper.emitted('busy')).toEqual([[true]])
    expect(wrapper.find('.image-add').exists()).toBe(false)
    finish({ url: '/uploads/image.webp' })
    await flushPromises()
    expect(wrapper.emitted('update:modelValue')).toEqual([[['/uploads/image.webp']]])
    expect(wrapper.emitted('busy')).toEqual([[true], [false]])
    expect(wrapper.get('img').attributes('src')).toBe('https://media.test/uploads/image.webp?access=test-grant')
    wrapper.unmount()
  })

  it.each(['failed', 'invalid-url', 'account-change', 'pet-change', 'unmount'])(
    'preserves prior attachments on %s', async scenario => {
      let finish!: (value: { url: string }) => void
      let fail!: (reason: Error) => void
      mocks.upload.mockReturnValue(new Promise((resolve, reject) => { finish = resolve; fail = reject }))
      const onBusy = vi.fn()
      const wrapper = mount(ImageUpload, { props: { modelValue: ['/uploads/prior.webp'], onBusy }, global: global() })
      await pick(wrapper, [png()])
      if (scenario === 'account-change') vi.mocked(localStorage.getItem).mockReturnValue('another-token')
      if (scenario === 'pet-change') mocks.pet.activePetId = 'pet-b'
      if (scenario === 'unmount') wrapper.unmount()
      if (scenario === 'failed') fail(new Error('network'))
      else finish({ url: scenario === 'invalid-url' ? 'blob:temporary' : '/uploads/new.webp' })
      await flushPromises()
      expect(wrapper.emitted('update:modelValue')).toBeUndefined()
      expect(onBusy.mock.calls).toEqual(scenario === 'unmount' ? [[true]] : [[true], [false]])
      if (scenario !== 'unmount') {
        expect(wrapper.get('img').attributes('src')).toBe('https://media.test/uploads/prior.webp?access=test-grant')
        wrapper.unmount()
      }
    },
  )

  it('honors initial count and disabled state', async () => {
    const wrapper = mount(ImageUpload, {
      props: { modelValue: ['/uploads/prior.webp'], maxCount: 1, disabled: true }, global: global(),
    })
    expect(wrapper.find('.image-add').exists()).toBe(false)
    await pick(wrapper, [png()])
    expect(mocks.upload).not.toHaveBeenCalled()
    wrapper.unmount()
  })

  it('uses the shared resolver for row thumbnails, previews and avatars', async () => {
    const row = mount(RecordRow, { props: { title: 'Record', images: ['/uploads/image.webp'] }, global: global() })
    await flushPromises()
    expect(row.get('.image-thumb img').attributes('src')).toBe('https://media.test/uploads/image.webp?access=test-grant')
    await row.get('.image-thumb').trigger('click')
    await flushPromises()
    expect(row.get('.preview-media').attributes('src')).toBe('https://media.test/uploads/image.webp?access=test-grant')
    const avatar = mount(PetAvatar, { props: { pet: { avatar_url: '/uploads/avatar.webp' } } })
    await flushPromises()
    expect(avatar.get('img').attributes('src')).toBe('https://media.test/uploads/avatar.webp?access=test-grant')
    row.unmount()
    avatar.unmount()
  })
})
