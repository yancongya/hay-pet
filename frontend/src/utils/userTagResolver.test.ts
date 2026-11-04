import { describe, expect, it } from 'vitest'
import type { UserTag } from '@/api/userTags'
import type { PetConfig } from '@/api/petConfig'
import { resolveScopedTag, resolveUserTag } from './userTagResolver'

const tag: UserTag = { id: 'tag-1', user_id: 'user-1', scope: 'photo', name: '户外', normalized_name: '户外', icon: 'TreePine', color: '#22c55e', sort: 10, enabled: true, version: 1, created_at: '2026-07-12T00:00:00Z', updated_at: '2026-07-12T00:00:00Z' }
const config = { schema_version: '1', version: 1, updated_at: '', units: {}, types: [], age_stages: [], breeds: [], colors: [], avatar_presets: [], record_categories: { expense: [], event: [], photo_tags: [{ id: 'weight', label: '体重记录', icon: 'Scale', color: '#10b981', sort: 10, enabled: true, fixed: true }] } } satisfies PetConfig

describe('userTagResolver', () => {
  it('resolves stable IDs and historical names to an account tag', () => {
    expect(resolveUserTag([tag], 'tag-1')).toBe(tag)
    expect(resolveScopedTag('photo', '户外', [tag], config)).toMatchObject({ id: 'tag-1', label: '户外', source: 'user' })
  })
  it('falls back to read-only system taxonomy, then preserves unknown labels', () => {
    expect(resolveScopedTag('photo', 'weight', [], config)).toMatchObject({ label: '体重记录', source: 'system', fixed: true })
    expect(resolveScopedTag('event', '旧标签', [], config)).toMatchObject({ id: '旧标签', label: '旧标签', source: 'legacy' })
  })
  it('prefers IDs over colliding names and ignores tombstones', () => {
    const collision = { ...tag, id: 'another-id', name: 'tag-1', normalized_name: 'tag-1' }
    expect(resolveUserTag([collision, tag], 'tag-1')).toBe(tag)
    expect(resolveUserTag([{ ...tag, deleted_at: '2026-11-03T00:00:00Z' }], 'tag-1')).toBeUndefined()
  })
  it('retains disabled labels and does not mark ordinary taxonomy as fixed', () => {
    expect(resolveScopedTag('photo', 'tag-1', [{ ...tag, enabled: false }], config)).toMatchObject({ label: tag.name, enabled: false })
    const ordinary = { ...config, record_categories: { ...config.record_categories, photo_tags: [
      { id: 'daily', label: 'Daily', icon: 'Camera', color: '#123456', sort: 1, enabled: false, fixed: false },
    ] } }
    expect(resolveScopedTag('photo', 'daily', [], ordinary)).toMatchObject({ fixed: false, enabled: false })
    expect(resolveScopedTag('photo', 'weight', [], ordinary)).toMatchObject({ id: 'weight', fixed: true })
  })
})
