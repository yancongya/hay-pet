import type { PetConfig, TaxonomyItem } from '@/api/petConfig'
import { taxonomyItems } from '@/utils/taxonomyLookup'
import { getTagColor } from '@/utils/tagColors'

const LEGACY_FIXED_PHOTO_TAGS: Record<string, string> = {
  weight: '体重记录',
  expense: '花费记录',
  event: '事件记录',
}

export interface ResolvedPhotoTag {
  id: string
  label: string
  color: string
  configured: boolean
  fixed: boolean
}

export function resolvePhotoTag(
  config: PetConfig | null | undefined,
  value: string | null | undefined,
  colorFallback?: string,
): ResolvedPhotoTag {
  const raw = (value || '').trim()
  const configured = findPhotoTagItem(config, raw)

  if (configured) {
    return {
      id: configured.id,
      label: configured.label,
      color: configured.color || colorFallback || getTagColor(raw || configured.id),
      configured: true,
      fixed: configured.fixed === true,
    }
  }

  return {
    id: raw,
    label: raw,
    color: colorFallback || getTagColor(raw),
    configured: false,
    fixed: false,
  }
}

export function normalizePhotoTagValue(config: PetConfig | null | undefined, value: string): string {
  const resolved = resolvePhotoTag(config, value)
  return resolved.configured ? resolved.id : value.trim()
}

export function photoTagsMatch(config: PetConfig | null | undefined, storedTag: string, queryTag: string): boolean {
  const stored = resolvePhotoTag(config, storedTag)
  const query = resolvePhotoTag(config, queryTag)
  return stored.id === query.id || stored.label === query.label || storedTag === queryTag
}

function findPhotoTagItem(config: PetConfig | null | undefined, value: string): TaxonomyItem | null {
  if (!value) return null
  return taxonomyItems(config, 'photo_tags', { includeDisabled: true }).find(item => {
    if (item.id === value || item.label === value) return true
    if (LEGACY_FIXED_PHOTO_TAGS[item.id] === value) return true
    return (item.aliases || []).includes(value)
  }) || null
}
