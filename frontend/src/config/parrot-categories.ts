/**
 * 鹦鹉花费分类 + 事件类型配置
 * 使用 i18n key 进行国际化
 */

export interface CategoryItem {
  value: string
  labelKey: string
  color: string
  icon: string
  isParrotSpecific?: boolean
}

// ==================== 花费分类 ====================
// 鹦鹉专用排前面，通用排后面
export const PARROT_EXPENSE_CATEGORIES: CategoryItem[] = [
  // 鹦鹉专用
  { value: 'cage', labelKey: 'expense.category.cage', color: '#8b5cf6', icon: 'Home', isParrotSpecific: true },
  { value: 'perch', labelKey: 'expense.category.perch', color: '#6366f1', icon: 'TreePine', isParrotSpecific: true },
  { value: 'bird_food', labelKey: 'expense.category.birdFood', color: '#f59e0b', icon: 'Wheat', isParrotSpecific: true },
  { value: 'supplement', labelKey: 'expense.category.supplement', color: '#10b981', icon: 'Pill', isParrotSpecific: true },
  { value: 'wing_clipping', labelKey: 'expense.category.wingClipping', color: '#ec4899', icon: 'Scissors', isParrotSpecific: true },

  // 通用
  { value: 'medical', labelKey: 'expense.category.medical', color: '#ef4444', icon: 'Stethoscope' },
  { value: 'toy', labelKey: 'expense.category.toy', color: '#f59e0b', icon: 'ToyBrick' },
  { value: 'supplies', labelKey: 'expense.category.supplies', color: '#06b6d4', icon: 'Package' },
  { value: 'other', labelKey: 'expense.category.other', color: '#6b7280', icon: 'MoreHorizontal' },
]

// ==================== 事件类型 ====================
// 鹦鹉专用排前面，通用排后面
export const PARROT_EVENT_TYPES: CategoryItem[] = [
  // 鹦鹉专用
  { value: 'wing_clipping', labelKey: 'event.type.wingClipping', color: '#ec4899', icon: 'Scissors', isParrotSpecific: true },
  { value: 'bathing', labelKey: 'event.type.bathing', color: '#06b6d4', icon: 'Droplets', isParrotSpecific: true },
  { value: 'nail_trimming', labelKey: 'event.type.nailTrimming', color: '#8b5cf6', icon: 'Hand', isParrotSpecific: true },
  { value: 'beak_care', labelKey: 'event.type.beakCare', color: '#f59e0b', icon: 'Smile', isParrotSpecific: true },
  { value: 'feather_care', labelKey: 'event.type.featherCare', color: '#10b981', icon: 'Feather', isParrotSpecific: true },

  // 通用
  { value: 'checkup', labelKey: 'event.type.checkup', color: '#409EFF', icon: 'Stethoscope' },
  { value: 'deworming', labelKey: 'event.type.deworming', color: '#E6A23C', icon: 'Bug' },
  { value: 'illness', labelKey: 'event.type.illness', color: '#F56C6C', icon: 'Hospital' },
  { value: 'medication', labelKey: 'event.type.medication', color: '#909399', icon: 'Pill' },
  { value: 'training', labelKey: 'event.type.training', color: '#2196F3', icon: 'GraduationCap' },
  { value: 'profile_change', labelKey: 'event.type.profileChange', color: '#607D8B', icon: 'FileEdit' },
  { value: 'settings_change', labelKey: 'event.type.settingsChange', color: '#78909C', icon: 'Settings' },
  { value: 'other', labelKey: 'event.type.other', color: '#607D8B', icon: 'MoreHorizontal' },
]

// ==================== 通用分类（非鹦鹉宠物）====================
export const GENERAL_EXPENSE_CATEGORIES: CategoryItem[] = [
  { value: 'food', labelKey: 'expense.category.food', color: '#f59e0b', icon: 'UtensilsCrossed' },
  { value: 'medical', labelKey: 'expense.category.medical', color: '#ef4444', icon: 'Stethoscope' },
  { value: 'grooming', labelKey: 'expense.category.grooming', color: '#ec4899', icon: 'Scissors' },
  { value: 'toy', labelKey: 'expense.category.toy', color: '#8b5cf6', icon: 'ToyBrick' },
  { value: 'supplies', labelKey: 'expense.category.supplies', color: '#06b6d4', icon: 'Package' },
  { value: 'other', labelKey: 'expense.category.other', color: '#6b7280', icon: 'MoreHorizontal' },
]

export const GENERAL_EVENT_TYPES: CategoryItem[] = [
  { value: 'vaccination', labelKey: 'event.type.vaccination', color: '#67C23A', icon: 'Syringe' },
  { value: 'deworming', labelKey: 'event.type.deworming', color: '#E6A23C', icon: 'Bug' },
  { value: 'checkup', labelKey: 'event.type.checkup', color: '#409EFF', icon: 'Stethoscope' },
  { value: 'illness', labelKey: 'event.type.illness', color: '#F56C6C', icon: 'Hospital' },
  { value: 'medication', labelKey: 'event.type.medication', color: '#909399', icon: 'Pill' },
  { value: 'grooming', labelKey: 'event.type.grooming', color: '#E91E63', icon: 'Scissors' },
  { value: 'training', labelKey: 'event.type.training', color: '#2196F3', icon: 'GraduationCap' },
  { value: 'profile_change', labelKey: 'event.type.profileChange', color: '#607D8B', icon: 'FileEdit' },
  { value: 'settings_change', labelKey: 'event.type.settingsChange', color: '#78909C', icon: 'Settings' },
  { value: 'other', labelKey: 'event.type.other', color: '#607D8B', icon: 'MoreHorizontal' },
]

/**
 * 根据宠物类型获取花费分类
 */
export function getExpenseCategoriesForType(type: string): CategoryItem[] {
  if (type === 'parrot') {
    return PARROT_EXPENSE_CATEGORIES
  }
  return GENERAL_EXPENSE_CATEGORIES
}

/**
 * 根据宠物类型获取事件类型
 */
export function getEventTypesForType(type: string): CategoryItem[] {
  if (type === 'parrot') {
    return PARROT_EVENT_TYPES
  }
  return GENERAL_EVENT_TYPES
}
