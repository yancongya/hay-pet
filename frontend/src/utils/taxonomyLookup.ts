import bundledPetConfig from '@/config/pet-config.generated.json'
import type { PetConfig, TaxonomyItem } from '@/api/petConfig'

export type TaxonomyGroup = 'expense' | 'event' | 'photo_tags'

export function fallbackTaxonomyItems(group: TaxonomyGroup): TaxonomyItem[] {
  return bundledPetConfig.record_categories[group].map(normalizeTaxonomyItem)
}

export function taxonomyItems(
  config: PetConfig | null | undefined,
  group: TaxonomyGroup,
  options: { includeDisabled?: boolean } = {},
): TaxonomyItem[] {
  const configured = config?.record_categories?.[group] || []
  const source = configured.length ? configured : fallbackTaxonomyItems(group)
  return source
    .filter(item => options.includeDisabled || item.enabled !== false)
    .map(normalizeTaxonomyItem)
    .sort((a, b) => a.sort - b.sort || a.label.localeCompare(b.label, 'zh-CN'))
}

export function findTaxonomyItem(
  config: PetConfig | null | undefined,
  group: TaxonomyGroup,
  value: string | null | undefined,
): TaxonomyItem | null {
  const key = value?.trim()
  if (!key) return null
  return taxonomyItems(config, group, { includeDisabled: true }).find(item => {
    if (item.id === key) return true
    return (item.aliases || []).includes(key)
  }) || null
}

export function taxonomyLabel(
  config: PetConfig | null | undefined,
  group: TaxonomyGroup,
  value: string | null | undefined,
): string {
  return findTaxonomyItem(config, group, value)?.label || value || ''
}

export function taxonomyColor(
  config: PetConfig | null | undefined,
  group: TaxonomyGroup,
  value: string | null | undefined,
): string {
  return findTaxonomyItem(config, group, value)?.color || '#64748b'
}

export function taxonomyIcon(
  config: PetConfig | null | undefined,
  group: TaxonomyGroup,
  value: string | null | undefined,
): string {
  return findTaxonomyItem(config, group, value)?.icon || 'MoreHorizontal'
}

function normalizeTaxonomyItem(item: Record<string, any>): TaxonomyItem {
  return {
    id: String(item.id || ''),
    label: String(item.label || item.id || ''),
    icon: String(item.icon || 'MoreHorizontal'),
    color: String(item.color || '#64748b'),
    sort: Number.isFinite(Number(item.sort)) ? Number(item.sort) : 999,
    enabled: item.enabled !== false,
    aliases: Array.isArray(item.aliases) ? item.aliases.map(String) : [],
    system: item.system === true,
    fixed: item.fixed === true,
  }
}
