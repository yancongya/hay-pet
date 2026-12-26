import { shallowMount } from '@vue/test-utils'
import { createPinia } from 'pinia'
import { nextTick } from 'vue'
import { createI18n } from 'vue-i18n'
import Antd from 'ant-design-vue'
import { describe, expect, it, vi } from 'vitest'
import zh from '@/locales/zh-CN'
import en from '@/locales/en'
import SettingsView from './SettingsView.vue'

const push = vi.hoisted(() => vi.fn())
vi.mock('vue-router', () => ({ useRouter: () => ({ push }) }))
vi.mock('@/stores/events', () => ({ useEventsStore: () => ({ addRecord: vi.fn() }) }))

const entryCopy = {
  'zh-CN': [
    ['宠物配置中心', '管理类型、品种、体重范围和头像预设'],
    ['日志中心', '系统审计、同步和 AI/MCP 调用日志'],
  ],
  en: [
    ['Pet Configuration Center', 'Manage pet types, breeds, weight ranges, and avatar presets'],
    ['Log Center', 'System audit, sync, and AI/MCP call logs'],
  ],
}

describe('Settings center entries (component evidence only)', () => {
  it.each(['zh-CN', 'en'] as const)('localizes titles and descriptions in %s without changing routes', async locale => {
    push.mockClear()
    const i18n = createI18n({ legacy: false, locale, messages: { 'zh-CN': zh, en } })
    const wrapper = shallowMount(SettingsView, {
      global: {
        plugins: [createPinia(), Antd, i18n], renderStubDefaultSlot: true,
        stubs: {
          ASelect: { template: '<div><slot /></div>' },
          AInputNumber: { props: ['prefix'], template: '<div />' },
          AModal: { template: '<div />' },
        },
      },
    })
    try {
      const entries = entryCopy[locale].map(([title, description]) => {
        const entry = wrapper.findAll('.developer-link').find(node => node.find('.developer-title').text() === title)
        expect(entry, title).toBeDefined()
        expect(entry!.get('.developer-desc').text()).toBe(description)
        return entry!
      })
      for (const [index, path] of ['/settings/pet-config', '/settings/logs'].entries()) {
        await entries[index]!.trigger('click')
        expect(push).toHaveBeenLastCalledWith(path)
      }
      i18n.global.locale.value = locale === 'en' ? 'zh-CN' : 'en'
      await nextTick()
      for (const [index, [title, description]] of entryCopy[i18n.global.locale.value].entries()) {
        expect(entries[index]!.get('.developer-title').text()).toBe(title)
        expect(entries[index]!.get('.developer-desc').text()).toBe(description)
      }
    } finally {
      wrapper.unmount()
    }
  })
})
