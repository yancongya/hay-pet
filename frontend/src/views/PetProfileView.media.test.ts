import { defineComponent, nextTick } from 'vue'
import { flushPromises, shallowMount } from '@vue/test-utils'
import { createPinia } from 'pinia'
import { createI18n } from 'vue-i18n'
import Antd, { message } from 'ant-design-vue'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import zh from '@/locales/zh-CN'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import PetProfileView from './PetProfileView.vue'

const mocks = vi.hoisted(() => ({
  upload: vi.fn(),
  addEvent: vi.fn(),
}))

vi.mock('@/api/media', () => ({
  mediaApi: { upload: mocks.upload },
  resolveMediaUrl: (url?: string | null) => url?.startsWith('/uploads/') ? `https://media.test${url}` : url || '',
}))
vi.mock('@/stores/events', () => ({
  useEventsStore: () => ({ addRecord: mocks.addEvent }),
}))
vi.mock('@/composables/usePetConfig', () => ({
  usePetConfig: () => ({
    typeOptions: { value: [{ value: 'cat', label: '猫' }] },
    loadPetConfig: vi.fn().mockResolvedValue(undefined),
    breedOptionsForType: () => [],
    colorOptionsForBreed: () => [],
    getTypeLabel: (value: string) => value,
    getBreedLabel: (_type: string, value: string) => value,
    getColorLabel: (_type: string, _breed: string, value: string) => value,
  }),
}))

const AvatarUploadStub = defineComponent({
  name: 'AvatarUpload',
  props: {
    modelValue: { type: String, default: '' },
    mode: { type: String, default: 'avatar' },
  },
  emits: ['update:modelValue', 'change', 'remove'],
  template: '<div class="avatar-upload-stub" :data-mode="mode" />',
})

const petA = () => ({
  id: 'pet-a', name: 'Milo', type: 'cat', species: '', gender: 'unknown' as const,
  avatar_url: '/uploads/avatar-old.webp', cover_url: '/uploads/cover-old.webp',
  personality_tags: [], habit_tags: [], created_at: '2026-11-05T00:00:00', updated_at: '2026-11-05T00:00:00',
})
const petB = () => ({
  ...petA(), id: 'pet-b', name: 'Luna', avatar_url: '/uploads/avatar-b.webp', cover_url: '/uploads/cover-b.webp',
})

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (reason: Error) => void
  const promise = new Promise<T>((res, rej) => { resolve = res; reject = rej })
  return { promise, resolve, reject }
}

function findMedia(wrapper: ReturnType<typeof shallowMount>, mode: 'avatar' | 'cover') {
  return wrapper.findAllComponents(AvatarUploadStub).find(component => component.props('mode') === mode)!
}

function mountProfile() {
  const pinia = createPinia()
  const authStore = useAuthStore(pinia)
  authStore.user = {
    id: 'user-a', email: 'user-a@haypet.local', username: 'user-a',
    is_active: true, is_admin: false, is_enabled: true, created_at: '2026-11-05T00:00:00',
  }
  authStore.token = 'token-a'
  authStore.authMode = 'real'
  const petStore = usePetStore(pinia)
  petStore.pets = [petA(), petB()]
  petStore.setActivePet('pet-a')
  const updatePet = vi.spyOn(petStore, 'updatePet').mockImplementation(async (id, data) => ({
    ...(id === 'pet-a' ? petA() : petB()),
    ...data,
  }))
  const wrapper = shallowMount(PetProfileView, {
    global: {
      plugins: [
        pinia,
        Antd,
        createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } }),
      ],
      renderStubDefaultSlot: true,
      stubs: { AvatarUpload: AvatarUploadStub },
    },
  })
  return { wrapper, authStore, petStore, updatePet }
}

async function emitChange(
  component: ReturnType<typeof findMedia>,
  file: File,
  preview = 'blob:preview',
) {
  component.vm.$emit('update:modelValue', preview)
  component.vm.$emit('change', file, preview)
  await nextTick()
}

beforeEach(() => {
  vi.clearAllMocks()
  vi.mocked(localStorage.getItem).mockReturnValue(null)
  vi.spyOn(message, 'error').mockImplementation(vi.fn())
})

