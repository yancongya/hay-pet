import { nextTick } from 'vue'
import { mount } from '@vue/test-utils'
import { createI18n } from 'vue-i18n'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { message } from 'ant-design-vue'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import zh from '@/locales/zh-CN'
import AvatarUpload from './AvatarUpload.vue'
import { useSettingsStore } from '@/stores/settings'

const drawImage = vi.fn()
const clearRect = vi.fn()
const revokeObjectURL = vi.fn()
let objectUrlIndex = 0
let canvasSize: [number, number] | null = null
let pinia: ReturnType<typeof createPinia>

const global = () => ({
  plugins: [pinia, createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } })],
  stubs: {
    AModal: {
      props: ['open'],
      template: '<section v-if="open" class="modal-stub"><slot /></section>',
    },
    ASlider: {
      props: ['value'],
      emits: ['update:value'],
      template: '<input class="slider-stub" :value="value" @input="$emit(\'update:value\', Number($event.target.value))" />',
    },
    AButton: {
      emits: ['click'],
      template: '<button type="button" @click="$emit(\'click\')"><slot /></button>',
    },
  },
})

async function pick(wrapper: ReturnType<typeof mount>, file: File) {
  const input = wrapper.get('input[type="file"]')
  Object.defineProperty(input.element, 'files', { configurable: true, value: [file] })
  await input.trigger('change')
}

async function loadCropSource(
  wrapper: ReturnType<typeof mount>,
  naturalWidth: number,
  naturalHeight: number,
) {
  const image = wrapper.get('.crop-source')
  Object.defineProperty(image.element, 'naturalWidth', { configurable: true, value: naturalWidth })
  Object.defineProperty(image.element, 'naturalHeight', { configurable: true, value: naturalHeight })
  await image.trigger('load')
}

async function setCropControls(
  wrapper: ReturnType<typeof mount>,
  x: number,
  y: number,
  scale: number,
) {
  const sliders = wrapper.findAll('.slider-stub')
  await sliders[0]!.setValue(String(x))
  await sliders[1]!.setValue(String(y))
  await sliders[2]!.setValue(String(scale))
  await nextTick()
}

function confirmButton(wrapper: ReturnType<typeof mount>) {
  return wrapper.findAll('button').find(button => button.text().includes('确定'))!
}

beforeEach(() => {
  vi.clearAllMocks()
  vi.mocked(localStorage.getItem).mockReturnValue(null)
  pinia = createPinia()
  setActivePinia(pinia)
  objectUrlIndex = 0
  canvasSize = null
  Object.defineProperty(URL, 'createObjectURL', {
    configurable: true,
    value: vi.fn(() => `blob:preview-${++objectUrlIndex}`),
  })
  Object.defineProperty(URL, 'revokeObjectURL', {
    configurable: true,
    value: revokeObjectURL,
  })
  vi.spyOn(message, 'error').mockImplementation(vi.fn())
  vi.spyOn(message, 'warning').mockImplementation(vi.fn())
  vi.spyOn(HTMLCanvasElement.prototype, 'getContext').mockReturnValue({ clearRect, drawImage } as any)
  vi.spyOn(HTMLCanvasElement.prototype, 'toBlob').mockImplementation(function (this: HTMLCanvasElement, callback) {
    canvasSize = [this.width, this.height]
    callback(new Blob(['cropped-bytes'], { type: 'image/jpeg' }))
  })
})

afterEach(() => {
  disposePinia(pinia)
  vi.restoreAllMocks()
})

