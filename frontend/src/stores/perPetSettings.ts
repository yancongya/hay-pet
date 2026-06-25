import { defineStore } from 'pinia'
import { ref, computed, watch } from 'vue'
import { usePetStore } from './pet'

/**
 * 宠物级配置接口
 * 每只宠物独立的配置数据
 */
export interface PetSettings {
  /** 宠物 ID */
  petId: string
  /** 自定义花费分类 */
  customExpenseCategories: Array<{ value: string; label: string; iconName: string; color: string }>
  /** 自定义事件类型 */
  customEventTypes: Array<{ value: string; label: string; iconName: string; color: string }>
  /** 性格标签 */
  personalityTags: string[]
  /** 习惯标签 */
  habitTags: string[]
  /** 提醒设置 */
  reminderDefaults: {
    advanceNotice: number  // 提前多少分钟通知
    defaultPriority: 'low' | 'medium' | 'high'
  }
}

const DEFAULT_PET_SETTINGS: PetSettings = {
  petId: '',
  customExpenseCategories: [],
  customEventTypes: [],
  personalityTags: [],
  habitTags: [],
  reminderDefaults: {
    advanceNotice: 60,
    defaultPriority: 'medium',
  },
}

function loadPetSettings(petId: string): PetSettings {
  try {
    const stored = localStorage.getItem(`pet_settings_${petId}`)
    return stored ? { ...DEFAULT_PET_SETTINGS, ...JSON.parse(stored), petId } : { ...DEFAULT_PET_SETTINGS, petId }
  } catch {
    return { ...DEFAULT_PET_SETTINGS, petId }
  }
}

function savePetSettings(petId: string, settings: PetSettings) {
  localStorage.setItem(`pet_settings_${petId}`, JSON.stringify(settings))
}

/**
 * 宠物级配置 Store
 * 每只宠物有独立的配置（自定义分类、标签等）
 */
export const usePerPetSettingsStore = defineStore('perPetSettings', () => {
  const petStore = usePetStore()
  const settingsCache = ref<Record<string, PetSettings>>({})

  // 当前宠物的配置
  const currentSettings = computed<PetSettings>(() => {
    const petId = petStore.activePetId
    if (!petId) return { ...DEFAULT_PET_SETTINGS, petId: '' }
    if (!settingsCache.value[petId]) {
      settingsCache.value[petId] = loadPetSettings(petId)
    }
    return settingsCache.value[petId]
  })

  // 当切换宠物时重新加载
  watch(() => petStore.activePetId, (petId) => {
    if (petId && !settingsCache.value[petId]) {
      settingsCache.value[petId] = loadPetSettings(petId)
    }
  })

  // 保存当前宠物的配置
  function saveSettings(settings: Partial<PetSettings>) {
    const petId = petStore.activePetId
    if (!petId) return

    const current = settingsCache.value[petId] || loadPetSettings(petId)
    const updated = { ...current, ...settings, petId }
    settingsCache.value[petId] = updated
    savePetSettings(petId, updated)
  }

  // 添加自定义花费分类
  function addCustomExpenseCategory(cat: { value: string; label: string; iconName: string; color: string }) {
    const settings = currentSettings.value
    saveSettings({
      customExpenseCategories: [...settings.customExpenseCategories, cat],
    })
  }

  // 删除自定义花费分类
  function removeCustomExpenseCategory(value: string) {
    const settings = currentSettings.value
    saveSettings({
      customExpenseCategories: settings.customExpenseCategories.filter(c => c.value !== value),
    })
  }

  // 添加自定义事件类型
  function addCustomEventType(type: { value: string; label: string; iconName: string; color: string }) {
    const settings = currentSettings.value
    saveSettings({
      customEventTypes: [...settings.customEventTypes, type],
    })
  }

  // 删除自定义事件类型
  function removeCustomEventType(value: string) {
    const settings = currentSettings.value
    saveSettings({
      customEventTypes: settings.customEventTypes.filter(t => t.value !== value),
    })
  }

  // 更新标签
  function setPersonalityTags(tags: string[]) {
    saveSettings({ personalityTags: tags })
  }

  function setHabitTags(tags: string[]) {
    saveSettings({ habitTags: tags })
  }

  // 更新提醒默认设置
  function setReminderDefaults(defaults: Partial<PetSettings['reminderDefaults']>) {
    const settings = currentSettings.value
    saveSettings({
      reminderDefaults: { ...settings.reminderDefaults, ...defaults },
    })
  }

  // 获取所有宠物的配置列表
  function getAllPetSettings(): PetSettings[] {
    return petStore.pets.map(pet => loadPetSettings(pet.id))
  }

  // 获取数据库大小估算（单个宠物的所有 localStorage 数据）
  function estimatePetStorageSize(petId: string): number {
    let total = 0
    const keys = Object.keys(localStorage)
    for (const key of keys) {
      if (key.includes(petId) || key.startsWith('pet_')) {
        const value = localStorage.getItem(key)
        if (value) {
          total += new Blob([value]).size
        }
      }
    }
    return total
  }

  return {
    currentSettings,
    saveSettings,
    addCustomExpenseCategory,
    removeCustomExpenseCategory,
    addCustomEventType,
    removeCustomEventType,
    setPersonalityTags,
    setHabitTags,
    setReminderDefaults,
    getAllPetSettings,
    estimatePetStorageSize,
  }
})
