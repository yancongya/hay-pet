import { defineComponent } from 'vue'
import { flushPromises, mount } from '@vue/test-utils'
import { createPinia } from 'pinia'
import { createI18n } from 'vue-i18n'
import Antd, { message } from 'ant-design-vue'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import zh from '@/locales/zh-CN'
import { usePetStore } from '@/stores/pet'
import PetProfileView from './PetProfileView.vue'

vi.mock('@/api/media', () => ({ mediaApi: { upload: vi.fn() } }))
vi.mock('@/stores/events', () => ({ useEventsStore: () => ({ addRecord: vi.fn() }) }))
vi.mock('@/composables/usePetConfig', () => ({
  usePetConfig: () => ({
    typeOptions: [{ value: 'dog', label: '狗' }, { value: 'cat', label: '猫' }],
    loadPetConfig: vi.fn(),
    breedOptionsForType: () => [{ value: 'breed-a', label: '品种 A' }],
    colorOptionsForBreed: () => [{ value: 'brown', label: '棕色' }],
    getTypeLabel: (value: string) => value,
    getBreedLabel: (_type: string, value: string) => value,
    getColorLabel: (_type: string, _species: string, value: string) => value,
  }),
}))

const pet = () => ({
  id: 'pet-a', name: 'Milo', type: 'cat', species: 'breed-a', color: 'brown', gender: 'unknown' as const,
  birth_date: '2022-01-02', contract_date: '2023-01-02', band_number: 'B1', birthplace: 'Here', breeder: 'A',
  notes: 'note', personality_tags: ['shared'], habit_tags: ['shared'], neutered: false,
  allergies: 'dust', medical_history: 'none', created_at: '2026-11-05T00:00:00', updated_at: '2026-11-05T00:00:00',
})

const AvatarStub = defineComponent({
  props: { modelValue: { type: String, default: '' }, mode: { type: String, default: 'avatar' } },
  template: '<div />',
})

function setup() {
  const pinia = createPinia()
  localStorage.setItem('access_token', 'token-a')
  const store = usePetStore(pinia)
  store.pets = [pet()]
  store.setActivePet('pet-a')
  const updatePet = vi.spyOn(store, 'updatePet').mockImplementation(async (id, data) => ({ ...pet(), ...data, id }))
  const wrapper = mount(PetProfileView, {
    global: {
      plugins: [pinia, Antd, createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } })],
      stubs: { AvatarUpload: AvatarStub },
    },
  })
  return { wrapper, store, updatePet }
}

function infoItem(wrapper: ReturnType<typeof mount>, label: string) {
  return wrapper.findAll('.info-item').find(item => item.text().includes(label))!
}

beforeEach(() => {
  localStorage.clear()
  vi.spyOn(message, 'error').mockImplementation(vi.fn())
})