describe('PetProfileView durable media', () => {
  it('uploads cropped bytes before saving a stable avatar URL', async () => {
    mocks.upload.mockResolvedValue({ url: '/uploads/avatar-new.webp' })
    const { wrapper, updatePet } = mountProfile()
    const avatar = findMedia(wrapper, 'avatar')
    const file = new File(['cropped'], 'avatar.jpg', { type: 'image/jpeg' })
    await emitChange(avatar, file)
    await flushPromises()

    expect(mocks.upload).toHaveBeenCalledWith('pet-a', file)
    expect(updatePet).toHaveBeenCalledWith('pet-a', { avatar_url: '/uploads/avatar-new.webp' })
    expect(findMedia(wrapper, 'avatar').props('modelValue')).toBe('/uploads/avatar-new.webp')
    wrapper.unmount()
  })

  it('restores the prior value when upload or clearing fails', async () => {
    mocks.upload.mockRejectedValue(new Error('network'))
    const { wrapper, updatePet } = mountProfile()
    await emitChange(
      findMedia(wrapper, 'avatar'),
      new File(['cropped'], 'avatar.jpg', { type: 'image/jpeg' }),
    )
    await flushPromises()
    expect(findMedia(wrapper, 'avatar').props('modelValue')).toBe('/uploads/avatar-old.webp')
    expect(updatePet).not.toHaveBeenCalled()

    updatePet.mockRejectedValueOnce(new Error('save failed'))
    const cover = findMedia(wrapper, 'cover')
    cover.vm.$emit('update:modelValue', '')
    cover.vm.$emit('remove')
    await flushPromises()
    expect(findMedia(wrapper, 'cover').props('modelValue')).toBe('/uploads/cover-old.webp')
    expect(message.error).toHaveBeenCalledTimes(2)
    wrapper.unmount()
  })

  it('only applies the latest crop for the current pet and account', async () => {
    const first = deferred<{ url: string }>()
    const second = deferred<{ url: string }>()
    mocks.upload.mockReturnValueOnce(first.promise).mockReturnValueOnce(second.promise)
    const { wrapper, updatePet } = mountProfile()
    const avatar = findMedia(wrapper, 'avatar')
    await emitChange(avatar, new File(['first'], 'first.jpg', { type: 'image/jpeg' }), 'blob:first')
    await emitChange(avatar, new File(['second'], 'second.jpg', { type: 'image/jpeg' }), 'blob:second')
    first.resolve({ url: '/uploads/first.webp' })
    await flushPromises()
    expect(updatePet).not.toHaveBeenCalled()
    second.resolve({ url: '/uploads/second.webp' })
    await flushPromises()
    expect(updatePet).toHaveBeenCalledOnce()
    expect(updatePet).toHaveBeenCalledWith('pet-a', { avatar_url: '/uploads/second.webp' })
    wrapper.unmount()
  })

  it.each(['pet-change', 'account-change', 'unmount'])(
    'ignores an upload result after %s', async scenario => {
      const upload = deferred<{ url: string }>()
      mocks.upload.mockReturnValue(upload.promise)
      const { wrapper, authStore, petStore, updatePet } = mountProfile()
      await emitChange(
        findMedia(wrapper, 'avatar'),
        new File(['cropped'], 'avatar.jpg', { type: 'image/jpeg' }),
      )
      if (scenario === 'pet-change') petStore.setActivePet('pet-b')
      if (scenario === 'account-change') authStore.user = { ...authStore.user!, id: 'user-b' }
      if (scenario === 'unmount') wrapper.unmount()
      await nextTick()
      upload.resolve({ url: '/uploads/stale.webp' })
      await flushPromises()
      expect(updatePet).not.toHaveBeenCalled()
      if (scenario !== 'unmount') wrapper.unmount()
    },
  )

  it('ignores an upload from an earlier login when the same user ID gets a new token', async () => {
    const upload = deferred<{ url: string }>()
    mocks.upload.mockReturnValue(upload.promise)
    const { wrapper, authStore, updatePet } = mountProfile()
    await emitChange(
      findMedia(wrapper, 'avatar'),
      new File(['cropped'], 'avatar.jpg', { type: 'image/jpeg' }),
    )
    authStore.token = 'token-a-relogin'
    await nextTick()
    upload.resolve({ url: '/uploads/stale.webp' })
    await flushPromises()

    expect(updatePet).not.toHaveBeenCalled()
    wrapper.unmount()
  })

  it('ignores an A-to-B-to-A upload when the restored user ID belongs to another token', async () => {
    const upload = deferred<{ url: string }>()
    mocks.upload.mockReturnValue(upload.promise)
    const { wrapper, authStore, updatePet } = mountProfile()
    await emitChange(
      findMedia(wrapper, 'cover'),
      new File(['cropped'], 'cover.jpg', { type: 'image/jpeg' }),
    )

    authStore.user = { ...authStore.user!, id: 'user-b' }
    authStore.token = 'token-b'
    await nextTick()
    authStore.user = { ...authStore.user!, id: 'user-a' }
    authStore.token = 'token-a-second-session'
    await nextTick()
    upload.resolve({ url: '/uploads/stale-cover.webp' })
    await flushPromises()

    expect(updatePet).not.toHaveBeenCalled()
    wrapper.unmount()
  })
})
