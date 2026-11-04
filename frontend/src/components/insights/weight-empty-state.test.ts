import { mount } from '@vue/test-utils'
import { createPinia } from 'pinia'
import { createI18n } from 'vue-i18n'
import { describe, expect, it } from 'vitest'
import zh from '@/locales/zh-CN'
import WeightSafetyRange from './WeightSafetyRange.vue'
import WeightTrendCard from './WeightTrendCard.vue'

describe('insufficient weight measurements', () => {
  for (const component of [WeightSafetyRange, WeightTrendCard]) {
    for (const records of [[], [{ date: '2026-11-01', weight: 43.2 }]]) {
      it(`${component.__name} does not infer normal or stable from ${records.length} samples`, () => {
        const wrapper = mount(component, {
          props: { records },
          global: { plugins: [createPinia(), createI18n({
            legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh },
          })] },
        })
        expect(wrapper.text()).toContain('数据不足')
        expect(wrapper.text()).not.toContain('正常')
        expect(wrapper.text()).not.toContain('稳定')
        wrapper.unmount()
      })
    }
  }
})