describe('PetProfileView updates', () => {
  it('adds and removes same-name tags independently by group, including an empty group', async () => {
    const { wrapper, updatePet } = setup()
    const chips = wrapper.findAll('.tag-item').filter(item => item.text().includes('shared'))
    expect(chips).toHaveLength(2)
    await chips[0].trigger('click')
    expect(updatePet).toHaveBeenLastCalledWith('pet-a', { personality_tags: [] })
    expect(JSON.parse(JSON.stringify(updatePet.mock.calls.at(-1)?.[1]))).toEqual({ personality_tags: [] })
    await chips[1].trigger('click')
    expect(updatePet).toHaveBeenLastCalledWith('pet-a', { habit_tags: [] })

    await wrapper.findAll('.tag-add')[0].trigger('click')
    const input = wrapper.find('.tag-input-wrapper input')
    await input.setValue('shared')
    await input.trigger('keydown.enter')
    await flushPromises()
    expect(updatePet).toHaveBeenLastCalledWith('pet-a', { personality_tags: ['shared'] })
    await wrapper.findAll('.tag-add')[1].trigger('click')
    await wrapper.find('.tag-input-wrapper input').setValue('shared')
    await wrapper.find('.tag-input-wrapper input').trigger('keydown.enter')
    await flushPromises()
    expect(updatePet).toHaveBeenLastCalledWith('pet-a', { habit_tags: ['shared'] })
    wrapper.unmount()
  })

  it('serializes type and field clearing explicitly while preserving omitted fields and false', async () => {
    const { wrapper, updatePet } = setup()
    const type = infoItem(wrapper, '类型')
    await type.find('.info-value-row').trigger('click')
    const typeSelect = type.findComponent({ name: 'ASelect' })
    typeSelect.vm.$emit('update:value', 'dog')
    await type.find('.inline-btn.save').trigger('click')
    await flushPromises()
    expect(JSON.parse(JSON.stringify(updatePet.mock.calls.at(-1)?.[1]))).toEqual({ type: 'dog', species: '', color: null })

    await type.find('.info-value-row').trigger('click')
    type.findComponent({ name: 'ASelect' }).vm.$emit('update:value', 'cat')
    await type.find('.inline-btn.save').trigger('click')
    await flushPromises()
    expect(JSON.parse(JSON.stringify(updatePet.mock.calls.at(-1)?.[1]))).toEqual({ type: 'cat' })

    const species = infoItem(wrapper, '品种')
    await species.find('.info-value-row').trigger('click')
    species.findComponent({ name: 'ASelect' }).vm.$emit('update:value', undefined)
    await species.find('.inline-btn.save').trigger('click')
    await flushPromises()
    expect(JSON.parse(JSON.stringify(updatePet.mock.calls.at(-1)?.[1]))).toEqual({ species: '', color: null })

    const notes = infoItem(wrapper, '备注')
    await notes.find('.info-value-row').trigger('click')
    await notes.find('textarea').setValue('')
    await notes.find('.inline-btn.save').trigger('click')
    await flushPromises()
    expect(JSON.parse(JSON.stringify(updatePet.mock.calls.at(-1)?.[1]))).toEqual({ notes: null })

    const neutered = infoItem(wrapper, '绝育状态')
    await neutered.find('.info-value-row').trigger('click')
    const noButton = neutered.findAllComponents({ name: 'ARadioButton' }).find((button: any) => button.props('value') === false)!
    await noButton.trigger('click')
    await neutered.find('.inline-btn.save').trigger('click')
    await flushPromises()
    expect(JSON.parse(JSON.stringify(updatePet.mock.calls.at(-1)?.[1]))).toEqual({ neutered: false })

    const allergies = infoItem(wrapper, '过敏信息')
    await allergies.find('.info-value-row').trigger('click')
    await allergies.find('input').setValue('')
    await allergies.find('.inline-btn.save').trigger('click')
    await flushPromises()
    expect(JSON.parse(JSON.stringify(updatePet.mock.calls.at(-1)?.[1]))).toEqual({ allergies: null })
    wrapper.unmount()
  })

  it('keeps the new pet draft when an earlier save returns late', async () => {
    const { wrapper, store, updatePet } = setup()
    let finish!: () => void
    updatePet.mockImplementationOnce(() => new Promise(resolve => {
      finish = () => resolve(pet())
    }))
    await wrapper.findAll('.tag-add')[0]!.trigger('click')
    await wrapper.get('.tag-input-wrapper input').setValue('old')
    await wrapper.get('.tag-input-wrapper input').trigger('keydown.enter')
    store.pets = [{ ...pet(), id: 'pet-b' }]
    store.setActivePet('pet-b')
    await flushPromises()
    await wrapper.findAll('.tag-add')[1]!.trigger('click')
    await wrapper.get('.tag-input-wrapper input').setValue('new')
    finish()
    await flushPromises()
    expect(wrapper.get<HTMLInputElement>('.tag-input-wrapper input').element.value).toBe('new')
    wrapper.unmount()
  })

  it('rolls back optimistic tag edits on null or failed updates without touching another pet', async () => {
    const { wrapper, store, updatePet } = setup()
    updatePet.mockResolvedValueOnce(null as never)
    await wrapper.findAll('.tag-item').find(item => item.text().includes('shared'))!.trigger('click')
    await flushPromises()
    expect(wrapper.findAll('.tag-item').filter(item => item.text().includes('shared'))).toHaveLength(2)
    expect(message.error).toHaveBeenCalled()

    updatePet.mockRejectedValueOnce(new Error('failed'))
    const firstTag = wrapper.findAll('.tag-item').find(item => item.text().includes('shared'))!
    const pending = firstTag.trigger('click')
    store.pets = [{ ...pet(), id: 'pet-b', personality_tags: [], habit_tags: [] }]
    store.setActivePet('pet-b')
    await pending
    await flushPromises()
    expect(wrapper.findAll('.tag-item').filter(item => item.text().includes('shared'))).toHaveLength(0)
    expect(updatePet.mock.calls.at(-1)?.[0]).toBe('pet-a')
    wrapper.unmount()
  })
})
