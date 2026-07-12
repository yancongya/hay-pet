import { afterEach, describe, expect, it } from 'vitest'
import {
  getAllBreeds,
  getBreedInfo,
  getBreedsBySize,
  getMonthlyExpenseRange,
  getWeightRange,
  setBreedLookupConfig,
} from './breedLookup'
import type { PetConfig } from '@/api/petConfig'

describe('breedLookup runtime config', () => {
  afterEach(() => {
    setBreedLookupConfig(null)
  })

  it('uses pet-config data before parrot fallback standards', () => {
    setBreedLookupConfig({
      schema_version: '1.0.0',
      version: 8,
      updated_at: '2026-07-10T00:00:00Z',
      units: { weight: 'g', length: 'cm', currency: 'CNY' },
      types: [{ id: 'tester', label: '测试宠物', enabled: true }],
      age_stages: [],
      breeds: [
        {
          id: 'tester_breed',
          type: 'tester',
          label: '配置联调品种',
          size: 'medium',
          enabled: true,
          weight_ranges: {
            adult: { min: 10, max: 20, average: 15 },
          },
          monthly_expense: { min: 1, max: 5, average: 3 },
          common_events: ['checkup'],
          colors: ['green'],
        },
      ],
      colors: [{ id: 'green', label: '绿色' }],
      avatar_presets: [],
    } as PetConfig)

    expect(getBreedInfo('tester_breed')?.nameKey).toBe('配置联调品种')
    expect(getWeightRange('tester_breed', 'adult')).toEqual({
      min: 10,
      max: 20,
      average: 15,
    })
    expect(getMonthlyExpenseRange('tester_breed')).toEqual({
      min: 1,
      max: 5,
      average: 3,
    })
    expect(getAllBreeds()).toEqual([
      { value: 'tester_breed', nameKey: '配置联调品种', size: 'medium' },
    ])
    expect(getBreedsBySize('medium')).toEqual([
      { value: 'tester_breed', nameKey: '配置联调品种' },
    ])
  })
})