describe('AvatarUpload crop contract', () => {
  it.each(['avatar', 'cover'] as const)('uses the current shared %s limit, including the exact boundary', async mode => {
    const settings = useSettingsStore()
    const ownField = mode === 'avatar' ? 'maxAvatarSize' : 'maxCoverSize'
    const otherField = mode === 'avatar' ? 'maxCoverSize' : 'maxAvatarSize'
    await settings.setMediaSettings({ [ownField]: 2, [otherField]: 1 })
    const limit = vi.spyOn(settings, 'getMaxFileSize')
    const wrapper = mount(AvatarUpload, { props: { mode }, global: global() })
    await pick(wrapper, new File([new Uint8Array(2 * 1024 * 1024 + 1)], 'too-big.png', { type: 'image/png' }))
    expect(message.warning).toHaveBeenCalledWith('图片最大 2MB')
    expect(wrapper.find('.crop-source').exists()).toBe(false)
    expect(wrapper.emitted('change')).toBeUndefined()
    await pick(wrapper, new File([new Uint8Array(2 * 1024 * 1024)], 'boundary.png', { type: 'image/png' }))
    expect(wrapper.find('.crop-source').exists()).toBe(true)
    expect(limit).toHaveBeenLastCalledWith(mode)
    wrapper.unmount()
  })

  it.each(['avatar', 'cover'] as const)('updates the %s limit after mount instead of keeping the old 5MB gate', async mode => {
    const settings = useSettingsStore()
    const key = mode === 'avatar' ? 'maxAvatarSize' : 'maxCoverSize'
    await settings.setMediaSettings({ [key]: 1 })
    const wrapper = mount(AvatarUpload, { props: { mode }, global: global() })
    const file = new File([new Uint8Array(6 * 1024 * 1024)], 'large.png', { type: 'image/png' })
    await pick(wrapper, file)
    expect(wrapper.find('.crop-source').exists()).toBe(false)
    expect(message.warning).toHaveBeenCalledWith('图片最大 1MB')
    await settings.setMediaSettings({ [key]: 7 })
    await pick(wrapper, file)
    expect(wrapper.find('.crop-source').exists()).toBe(true)
    wrapper.unmount()
  })

  it.each(['avatar', 'cover'] as const)('rechecks cropped %s bytes after an in-flight limit change and keeps retry available', async mode => {
    const settings = useSettingsStore()
    const key = mode === 'avatar' ? 'maxAvatarSize' : 'maxCoverSize'
    await settings.setMediaSettings({ [key]: 3 })
    const wrapper = mount(AvatarUpload, { props: { mode }, global: global() })
    await pick(wrapper, new File(['source'], 'source.png', { type: 'image/png' }))
    await loadCropSource(wrapper, 1200, 800)
    let finish!: BlobCallback
    vi.mocked(HTMLCanvasElement.prototype.toBlob).mockImplementationOnce(callback => { finish = callback })
    await confirmButton(wrapper).trigger('click')
    await settings.setMediaSettings({ [key]: 1 })
    finish(new Blob([new Uint8Array(2 * 1024 * 1024)], { type: 'image/jpeg' }))
    await nextTick()
    expect(message.warning).toHaveBeenCalledWith('图片最大 1MB')
    expect(wrapper.emitted('change')).toBeUndefined()
    expect(wrapper.find('.crop-source').exists()).toBe(true)
    await settings.setMediaSettings({ [key]: 3 })
    await confirmButton(wrapper).trigger('click')
    expect(wrapper.emitted('change')).toHaveLength(1)
    wrapper.unmount()
  })

  it.each([
    {
      label: 'landscape avatar at the upper-left edge',
      mode: 'avatar' as const,
      natural: [1600, 900],
      controls: [0, 100, 100],
      expectedSource: [0, 0, 900, 900],
      expectedCanvas: [400, 400],
    },
    {
      label: 'portrait avatar at the lower-right edge',
      mode: 'avatar' as const,
      natural: [900, 1600],
      controls: [100, 100, 100],
      expectedSource: [0, 700, 900, 900],
      expectedCanvas: [400, 400],
    },
    {
      label: 'zoomed landscape cover at the right edge',
      mode: 'cover' as const,
      natural: [1600, 900],
      controls: [100, 0, 200],
      expectedSource: [800, 0, 800, 400],
      expectedCanvas: [800, 400],
    },
    {
      label: 'zoomed portrait cover at the bottom edge',
      mode: 'cover' as const,
      natural: [900, 1600],
      controls: [0, 100, 200],
      expectedSource: [0, 1375, 450, 225],
      expectedCanvas: [800, 400],
    },
  ])('uses identical source geometry for preview and output: $label', async ({
    mode,
    natural,
    controls,
    expectedSource,
    expectedCanvas,
  }) => {
    const wrapper = mount(AvatarUpload, { props: { mode }, global: global() })
    await pick(wrapper, new File(['source-bytes'], `${mode}.png`, { type: 'image/png' }))
    await loadCropSource(wrapper, natural[0]!, natural[1]!)
    await setCropControls(wrapper, controls[0]!, controls[1]!, controls[2]!)

    const previewDraw = drawImage.mock.calls.at(-1)!
    expect(previewDraw.slice(1, 5)).toEqual(expectedSource)
    await confirmButton(wrapper).trigger('click')
    const outputDraw = drawImage.mock.calls.at(-1)!

    expect(outputDraw.slice(1, 5)).toEqual(previewDraw.slice(1, 5))
    expect(canvasSize).toEqual(expectedCanvas)
    const change = wrapper.emitted('change')?.[0]
    expect(change?.[0]).toBeInstanceOf(File)
    expect((change?.[0] as File).name).toBe(`${mode}.jpg`)
    expect((change?.[0] as File).type).toBe('image/jpeg')
    expect(change?.[1]).toBe('blob:preview-2')
    wrapper.unmount()
  })

  it('loads an existing remote media source with CORS enabled for re-cropping', async () => {
    const wrapper = mount(AvatarUpload, {
      props: { modelValue: 'https://media.test/uploads/avatar.webp' },
      global: global(),
    })
    await wrapper.get('.avatar-display').trigger('click')
    const source = wrapper.get('.crop-source')
    expect(source.attributes('src')).toBe('https://media.test/uploads/avatar.webp')
    expect(source.attributes('crossorigin')).toBe('anonymous')
    wrapper.unmount()
  })

  it('moves the image with the pointer and keeps preview/output geometry aligned', async () => {
    const wrapper = mount(AvatarUpload, { global: global() })
    await pick(wrapper, new File(['source'], 'avatar.png', { type: 'image/png' }))
    await loadCropSource(wrapper, 1600, 800)
    await wrapper.get('.crop-canvas').trigger('mousedown', { clientX: 100, clientY: 100 })
    document.dispatchEvent(new MouseEvent('mousemove', { clientX: 125, clientY: 100 }))
    document.dispatchEvent(new MouseEvent('mouseup'))
    await nextTick()
    const preview = drawImage.mock.calls.at(-1)!
    expect(preview.slice(1, 5)).toEqual([300, 0, 800, 800])
    await confirmButton(wrapper).trigger('click')
    expect(drawImage.mock.calls.at(-1)!.slice(1, 5)).toEqual(preview.slice(1, 5))
    wrapper.unmount()
  })

  it.each([
    {
      label: 'toBlob throws SecurityError',
      fail: () => vi.mocked(HTMLCanvasElement.prototype.toBlob).mockImplementation(() => {
        throw new DOMException('Tainted canvas', 'SecurityError')
      }),
    },
    {
      label: 'toBlob returns null',
      fail: () => vi.mocked(HTMLCanvasElement.prototype.toBlob).mockImplementation(callback => callback(null)),
    },
  ])('keeps the crop recoverable when $label', async ({ fail }) => {
    const wrapper = mount(AvatarUpload, { global: global() })
    await pick(wrapper, new File(['source'], 'avatar.png', { type: 'image/png' }))
    await loadCropSource(wrapper, 1200, 800)
    fail()
    await confirmButton(wrapper).trigger('click')

    expect(message.error).toHaveBeenCalledWith(zh.common.error.operationFailed)
    expect(wrapper.emitted('change')).toBeUndefined()
    expect(wrapper.find('.modal-stub').exists()).toBe(true)
    expect(wrapper.find('.crop-source').exists()).toBe(true)

    vi.mocked(HTMLCanvasElement.prototype.toBlob).mockImplementation(callback => {
      callback(new Blob(['retry-bytes'], { type: 'image/jpeg' }))
    })
    await confirmButton(wrapper).trigger('click')
    expect(wrapper.emitted('change')).toHaveLength(1)
    wrapper.unmount()
  })

  it('emits a separate removal request and releases owned previews on unmount', async () => {
    const wrapper = mount(AvatarUpload, {
      props: { modelValue: '/uploads/avatar.webp' },
      global: global(),
    })
    await wrapper.get('.remove-btn').trigger('click')
    expect(wrapper.emitted('remove')).toEqual([[]])
    expect(wrapper.emitted('update:modelValue')).toEqual([['']])

    await pick(wrapper, new File(['source'], 'avatar.png', { type: 'image/png' }))
    expect(wrapper.get('.crop-source').attributes('src')).toBe('blob:preview-1')
    wrapper.unmount()
    expect(revokeObjectURL).toHaveBeenCalledWith('blob:preview-1')
  })
})
