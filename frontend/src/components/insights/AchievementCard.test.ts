import { describe, expect, it } from 'vitest'
import { mount } from '@vue/test-utils'
import { createI18n } from 'vue-i18n'
import AchievementCard from './AchievementCard.vue'
import { ACHIEVEMENTS } from '@/utils/achievements'

describe('achievement icon rendering', () => {
  for (const icon of [...new Set(ACHIEVEMENTS.map(item => item.icon)), 'UnknownIcon']) {
    it(`renders ${icon} as an SVG component with a safe fallback`, () => {
      const wrapper = mount(AchievementCard, {
        props: {
          achievement: { ...ACHIEVEMENTS[0], icon },
          unlocked: true,
          progress: 1,
        },
        global: { plugins: [createI18n({
          legacy: false, locale: 'zh-CN', missingWarn: false, fallbackWarn: false,
        })] },
      })
      expect(wrapper.find('.achievement-icon > svg').exists()).toBe(true)
      if (icon === 'UnknownIcon') {
        expect(wrapper.find('.achievement-icon > svg').classes()).toContain('lucide-award')
      }
      wrapper.unmount()
    })
  }
})
