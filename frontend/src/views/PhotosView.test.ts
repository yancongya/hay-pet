import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { reactive } from 'vue'
import type { UserTag } from '@/api/userTags'
import PhotosView from './PhotosView.vue'

const dialogs = vi.hoisted(() => ({ confirm: vi.fn(), error: vi.fn() }))
const tags = vi.hoisted(() => ({ create: vi.fn() }))
vi.mock('ant-design-vue', () => ({ Modal: { confirm: dialogs.confirm }, message: { error: dialogs.error } }))
vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: (key: string) => key }) }))
vi.mock('@/stores/photos', () => ({ usePhotosStore: () => photos }))
vi.mock('@/stores/pet', () => ({ usePetStore: () => pet }))
vi.mock('@/stores/auth', () => ({ useAuthStore: () => auth }))
vi.mock('@/composables/useUserTags', () => ({ useUserTags: () => ({
  load: async () => {}, allTags: { value: tagCatalog }, store: { reorder: vi.fn() },
  create: tags.create,
}) }))

const photos = reactive({
  currentPhotos: [{ id: 'p1', pet_id: 'pet-a', type: 'image', source: 'manual' }],
  favoritePhotos: [], displayedPhotos: [{ id: 'p1' }], filteredPhotos: [{ id: 'p1' }],
  tagsWithInfo: [], filterTags: [], loading: false, totalCount: 1, thisMonthCount: 1,
  timeScope: 'all', currentYear: 2026, currentMonth: 11, hasMore: false,
  fetchPhotos: vi.fn(), deletePhoto: vi.fn(), toggleFavorite: vi.fn(), uploadPhoto: vi.fn(),
  addTagToPhoto: vi.fn(), removeTagFromPhoto: vi.fn(),
  resolveTag: (value: string) => ({ id: value, source: 'legacy' }),
})
const pet = reactive({ activePetId: 'pet-a' })
const auth = reactive({ token: 'token-a', user: { id: 'user-a' } })
const tagCatalog = reactive<UserTag[]>([])
const wrappers: ReturnType<typeof mount>[] = []

function render() {
  const wrapper = mount(PhotosView, { global: { stubs: {
    PhotoHero: true, PhotoGrid: true, PhotoTimeline: true, PhotoWaterfall: true,
    PhotoLightbox: true, TagManager: true, TimeScopeSelector: true,
  } } })
  wrappers.push(wrapper)
  return wrapper
}

beforeEach(() => {
  vi.resetAllMocks()
  photos.fetchPhotos.mockResolvedValue(undefined)
  photos.deletePhoto.mockResolvedValue(true)
  photos.loading = false
  photos.filteredPhotos = [{ id: 'p1' }]
  photos.displayedPhotos = [{ id: 'p1' }]
  tagCatalog.splice(0)
  auth.token = 'token-a'
  auth.user = { id: 'user-a' }
})
afterEach(() => wrappers.splice(0).forEach(wrapper => wrapper.unmount()))

