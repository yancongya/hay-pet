import { describe, expect, it } from 'vitest'
import type { PetConfig } from '@/api/petConfig'
import { normalizePhotoTagValue, photoTagsMatch, resolvePhotoTag } from './photoTaxonomy'

const config = {
  schema_version: '1.0.0',
  version: 1,
  updated_at: '2026-07-10T00:00:00Z',
  units: { weight: 'g', length: 'cm', currency: 'CNY' },
  types: [],
  age_stages: [],
  breeds: [],
  colors: [],
  avatar_presets: [],
  record_categories: {
    expense: [],
    event: [],
    photo_tags: [
      { id: 'weight', label: '称重档案', icon: 'Scale', color: '#123456', sort: 10, enabled: true, fixed: true },
      { id: 'expense', label: '账单附件', icon: 'ReceiptText', color: '#abcdef', sort: 20, enabled: true, fixed: true },
    ],
  },
} satisfies PetConfig

describe('photoTaxonomy', () => {
  it('resolves fixed photo tags from config by stable id', () => {
    expect(resolvePhotoTag(config, 'weight')).toMatchObject({
      id: 'weight',
      label: '称重档案',
      color: '#123456',
      configured: true,
    })
  })

  it('maps legacy Chinese fixed labels to configured ids', () => {
    expect(normalizePhotoTagValue(config, '体重记录')).toBe('weight')
    expect(photoTagsMatch(config, 'weight', '体重记录')).toBe(true)
  })

  it('keeps custom tags unchanged with fallback color', () => {
    expect(resolvePhotoTag(config, '户外', '#ff0000')).toMatchObject({
      id: '户外',
      label: '户外',
      color: '#ff0000',
      configured: false,
    })
  })
})
