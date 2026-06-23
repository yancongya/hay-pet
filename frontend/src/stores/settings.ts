import { defineStore } from 'pinia'
import { ref } from 'vue'

export type WeightUnit = 'kg' | 'g' | 'lb'
export type ThemeMode = 'light' | 'dark'

export const useSettingsStore = defineStore('settings', () => {
  const weightUnit = ref<WeightUnit>((localStorage.getItem('weightUnit') as WeightUnit) || 'kg')
  const dateFormat = ref<string>(localStorage.getItem('dateFormat') || 'YYYY-MM-DD')
  const theme = ref<ThemeMode>((localStorage.getItem('theme') as ThemeMode) || 'light')

  function setWeightUnit(unit: WeightUnit) {
    weightUnit.value = unit
    localStorage.setItem('weightUnit', unit)
  }

  function setDateFormat(format: string) {
    dateFormat.value = format
    localStorage.setItem('dateFormat', format)
  }

  function setTheme(newTheme: ThemeMode) {
    theme.value = newTheme
    localStorage.setItem('theme', newTheme)
  }

  return {
    weightUnit,
    dateFormat,
    theme,
    setWeightUnit,
    setDateFormat,
    setTheme,
  }
})
