import { afterEach, describe, expect, it, vi } from 'vitest'
import { mount } from '@vue/test-utils'
import { reactive } from 'vue'
import type { Photo, TagInfo } from '@/stores/photos'
import type { ResolvedTag } from '@/utils/userTagResolver'
import PhotoCard from './PhotoCard.vue'
import PhotoLightbox from './PhotoLightbox.vue'
import PhotoHero from './PhotoHero.vue'

vi.mock('vue-i18n', () => ({ useI18n: () => ({ t: (key: string) => key }) }))
vi.mock('@/stores/photos', () => ({ usePhotosStore: () => store }))

const definitions: ResolvedTag[] = [
  { id: 'weight', label: '\u4f53\u91cd\u8bb0\u5f55', color: '#21a67a', fixed: true, enabled: true, source: 'system' },
  { id: 'private-id', label: 'Outdoors', color: '#22c55e', fixed: false, enabled: true, source: 'user' },
  { id: 'disabled-id', label: 'Old tag', color: '#123456', fixed: false, enabled: false, source: 'user' },
  { id: 'new-id', label: 'New tag', color: '#654321', fixed: false, enabled: true, source: 'user' },
]
const store = reactive({
  pending: false,
  resolveTag: (value: string) => definitions.find(tag => tag.id === value || tag.label === value)!,
  getPhotoTags: (photo: Photo) => [...new Map(photo.tags.map(value => {
    const tag = store.resolveTag(value)
    return [tag.id, tag] as const
  })).values()],
  getPhotoDisplayName: () => 'Resolved name',
  isPhotoPending: () => store.pending,
})
const photo: Photo = {
  id: 'photo-1', pet_id: 'pet-a', name: 'Original', url: '/uploads/clip.mp4', type: 'video',
  source: 'manual', tags: ['weight', '\u4f53\u91cd\u8bb0\u5f55', 'private-id', 'Outdoors'],
  is_favorite: false, created_at: '2026-11-03T01:00:00',
}
const allTags: TagInfo[] = definitions.map(tag => ({
  id: tag.id, name: tag.label, color: tag.color, count: 1, fixed: tag.fixed, enabled: tag.enabled,
  sourceNames: [tag.id, tag.label],
}))
const wrappers: ReturnType<typeof mount>[] = []
afterEach(() => { wrappers.splice(0).forEach(wrapper => wrapper.unmount()); store.pending = false })

describe('album tag and action components', () => {
  it('shows each resolved tag once on a card and emits stable IDs', async () => {
    const wrapper = mount(PhotoCard, { props: { photo }, global: { stubs: { LazyImage: true } } })
    wrappers.push(wrapper)
    expect(wrapper.findAll('.tag-chip').map(tag => tag.text())).toEqual(['\u4f53\u91cd\u8bb0\u5f55', 'Outdoors'])
    expect(wrapper.get('.card-name').text()).toBe('Resolved name')
    await wrapper.findAll('.tag-chip')[1]!.trigger('click')
    expect(wrapper.emitted('tagClick')).toEqual([['private-id']])
    store.pending = true
    await wrapper.vm.$nextTick()
    expect(wrapper.get('.fav-btn').attributes('disabled')).toBeDefined()
  })

  it('uses IDs in filter chips even when labels change', async () => {
    const wrapper = mount(PhotoHero, { props: {
      total: 1, thisMonth: 1, videoCount: 1, favoriteCount: 0, tags: allTags,
      activeTags: ['private-id'], viewMode: 'grid',
    } })
    wrappers.push(wrapper)
    const selected = wrapper.findAll('.tag-chip').find(tag => tag.text().includes('Outdoors'))!
    expect(selected.classes()).toContain('active')
    await selected.trigger('click')
    expect(wrapper.emitted('tagToggle')).toEqual([['private-id']])
  })

  it('protects fixed tags, deduplicates labels and hides disabled/already-assigned suggestions', async () => {
    const wrapper = mount(PhotoLightbox, {
      props: { photos: [photo], currentIndex: 0, visible: true, allTags },
      global: { stubs: { teleport: true } },
    })
    wrappers.push(wrapper)
    expect(wrapper.findAll('.lb-tag')).toHaveLength(2)
    expect(wrapper.findAll('.lb-tag-remove')).toHaveLength(1)
    await wrapper.get('.lb-tag-remove').trigger('click')
    expect(wrapper.emitted('removeTag')).toEqual([['photo-1', 'private-id']])
    await wrapper.get('.lb-tag-add').trigger('click')
    await wrapper.get('.lb-tag-input').setValue('tag')
    expect(wrapper.findAll('.lb-suggestion').map(item => item.text())).toEqual(['New tag1'])
    await wrapper.get('.lb-suggestion').trigger('click')
    expect(wrapper.emitted('addTag')).toEqual([['photo-1', 'new-id']])
    expect(wrapper.get('video').attributes('autoplay')).toBeUndefined()
    expect(wrapper.get('video').attributes('playsinline')).toBeDefined()
    await wrapper.setProps({ photos: [{ ...photo, source: 'record' }] })
    expect(wrapper.find('.lb-action-btn.danger').exists()).toBe(false)
  })
})
