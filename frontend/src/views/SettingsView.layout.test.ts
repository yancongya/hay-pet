import { shallowMount } from '@vue/test-utils'
import { createPinia } from 'pinia'
import { createI18n } from 'vue-i18n'
import { parse } from 'vue/compiler-sfc'
import Antd from 'ant-design-vue'
import { afterAll, describe, expect, it, vi } from 'vitest'
import zh from '@/locales/zh-CN'
import en from '@/locales/en'
import { usePetStore } from '@/stores/pet'
import SettingsView from './SettingsView.vue'
import source from './SettingsView.vue?raw'

vi.mock('@/stores/events', () => ({ useEventsStore: () => ({ addRecord: vi.fn() }) }))
vi.mock('vue-router', () => ({ useRouter: () => ({ push: vi.fn() }) }))

const styleElement = document.createElement('style')
styleElement.textContent = parse(source).descriptor.styles.map(style => style.content).join('\n')
document.head.append(styleElement)
const rules = Array.from(styleElement.sheet!.cssRules)
afterAll(() => styleElement.remove())

// jsdom cannot measure layout; these guard the CSS contract, not browser acceptance.
function rule(selector: string, media?: string): CSSStyleDeclaration {
  const scope = media
    ? Array.from((rules.find(item => item instanceof CSSMediaRule && item.conditionText === media) as CSSMediaRule | undefined)?.cssRules ?? [])
    : rules
  const found = scope.find(item => item instanceof CSSStyleRule && item.selectorText === selector) as CSSStyleRule | undefined
  expect(found, `${media ?? 'base'} ${selector}`).toBeDefined()
  return found!.style
}

describe('Settings pet list layout contract', () => {
  it('wraps the gender badge instead of shrinking a short name', () => {
    expect(rule('.pet-header').getPropertyValue('flex-wrap')).toBe('wrap')
    expect(rule('.pet-name').getPropertyValue('flex-shrink')).toBe('0')
    expect(rule('.pet-gender').getPropertyValue('flex-shrink')).toBe('0')
    expect(rule('.pet-gender').getPropertyValue('white-space')).toBe('nowrap')
  })

  it('keeps long names and metadata within the available information column', () => {
    expect(rule('.pet-info').getPropertyValue('min-width')).toBe('0px')
    expect(rule('.pet-name').getPropertyValue('max-width')).toBe('100%')
    expect(rule('.pet-name').getPropertyValue('overflow-wrap')).toBe('anywhere')
    expect(rule('.pet-meta').getPropertyValue('overflow-wrap')).toBe('anywhere')
    expect(rule('.pet-name').getPropertyValue('text-overflow')).not.toBe('ellipsis')
    expect(rule('.pet-name').getPropertyValue('overflow')).not.toBe('hidden')
    expect(rule('.pet-name').getPropertyValue('font-size')).toBe('var(--font-size-md)')
  })

  it('uses compact spacing at the existing xs breakpoint, including 375px', () => {
    const mobileItem = rule('.pet-item', '(max-width: 576px)')
    expect(mobileItem.getPropertyValue('gap')).toBe('var(--space-sm)')
    expect(mobileItem.getPropertyValue('padding')).toBe('var(--space-sm)')
    expect(rule('.pet-actions', '(max-width: 576px)').getPropertyValue('gap')).toBe('var(--space-xs)')
    expect(rule('.pet-item').getPropertyValue('gap')).toBe('var(--space-md)')
    expect(rule('.pet-item').getPropertyValue('padding')).toBe('var(--space-md)')
  })

  it('preserves the avatar and reserves non-shrinking touch actions', () => {
    expect(rule('.pet-avatar').getPropertyValue('width')).toBe('48px')
    expect(rule('.pet-avatar').getPropertyValue('flex-shrink')).toBe('0')
    expect(rule('.pet-actions').getPropertyValue('flex-shrink')).toBe('0')
    const button = rule('.pet-actions :deep(.ant-btn)', '(pointer: coarse)')
    expect(button.getPropertyValue('min-width')).toBe('var(--touch-target-min)')
    expect(button.getPropertyValue('min-height')).toBe('var(--touch-target-min)')
  })

  it.each(['zh-CN', 'en'])('preserves full names and separate badges in %s', locale => {
    const pinia = createPinia()
    const pets = usePetStore(pinia)
    const names = [
      '\u5c0f\u5976\u7cd6',
      '\u8fd9\u662f\u4e00\u4e2a\u5f88\u957f\u7684\u5ba0\u7269\u540d\u5b57',
      'VeryLongUnbrokenPetNameWithoutSpaces',
    ]
    pets.pets = names.map((name, index) => ({
      id: `layout-${index}`, name, type: 'cat',
      gender: (['male', 'female', 'unknown'] as const)[index]!,
      created_at: '2026-01-01', updated_at: '2026-01-01',
    }))
    const wrapper = shallowMount(SettingsView, {
      global: {
        plugins: [pinia, Antd, createI18n({ legacy: false, locale, messages: { 'zh-CN': zh, en } })],
        renderStubDefaultSlot: true,
        stubs: {
          ASelect: { template: '<div><slot /></div>' },
          AModal: { template: '<div />' },
        },
      },
    })
    try {
      expect(wrapper.findAll('.pet-name').map(node => node.text())).toEqual(names)
      expect(wrapper.findAll('.pet-gender')).toHaveLength(2)
      expect(wrapper.findAll('.pet-actions')).toHaveLength(3)
      expect(wrapper.findAll('.pet-item').every(node => node.attributes('draggable') === 'true')).toBe(true)
    } finally {
      wrapper.unmount()
    }
  })
})
