import { parse } from 'vue/compiler-sfc'
import { describe, expect, it } from 'vitest'
import configSource from './PetConfigManagementView.vue?raw'
import settingsSource from './SettingsView.vue?raw'
import layoutSource from '@/components/layout/SettingsPageLayout.vue?raw'

// CSS contracts supplement the real-browser bounds and theme assertions.
function rule(source: string, selector: string): CSSStyleDeclaration {
  const element = document.createElement('style')
  element.textContent = parse(source).descriptor.styles.map(style => style.content).join('\n')
  document.head.append(element)
  try {
    const found = Array.from(element.sheet!.cssRules).find(item =>
      item instanceof CSSStyleRule && item.selectorText === selector,
    ) as CSSStyleRule | undefined
    expect(found, selector).toBeDefined()
    return found!.style
  } finally {
    element.remove()
  }
}

describe('configuration and preset dialog layout', () => {
  it('wraps toolbar controls instead of their short labels', () => {
    expect(rule(layoutSource, '.header-actions').getPropertyValue('flex-wrap')).toBe('wrap')
    expect(rule(configSource, '.btn-action').getPropertyValue('white-space')).toBe('nowrap')
  })

  it('keeps configuration metadata inside its grid item', () => {
    expect(rule(configSource, '.summary-card').getPropertyValue('min-width')).toBe('0px')
    expect(rule(configSource, '.summary-card small').getPropertyValue('overflow-wrap')).toBe('anywhere')
  })

  it('applies the existing text token to the teleported pet dialog title', () => {
    expect(rule(settingsSource, '.create-pet-title').getPropertyValue('color')).toBe('var(--color-text)')
  })
})
