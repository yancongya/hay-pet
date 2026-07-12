import { computed, onMounted, ref, watch } from 'vue'
import client, { isDemoMode } from '@/api/client'
import { usePetStore } from '@/stores/pet'

export interface DataCategory {
  name: string
  count: number
  sizeBytes: number
  percentage: number
  color: string
  icon: string
}

interface PetStorageStats {
  record_count: number
  total_bytes: number
  categories: Record<string, { count: number; bytes: number }>
}

interface AccountStorageStats {
  pet_count: number
  total_bytes: number
}

const categoryMeta: Record<string, Pick<DataCategory, 'name' | 'color' | 'icon'>> = {
  weights: { name: '体重记录', color: '#10b981', icon: '⚖️' },
  expenses: { name: '花费记录', color: '#8b5cf6', icon: '💰' },
  events: { name: '事件记录', color: '#3b82f6', icon: '📋' },
  media: { name: '照片/视频/音频', color: '#f59e0b', icon: '📷' },
  profile: { name: '宠物档案', color: '#ff8c42', icon: '🐾' },
}

function localStorageSize(): number {
  let total = 0
  for (let index = 0; index < localStorage.length; index += 1) {
    const key = localStorage.key(index)
    const value = key ? localStorage.getItem(key) : null
    if (key && value) total += new Blob([key, value]).size
  }
  return total
}

export function useDatabaseStats() {
  const petStore = usePetStore()
  const petStats = ref<PetStorageStats | null>(null)
  const accountStats = ref<AccountStorageStats | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)

  async function load() {
    const petId = petStore.activePetId
    if (!petId || isDemoMode()) return
    loading.value = true
    error.value = null
    try {
      const [pet, account] = await Promise.all([
        client.get<unknown, PetStorageStats>(`/storage/pets/${petId}`),
        client.get<unknown, AccountStorageStats>('/storage/me'),
      ])
      petStats.value = pet
      accountStats.value = account
    } catch (cause) {
      error.value = cause instanceof Error ? cause.message : '存储统计加载失败'
    } finally {
      loading.value = false
    }
  }

  watch(() => petStore.activePetId, load)
  onMounted(load)

  const categories = computed<DataCategory[]>(() => {
    const entries = Object.entries(petStats.value?.categories ?? {})
      .map(([key, value]) => ({
        ...(categoryMeta[key] ?? { name: key, color: '#94a3b8', icon: '📦' }),
        count: value.count,
        sizeBytes: value.bytes,
        percentage: 0,
      }))
      .filter(item => item.sizeBytes > 0)
    const total = entries.reduce((sum, item) => sum + item.sizeBytes, 0) || 1
    entries.forEach(item => { item.percentage = Math.round(item.sizeBytes / total * 100) })
    return entries.sort((a, b) => b.sizeBytes - a.sizeBytes)
  })

  const totalSizeBytes = computed(() => petStats.value?.total_bytes ?? 0)
  const totalSizeKB = computed(() => (totalSizeBytes.value / 1024).toFixed(1))
  const totalSizeMB = computed(() => (totalSizeBytes.value / 1024 / 1024).toFixed(2))
  const recordCount = computed(() => petStats.value?.record_count ?? 0)
  const globalStats = computed(() => ({
    petCount: accountStats.value?.pet_count ?? petStore.pets.length,
    serverTotalBytes: accountStats.value?.total_bytes ?? 0,
    localCacheBytes: localStorageSize(),
  }))

  return {
    categories,
    totalSizeBytes,
    totalSizeKB,
    totalSizeMB,
    recordCount,
    globalStats,
    loading,
    error,
    reload: load,
  }
}
