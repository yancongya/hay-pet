import { computed } from 'vue'
import { usePetStore } from '@/stores/pet'
import { useSettingsStore } from '@/stores/settings'
import {
  MOCK_WEIGHTS,
  MOCK_EXPENSES,
  MOCK_EVENTS,
  MOCK_PHOTOS,
  MOCK_REMINDERS,
  MOCK_PETS,
  MOCK_PET_PROFILES,
} from '@/mock/data'

export interface DataCategory {
  name: string
  count: number
  sizeBytes: number
  percentage: number
  color: string
  icon: string
}

function estimateSize(obj: any): number {
  try {
    return new Blob([JSON.stringify(obj)]).size
  } catch {
    return 200
  }
}

/** 图片 URL 估算真实文件大小（远大于 JSON 字符串） */
const IMAGE_AVG_SIZE = 200 * 1024   // ~200KB per image
const VIDEO_AVG_SIZE = 3 * 1024 * 1024  // ~3MB per video

function isVideoUrl(url: string): boolean {
  return /\.(mp4|webm|ogg)$/i.test(url) || url.includes('video/')
}

/** 估算包含图片/视频的记录的真实存储（含媒体文件） */
function estimateRecordMediaSize(record: any): number {
  let size = estimateSize(record)
  if (record.images && Array.isArray(record.images)) {
    for (const url of record.images) {
      size += isVideoUrl(url) ? VIDEO_AVG_SIZE : IMAGE_AVG_SIZE
    }
  }
  return size
}

function localStorageSize(): number {
  let total = 0
  for (let i = 0; i < localStorage.length; i++) {
    const key = localStorage.key(i)
    if (key) {
      const val = localStorage.getItem(key)
      if (val) total += new Blob([key + val]).size
    }
  }
  return total
}

export function useDatabaseStats() {
  const petStore = usePetStore()
  const settingsStore = useSettingsStore()

  const categories = computed<DataCategory[]>(() => {
    const petId = petStore.activePetId
    if (!petId) return []

    const weights = MOCK_WEIGHTS[petId] || []
    const expenses = MOCK_EXPENSES[petId] || []
    const events = MOCK_EVENTS[petId] || []
    const photos = MOCK_PHOTOS[petId] || []
    const reminders = MOCK_REMINDERS[petId] || []
    const pet = MOCK_PETS.find((p: any) => p.id === petId)
    const profile = MOCK_PET_PROFILES[petId]

    const weightSize = weights.reduce((s: number, r: any) => s + estimateRecordMediaSize(r), 0)
    const expenseSize = expenses.reduce((s: number, r: any) => s + estimateRecordMediaSize(r), 0)
    const eventSize = events.reduce((s: number, r: any) => s + estimateRecordMediaSize(r), 0)
    const photoSize = photos.reduce((s: number, r: any) => s + estimateRecordMediaSize(r), 0)
    const reminderSize = reminders.reduce((s: number, r: any) => s + estimateSize(r), 0)
    const petSize = pet ? estimateSize(pet) : 0
    const profileSize = profile ? estimateSize(profile) : 0

    const settingsSize = estimateSize({
      weightUnit: settingsStore.weightUnit,
      dateFormat: settingsStore.dateFormat,
      theme: settingsStore.theme,
      mediaSettings: settingsStore.mediaSettings,
    })

    let petConfigSize = 0
    const petLocalStorageKeys: string[] = []
    for (let i = 0; i < localStorage.length; i++) {
      const key = localStorage.key(i) || ''
      if (key.includes(petId) || key.startsWith('pet_settings_') || key === 'activePetId') {
        const val = localStorage.getItem(key) || ''
        petConfigSize += new Blob([key + val]).size
        petLocalStorageKeys.push(key)
      }
    }

    let otherSize = 0
    const accounted = new Set(['weightUnit', 'dateFormat', 'theme', 'mediaSettings', 'activePetId', ...petLocalStorageKeys])
    for (let i = 0; i < localStorage.length; i++) {
      const key = localStorage.key(i) || ''
      if (!accounted.has(key)) {
        const val = localStorage.getItem(key) || ''
        otherSize += new Blob([key + val]).size
      }
    }

    const result: DataCategory[] = [
      { name: '体重记录', count: weights.length, sizeBytes: weightSize, percentage: 0, color: '#10b981', icon: '⚖️' },
      { name: '花费记录', count: expenses.length, sizeBytes: expenseSize, percentage: 0, color: '#8b5cf6', icon: '💰' },
      { name: '事件记录', count: events.length, sizeBytes: eventSize, percentage: 0, color: '#3b82f6', icon: '📋' },
      { name: '照片/视频', count: photos.length, sizeBytes: photoSize, percentage: 0, color: '#f59e0b', icon: '📷' },
      { name: '提醒事项', count: reminders.length, sizeBytes: reminderSize, percentage: 0, color: '#ec4899', icon: '🔔' },
      { name: '宠物档案', count: pet ? 1 : 0, sizeBytes: petSize, percentage: 0, color: '#ff8c42', icon: '🐾' },
      { name: '档案详情', count: profile ? 1 : 0, sizeBytes: profileSize, percentage: 0, color: '#e67e22', icon: '📄' },
      { name: '系统设置', count: 1, sizeBytes: settingsSize, percentage: 0, color: '#6366f1', icon: '⚙️' },
      { name: '宠物配置', count: petLocalStorageKeys.length, sizeBytes: petConfigSize, percentage: 0, color: '#14b8a6', icon: '🛠️' },
      { name: '其他数据', count: 0, sizeBytes: otherSize, percentage: 0, color: '#94a3b8', icon: '📦' },
    ].filter(c => c.sizeBytes > 0)

    const total = result.reduce((s, c) => s + c.sizeBytes, 0) || 1
    result.forEach(c => {
      c.percentage = Math.round((c.sizeBytes / total) * 100)
    })

    result.sort((a, b) => b.sizeBytes - a.sizeBytes)

    return result
  })

  const totalSizeBytes = computed(() =>
    categories.value.reduce((s, c) => s + c.sizeBytes, 0)
  )

  const recordCount = computed(() =>
    categories.value.reduce((s, c) => s + c.count, 0)
  )

  const totalSizeKB = computed(() => (totalSizeBytes.value / 1024).toFixed(1))
  const totalSizeMB = computed(() => (totalSizeBytes.value / (1024 * 1024)).toFixed(2))

  const globalStats = computed(() => {
    const petCount = petStore.pets.length
    const totalLS = localStorageSize()
    return {
      petCount,
      estimatedTotalBytes: totalLS,
      estimatedTotalKB: (totalLS / 1024).toFixed(1),
      estimatedTotalMB: (totalLS / (1024 * 1024)).toFixed(2),
    }
  })

  return {
    categories,
    totalSizeBytes,
    totalSizeKB,
    totalSizeMB,
    recordCount,
    globalStats,
  }
}
