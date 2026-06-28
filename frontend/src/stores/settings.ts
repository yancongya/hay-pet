import { defineStore } from 'pinia'
import { ref } from 'vue'

export type WeightUnit = 'kg' | 'g' | 'lb'
export type ThemeMode = 'light' | 'dark' | 'system'
export type Language = 'zh-CN' | 'en'

export type DetailTab = 'all' | 'weight' | 'expense' | 'event'

export interface MediaSettings {
  maxAvatarSize: number      // MB
  maxCoverSize: number       // MB
  maxRecordPhotoSize: number // MB
  maxAlbumSize: number       // MB
  maxVideoSize: number       // MB
  allowVideo: boolean
  allowedFormats: string[]   // ['image/jpeg', 'image/png', 'image/webp', 'video/mp4']
}

const DEFAULT_MEDIA: MediaSettings = {
  maxAvatarSize: 5,
  maxCoverSize: 5,
  maxRecordPhotoSize: 5,
  maxAlbumSize: 10,
  maxVideoSize: 50,
  allowVideo: true,
  allowedFormats: ['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'video/mp4', 'video/webm'],
}

function loadMediaSettings(): MediaSettings {
  try {
    const stored = localStorage.getItem('mediaSettings')
    return stored ? { ...DEFAULT_MEDIA, ...JSON.parse(stored) } : { ...DEFAULT_MEDIA }
  } catch {
    return { ...DEFAULT_MEDIA }
  }
}

function detectSystemTheme(): ThemeMode {
  const stored = localStorage.getItem('theme') as ThemeMode | null
  if (stored) return stored
  return window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light'
}

function detectSystemLanguage(): Language {
  const stored = localStorage.getItem('language') as Language | null
  if (stored) return stored
  const lang = navigator.language || 'zh-CN'
  return lang.startsWith('en') ? 'en' : 'zh-CN'
}

export const useSettingsStore = defineStore('settings', () => {
  const weightUnit = ref<WeightUnit>((localStorage.getItem('weightUnit') as WeightUnit) || 'g')
  const dateFormat = ref<string>(localStorage.getItem('dateFormat') || 'YYYY-MM-DD')
  const theme = ref<ThemeMode>(detectSystemTheme())
  const language = ref<Language>(detectSystemLanguage())
  const mediaSettings = ref<MediaSettings>(loadMediaSettings())
  const showSystemLogs = ref<boolean>(localStorage.getItem('showSystemLogs') !== 'false')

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

  function setLanguage(lang: Language) {
    language.value = lang
    localStorage.setItem('language', lang)
  }

  function setMediaSettings(settings: Partial<MediaSettings>) {
    mediaSettings.value = { ...mediaSettings.value, ...settings }
    localStorage.setItem('mediaSettings', JSON.stringify(mediaSettings.value))
  }

  function setShowSystemLogs(value: boolean) {
    showSystemLogs.value = value
    localStorage.setItem('showSystemLogs', String(value))
  }

  function getMaxFileSize(context: 'avatar' | 'cover' | 'record' | 'album' | 'video'): number {
    const sizes = {
      avatar: mediaSettings.value.maxAvatarSize,
      cover: mediaSettings.value.maxCoverSize,
      record: mediaSettings.value.maxRecordPhotoSize,
      album: mediaSettings.value.maxAlbumSize,
      video: mediaSettings.value.maxVideoSize,
    }
    return sizes[context]
  }

  return {
    weightUnit,
    dateFormat,
    theme,
    language,
    mediaSettings,
    showSystemLogs,
    setWeightUnit,
    setDateFormat,
    setTheme,
    setLanguage,
    setMediaSettings,
    setShowSystemLogs,
    getMaxFileSize,
  }
})
