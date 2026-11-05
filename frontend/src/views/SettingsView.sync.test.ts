import { flushPromises, shallowMount, type VueWrapper } from '@vue/test-utils'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { createI18n } from 'vue-i18n'
import { reactive, ref, type ComponentPublicInstance } from 'vue'
import Antd from 'ant-design-vue'
import { afterEach, beforeEach, describe, expect, it, vi, type MockInstance } from 'vitest'
import { SETTINGS_DEFAULTS, changeValue, settingsApi, type SettingsLeaf, type SettingsSnapshot } from '@/api/settings'
import { useSettingsStore } from '@/stores/settings'
import zh from '@/locales/zh-CN'
import SettingsView from './SettingsView.vue'

const mocks = vi.hoisted(() => ({ auth: vi.fn(), audit: vi.fn() }))
vi.mock('@/stores/auth', () => ({ useAuthStore: mocks.auth }))
vi.mock('@/stores/pet', () => ({ usePetStore: () => ({ pets: [], activePetId: null, hasPets: false }) }))
vi.mock('@/stores/events', () => ({ useEventsStore: () => ({ addRecord: mocks.audit }) }))
vi.mock('vue-router', () => ({ useRouter: () => ({ push: vi.fn() }) }))
vi.mock('@/composables/usePetConfig', () => ({ usePetConfig: () => ({
  config: ref({ avatar_presets: [] }), typeOptions: ref([]), loadPetConfig: vi.fn(),
}) }))

const fields = [
  { testid: 'weight-unit', field: 'weight_unit', value: 'kg', event: 'update:value', prop: 'value' },
  { testid: 'date-format', field: 'date_format', value: 'DD/MM/YYYY', event: 'update:value', prop: 'value' },
  { testid: 'theme', field: 'theme', value: 'dark', event: 'update:value', prop: 'value' },
  { testid: 'language', field: 'language', value: 'en', event: 'update:value', prop: 'value' },
  { testid: 'show-system-logs', field: 'show_system_logs', value: false, event: 'update:checked', prop: 'checked' },
  { testid: 'media-max_avatar_size', field: 'media.max_avatar_size', value: 7, event: 'update:value', prop: 'value' },
  { testid: 'media-max_cover_size', field: 'media.max_cover_size', value: 7, event: 'update:value', prop: 'value' },
  { testid: 'media-max_record_photo_size', field: 'media.max_record_photo_size', value: 7, event: 'update:value', prop: 'value' },
  { testid: 'media-max_album_size', field: 'media.max_album_size', value: 7, event: 'update:value', prop: 'value' },
  { testid: 'media-max_video_size', field: 'media.max_video_size', value: 60, event: 'update:value', prop: 'value' },
  { testid: 'media-allow_video', field: 'media.allow_video', value: false, event: 'update:checked', prop: 'checked' },
] as const

type SettingsControl = ComponentPublicInstance<{ value?: unknown; checked?: boolean }>

let pinia: ReturnType<typeof createPinia>
let wrapper: VueWrapper
let store: ReturnType<typeof useSettingsStore>
let backend: SettingsSnapshot
let revision: number
let push: MockInstance<typeof settingsApi.push>

beforeEach(async () => {
  const storage = new Map([['access_token', 'token-A']])
  vi.stubGlobal('localStorage', {
    getItem: (key: string) => storage.get(key) ?? null,
    setItem: (key: string, value: string) => storage.set(key, value),
    removeItem: (key: string) => storage.delete(key),
  })
  mocks.auth.mockReturnValue(reactive({ token: 'token-A', user: { id: 'A' }, authMode: 'real', isReal: true, isAdmin: false }))
  backend = { values: { ...SETTINGS_DEFAULTS }, field_versions: {} }
  revision = 0
  vi.spyOn(settingsApi, 'get').mockImplementation(async () => structuredClone(backend))
  push = vi.spyOn(settingsApi, 'push').mockImplementation(async (_session, change) => {
    const version = { revision: ++revision, updated_at: change.updated_at }
    backend.values[change.entity_id] = changeValue(change)
    backend.field_versions[change.entity_id] = version
    return version
  })
  pinia = createPinia()
  setActivePinia(pinia)
  store = useSettingsStore()
  wrapper = shallowMount(SettingsView, {
    global: {
      plugins: [pinia, Antd, createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } })],
      renderStubDefaultSlot: true,
      stubs: { AModal: { template: '<div />' } },
    },
  })
  await flushPromises()
})
afterEach(() => {
  wrapper.unmount()
  disposePinia(pinia)
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  mocks.audit.mockClear()
})

describe('actual SettingsView control bindings (component evidence, not browser acceptance)', () => {
  it.each(fields)('$field saves only its canonical leaf without a pet', async control => {
    const input = wrapper.getComponent<SettingsControl>(`[data-testid="settings-${control.testid}"]`)
    expect(input.attributes('aria-label')).toBeTruthy()
    expect(input.props(control.prop)).toBe(SETTINGS_DEFAULTS[control.field])
    input.vm.$emit(control.event, control.value)
    await flushPromises()
    expect(push).toHaveBeenCalledTimes(1)
    expect(push.mock.calls[0]![1]).toMatchObject({ entity_id: control.field, data: {
      protocol_version: 2, settings: control.field.startsWith('media.')
        ? { media: { [control.field.slice(6)]: control.value } } : { [control.field]: control.value },
    } })
    expect(input.props(control.prop)).toBe(control.value)
    expect(store.pendingCount).toBe(0)
    expect(mocks.audit).not.toHaveBeenCalled()
  })

  it('all eleven rendered controls consume effective GET updates without invoking setters or audit', async () => {
    for (const control of fields) {
      backend.values[control.field] = control.value
      backend.field_versions[control.field] = { revision: ++revision, updated_at: '2026-11-05T00:00:00.123456Z' }
    }
    expect(await store.fetchEffective()).toBe(true)
    await flushPromises()
    for (const control of fields) {
      expect(wrapper.getComponent<SettingsControl>(`[data-testid="settings-${control.testid}"]`).props(control.prop)).toBe(control.value)
    }
    expect(push).not.toHaveBeenCalled()
    expect(mocks.audit).not.toHaveBeenCalled()
    expect(store.getMaxFileSize('avatar')).toBe(7)
    expect(store.getMaxFileSize('cover')).toBe(7)
    expect(store.getMaxFileSize('record')).toBe(7)
    expect(store.getMaxFileSize('album')).toBe(7)
    expect(store.getMaxFileSize('video')).toBe(60)
  })

  it.each(fields)('$field rolls back the rendered value on failure and retries the original request', async control => {
    const input = wrapper.getComponent<SettingsControl>(`[data-testid="settings-${control.testid}"]`)
    push.mockRejectedValueOnce(new Error('offline'))
    input.vm.$emit(control.event, control.value)
    await flushPromises()
    expect(input.props(control.prop)).toBe(SETTINGS_DEFAULTS[control.field as SettingsLeaf])
    expect(store.error).toBe(zh.settings.sync.failed)
    expect(store.pendingCount).toBe(1)
    const request = structuredClone(push.mock.lastCall![1])
    expect(await store.retryPending()).toBe(true)
    await flushPromises()
    expect(push.mock.lastCall![1]).toEqual(request)
    expect(input.props(control.prop)).toBe(control.value)
    expect(store.error).toBeNull()
  })
})
