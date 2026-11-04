import { mount } from '@vue/test-utils'
import { createI18n } from 'vue-i18n'
import { createMemoryHistory, createRouter } from 'vue-router'
import { describe, expect, it } from 'vitest'
import zh from '@/locales/zh-CN'
import EmptyState from './EmptyState.vue'

describe('EmptyState', () => {
  it('renders its fallback icon when no icon prop is provided', async () => {
    const router = createRouter({
      history: createMemoryHistory(),
      routes: [{ path: '/', component: { template: '<div />' } }],
    })
    await router.push('/')
    const wrapper = mount(EmptyState, {
      global: {
        plugins: [
          createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } }),
          router,
        ],
      },
    })

    expect(wrapper.find('svg.empty-icon').exists()).toBe(true)
    expect(wrapper.find('.empty-text').text()).not.toBe('')
    wrapper.unmount()
  })
})