describe('album view persistence actions', () => {
  it('keeps the selected identity through remote insertions and closes on remote deletion', async () => {
    photos.filteredPhotos = [{ id: 'p1' }, { id: 'p2' }]
    const wrapper = render()
    await flushPromises()
    wrapper.findComponent({ name: 'PhotoGrid' }).vm.$emit('photoClick', 0)
    await wrapper.vm.$nextTick()
    const lightbox = wrapper.findComponent({ name: 'PhotoLightbox' })
    expect(lightbox.props('visible')).toBe(true)
    photos.filteredPhotos = [{ id: 'new' }, { id: 'p1' }, { id: 'p2' }]
    await wrapper.vm.$nextTick()
    expect(lightbox.props('currentIndex')).toBe(1)
    expect(lightbox.props('visible')).toBe(true)
    lightbox.vm.$emit('update:currentIndex', 2)
    await wrapper.vm.$nextTick()
    photos.filteredPhotos = [{ id: 'p2' }, { id: 'p1' }]
    await wrapper.vm.$nextTick()
    expect(lightbox.props('currentIndex')).toBe(0)
    photos.filteredPhotos = [{ id: 'p1' }]
    await wrapper.vm.$nextTick()
    expect(lightbox.props('visible')).toBe(false)
  })

  it('accepts video files and connects confirmed deletion to the store', async () => {
    const wrapper = render()
    await flushPromises()
    expect(wrapper.get('input[type=file]').attributes('accept')).toBe('image/*,video/*')
    wrapper.findComponent({ name: 'PhotoGrid' }).vm.$emit('photoClick', 0)
    await wrapper.vm.$nextTick()
    wrapper.findComponent({ name: 'PhotoLightbox' }).vm.$emit('delete', photos.currentPhotos[0])
    expect(photos.deletePhoto).not.toHaveBeenCalled()
    expect(dialogs.confirm).toHaveBeenCalledTimes(1)
    await dialogs.confirm.mock.calls[0]![0].onOk()
    expect(photos.deletePhoto).toHaveBeenCalledWith('p1')
  })

  it('shows request failures without unhandled event promises or closing the lightbox', async () => {
    const wrapper = render()
    await flushPromises()
    photos.toggleFavorite.mockRejectedValueOnce(new Error('Offline'))
    wrapper.findComponent({ name: 'PhotoGrid' }).vm.$emit('photoClick', 0)
    await wrapper.vm.$nextTick()
    wrapper.findComponent({ name: 'PhotoLightbox' }).vm.$emit('toggleFavorite', photos.currentPhotos[0])
    await flushPromises()
    expect(dialogs.error).toHaveBeenCalled()
    expect(wrapper.findComponent({ name: 'PhotoLightbox' }).props('visible')).toBe(true)
  })

  it('does not execute a deletion confirmation after switching accounts', async () => {
    const wrapper = render()
    await flushPromises()
    wrapper.findComponent({ name: 'PhotoLightbox' }).vm.$emit('delete', photos.currentPhotos[0])
    auth.token = 'token-b'
    auth.user = { id: 'user-b' }
    await flushPromises()
    await dialogs.confirm.mock.calls[0]![0].onOk()
    expect(photos.deletePhoto).not.toHaveBeenCalled()
    expect(photos.fetchPhotos).toHaveBeenCalledTimes(2)
  })

  it('creates a private tag through the existing catalog and saves its ID', async () => {
    const wrapper = render()
    await flushPromises()
    tags.create.mockResolvedValueOnce({ id: 'private-stable-id' })
    wrapper.findComponent({ name: 'PhotoLightbox' }).vm.$emit('addTag', 'p1', 'New tag')
    await flushPromises()
    expect(tags.create).toHaveBeenCalledWith({ scope: 'photo', name: 'New tag' })
    expect(photos.addTagToPhoto).toHaveBeenCalledWith('p1', 'private-stable-id')
  })

  it('keeps the lightbox open when confirmed deletion fails', async () => {
    const wrapper = render()
    await flushPromises()
    wrapper.findComponent({ name: 'PhotoGrid' }).vm.$emit('photoClick', 0)
    await wrapper.vm.$nextTick()
    photos.deletePhoto.mockRejectedValueOnce(new Error('Delete failed'))
    wrapper.findComponent({ name: 'PhotoLightbox' }).vm.$emit('delete', photos.currentPhotos[0])
    await expect(dialogs.confirm.mock.calls[0]![0].onOk()).rejects.toThrow('Delete failed')
    expect(dialogs.error).toHaveBeenCalled()
    expect(wrapper.findComponent({ name: 'PhotoLightbox' }).props('visible')).toBe(true)
  })

  it('presents a retryable load failure instead of an empty success state', async () => {
    photos.fetchPhotos.mockRejectedValueOnce(new Error('Offline'))
    const wrapper = render()
    await flushPromises()
    expect(wrapper.find('[role=alert]').exists()).toBe(true)
    expect(wrapper.find('.empty-state').exists()).toBe(false)
    await wrapper.get('[role=alert] button').trigger('click')
    await flushPromises()
    expect(wrapper.find('[role=alert]').exists()).toBe(false)
  })

  it('does not expose stale account definitions through the tag manager', async () => {
    const wrapper = render()
    const definition: UserTag = {
      id: 'private-a', user_id: 'user-a', scope: 'photo', name: 'Disabled but retained',
      normalized_name: 'disabled but retained', enabled: false, sort: 1, version: 1,
      created_at: '2026-11-03T00:00:00', updated_at: '2026-11-03T00:00:00',
    }
    tagCatalog.push(definition, { ...definition, id: 'private-b', user_id: 'user-b' })
    await flushPromises()
    expect(wrapper.findComponent({ name: 'TagManager' }).props('tags')).toEqual([definition])
  })
})
