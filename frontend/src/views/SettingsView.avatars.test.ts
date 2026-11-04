import { flushPromises, shallowMount } from '@vue/test-utils'
import { createPinia } from 'pinia'
import { createI18n } from 'vue-i18n'
import { ref } from 'vue'
import Antd from 'ant-design-vue'
import { describe, expect, it, vi } from 'vitest'
import { resolveMediaUrl } from '@/api/media'
import { usePetStore } from '@/stores/pet'
import zh from '@/locales/zh-CN'
import SettingsView from './SettingsView.vue'

const presets = [
  { id: 'bundled', name: 'Bundled avatar', asset: '/defaults/cat-avatar.jpg' },
  { id: 'uploaded', name: 'Account avatar', asset: '/uploads/defaults/accounts/a/preset.png' },
]

vi.mock('@/stores/events', () => ({ useEventsStore: () => ({ addRecord: vi.fn() }) }))
vi.mock('vue-router', () => ({ useRouter: () => ({ push: vi.fn() }) }))
vi.mock('@/composables/usePetConfig', () => ({
  usePetConfig: () => ({
    config: ref({ avatar_presets: presets }),
    typeOptions: ref([{ value: 'cat', label: 'Cat' }]),
    loadPetConfig: vi.fn().mockResolvedValue(undefined),
  }),
}))

describe('Settings create-pet avatar presets', () => {
  it('resolves uploaded images while saving the canonical preset path', async () => {
    const pinia = createPinia()
    const pets = usePetStore(pinia)
    const create = vi.spyOn(pets, 'addPet').mockResolvedValue(null)
    const wrapper = shallowMount(SettingsView, {
      global: {
        plugins: [pinia, Antd, createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } })],
        renderStubDefaultSlot: true,
        stubs: {
          ACard: { template: '<section><slot name="extra" /><slot /></section>' },
          ASelect: { template: '<div><slot /></div>' },
          AModal: { name: 'AModal', props: ['open'], template: '<section v-if="open"><slot /></section>' },
        },
      },
    })
    try {
      const add = wrapper.findAllComponents({ name: 'AButton' }).find(button => button.text().includes('添加宠物'))!
      expect(add).toBeDefined()
      add.vm.$emit('click')
      await flushPromises()
      const avatars = wrapper.findAll('.avatar-preset')
      expect(avatars).toHaveLength(2)
      expect(avatars.map(avatar => avatar.get('img').attributes('src')))
        .toEqual(presets.map(preset => resolveMediaUrl(preset.asset)))
      await avatars[1]!.trigger('click')
      expect(avatars[1]!.classes()).toContain('selected')
      wrapper.findComponent({ name: 'AInput' }).vm.$emit('update:value', 'Milo')
      wrapper.findComponent({ name: 'AModal' }).vm.$emit('ok')
      await flushPromises()
      expect(create).toHaveBeenCalledWith(expect.objectContaining({
        name: 'Milo', avatar_url: presets[1]!.asset,
      }))
    } finally {
      wrapper.unmount()
    }
  })
})
