import { describe, expect, it } from 'vitest'
import type { PetConfig } from '@/api/petConfig'
import {
  findTaxonomyItem,
  taxonomyColor,
  taxonomyItems,
  taxonomyLabel,
} from './taxonomyLookup'

function baseConfig(recordCategories: PetConfig['record_categories']): PetConfig {
  return {
    schema_version: '1.0.0',
    version: 1,
    updated_at: '2026-07-10T00:00:00Z',
    units: { weight: 'g', length: 'cm', currency: 'CNY' },
    types: [],
    age_stages: [],
    breeds: [],
    colors: [],
    avatar_presets: [],
    record_categories: recordCategories,
  }
}

describe('taxonomyLookup runtime config', () => {
  it('uses configured taxonomy items and sorts by sort value', () => {
    const config = baseConfig({
      expense: [
        { id: 'medical', label: '医疗', icon: 'Cross', color: '#ef4444', sort: 20, enabled: true },
        { id: 'food', label: '口粮', icon: 'Bowl', color: '#8b5cf6', sort: 10, enabled: true },
      ],
      event: [],
      photo_tags: [],
    })

    expect(taxonomyItems(config, 'expense').map(item => item.id)).toEqual(['food', 'medical'])
    expect(taxonomyLabel(config, 'expense', 'food')).toBe('口粮')
    expect(taxonomyColor(config, 'expense', 'medical')).toBe('#ef4444')
  })

  it('resolves aliases for legacy ids', () => {
    const config = baseConfig({
      expense: [],
      event: [
        {
          id: 'vaccination',
          label: '疫苗',
          icon: 'Syringe',
          color: '#f59e0b',
          sort: 10,
          enabled: true,
          aliases: ['vaccine'],
        },
      ],
      photo_tags: [],
    })

    expect(findTaxonomyItem(config, 'event', 'vaccine')?.id).toBe('vaccination')
    expect(taxonomyLabel(config, 'event', 'vaccine')).toBe('疫苗')
  })

  it('falls back when config does not include a taxonomy group', () => {
    expect(taxonomyLabel(null, 'photo_tags', 'weight')).toBe('体重记录')
    expect(taxonomyLabel(null, 'expense', 'food')).toBe('食物')
  })
})
