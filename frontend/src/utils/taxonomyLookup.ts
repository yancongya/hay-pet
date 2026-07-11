import { EXPENSE_CATEGORIES, EVENT_TYPES } from '@/mock/data'
import type { PetConfig, TaxonomyItem } from '@/api/petConfig'

export type TaxonomyGroup = 'expense' | 'event' | 'photo_tags'

const FALLBACK_PHOTO_TAGS: TaxonomyItem[] = [
  {
    id: 'weight',
    label: '体重记录',
    icon: 'Scale',
    color: '#21a67a',
    sort: 10,
    enabled: true,
    fixed: true,
  },
  {
    id: 'expense',
    label: '花费记录',
    icon: 'ReceiptText',
    color: '#8b5cf6',
    sort: 20,
    enabled: true,
    fixed: true,
  },
  {
    id: 'event',
    label: '事件记录',
    icon: 'NotebookTabs',
    color: '#f28d34',
    sort: 30,
    enabled: true,
    fixed: true,
  },
]

const FALLBACK_EXPENSE_CATEGORIES: TaxonomyItem[] = [
  {
    id: 'food',
    label: '食物',
    icon: 'Bowl',
    color: '#8b5cf6',
    sort: 10,
    enabled: true,
    aliases: ['bird_food', 'supplies'],
  },
  {
    id: 'medical',
    label: '医疗',
    icon: 'BriefcaseMedical',
    color: '#ef4444',
    sort: 20,
    enabled: true,
    aliases: ['health'],
  },
  {
    id: 'grooming',
    label: '护理',
    icon: 'Scissors',
    color: '#ec4899',
    sort: 30,
    enabled: true,
    aliases: ['bath'],
  },
  {
    id: 'toys',
    label: '玩具',
    icon: 'Puzzle',
    color: '#f59e0b',
    sort: 40,
    enabled: true,
    aliases: ['toy'],
  },
  {
    id: 'supplies',
    label: '用品',
    icon: 'Package',
    color: '#3b82f6',
    sort: 50,
    enabled: true,
    aliases: ['cage', 'perch'],
  },
  {
    id: 'other',
    label: '其他',
    icon: 'MoreHorizontal',
    color: '#64748b',
    sort: 90,
    enabled: true,
    aliases: [],
  },
]

export function fallbackTaxonomyItems(group: TaxonomyGroup): TaxonomyItem[] {
  if (group === 'expense') {
    const configuredIds = new Set(FALLBACK_EXPENSE_CATEGORIES.flatMap(item => [item.id, ...(item.aliases || [])]))
    const legacy = EXPENSE_CATEGORIES.filter(item => !configuredIds.has(item.value)).map((item, index) => ({
      id: item.value,
      label: item.label,
      icon: item.icon,
      color: item.color,
      sort: 200 + (index + 1) * 10,
      enabled: true,
      aliases: [],
    }))
    return [...FALLBACK_EXPENSE_CATEGORIES, ...legacy]
  }
  if (group === 'event') {
    return EVENT_TYPES.map((item, index) => ({
      id: item.value,
      label: item.label,
      icon: item.icon,
      color: item.color,
      sort: (index + 1) * 10,
      enabled: true,
      aliases: item.value === 'vaccination' ? ['vaccine'] : [],
      system: item.value === 'profile_change' || item.value === 'settings_change',
    }))
  }
  return FALLBACK_PHOTO_TAGS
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
