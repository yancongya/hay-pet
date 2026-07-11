import type { UserTag, UserTagScope } from '@/api/userTags'
import type { PetConfig } from '@/api/petConfig'
import { resolvePhotoTag } from '@/utils/photoTaxonomy'

export interface ResolvedTag {
  id: string
  label: string
  color: string
  icon?: string | null
  source: 'user' | 'system' | 'legacy'
  fixed: boolean
  enabled: boolean
}

const FALLBACK_COLOR = '#64748b'

export function resolveUserTag(tags: UserTag[], value: string): UserTag | undefined {
  const normalized = value.trim().toLocaleLowerCase()
  return tags.find(tag =>
    tag.id === value ||
    tag.name.toLocaleLowerCase() === normalized ||
    tag.normalized_name === normalized,
  )
}

export function resolveScopedTag(
  scope: UserTagScope,
  value: string,
  userTags: UserTag[],
  config: PetConfig | null = null,
): ResolvedTag {
  const userTag = resolveUserTag(userTags.filter(tag => tag.scope === scope), value)
  if (userTag) {
    return {
      id: userTag.id,
      label: userTag.name,
      color: userTag.color || FALLBACK_COLOR,
      icon: userTag.icon,
      source: 'user',
      fixed: false,
      enabled: userTag.enabled && !userTag.deleted_at,
    }
  }
  if (scope === 'photo') {
    const system = resolvePhotoTag(config, value, FALLBACK_COLOR)
    if (system.configured) {
      return { id: system.id, label: system.label, color: system.color, source: 'system', fixed: true, enabled: true }
    }
  }
  return { id: value, label: value, color: FALLBACK_COLOR, source: 'legacy', fixed: false, enabled: true }
}
