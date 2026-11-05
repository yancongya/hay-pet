import { shallowMount } from '@vue/test-utils'
import { createI18n } from 'vue-i18n'
import { nextTick, reactive, type ComponentPublicInstance } from 'vue'
import { afterEach, describe, expect, it, vi } from 'vitest'
import Antd from 'ant-design-vue'
import zh from '@/locales/zh-CN'
import en from '@/locales/en'
import App from './App.vue'

const mocks = vi.hoisted(() => ({ settings: vi.fn() }))
vi.mock('@/stores/settings', () => ({ useSettingsStore: mocks.settings }))
vi.mock('@/composables/useAccountSync', () => ({ provideAccountSync: vi.fn() }))
vi.mock('vue-router', () => ({ useRoute: () => ({ meta: { titleKey: 'settings.title' } }) }))
afterEach(() => vi.restoreAllMocks())

describe('App settings consumers', () => {
  it('applies remote theme and locale, reacts to system changes and exposes a working error retry', async () => {
    const state = reactive({ theme: 'light', language: 'zh-CN', error: null as string | null,
      loading: false, saving: false, pendingCount: 0, retryPending: vi.fn().mockResolvedValue(true) })
    mocks.settings.mockReturnValue(state)
    let onChange!: (event: MediaQueryListEvent) => void
    const remove = vi.fn()
    vi.spyOn(window, 'matchMedia').mockReturnValue({ matches: false,
      addEventListener: (_type: string, callback: EventListener) => { onChange = callback as unknown as typeof onChange },
      removeEventListener: remove,
    } as unknown as MediaQueryList)
    const i18n = createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh, en } })
    const wrapper = shallowMount(App, { global: { plugins: [Antd, i18n], renderStubDefaultSlot: true,
      stubs: { RouterView: true, AAlert: { props: ['message'], template: '<div role="alert">{{ message }}<slot name="action" /></div>' } },
    } })
    expect(document.documentElement.classList.contains('light')).toBe(true)
    state.theme = 'dark'
    state.language = 'en'
    await nextTick()
    expect(document.documentElement.classList.contains('dark')).toBe(true)
    expect(document.documentElement.classList.contains('light')).toBe(false)
    expect(document.documentElement.lang).toBe('en')
    expect(i18n.global.locale.value).toBe('en')
    expect(document.title).toBe('Settings - Hay!Pet')
    state.theme = 'system'
    await nextTick()
    expect(document.documentElement.classList.contains('light')).toBe(true)
    onChange({ matches: true } as MediaQueryListEvent)
    await nextTick()
    expect(document.documentElement.classList.contains('dark')).toBe(true)
    state.error = 'Settings offline'
    await nextTick()
    expect(wrapper.get('[data-testid="settings-sync-error"]').text()).toContain('Settings offline')
    wrapper.getComponent<ComponentPublicInstance>('[data-testid="settings-sync-retry"]').vm.$emit('click')
    expect(state.retryPending).toHaveBeenCalledTimes(1)
    wrapper.unmount()
    expect(remove).toHaveBeenCalledWith('change', onChange)
  })
})
