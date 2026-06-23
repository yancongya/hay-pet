import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { usePetStore } from './pet'
import { MOCK_WEIGHTS } from '@/mock/data'

export interface WeightRecord {
  id: string
  pet_id: string
  weight: number
  date: string
  notes?: string
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || 
         localStorage.getItem('access_token') === 'demo-token'
}

export const useWeightStore = defineStore('weight', () => {
  const records = ref<WeightRecord[]>([])
  const loading = ref(false)
  const error = ref<string | null>(null)

  const petStore = usePetStore()

  // 当前宠物的体重记录
  const currentRecords = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    if (isDemoMode()) {
      return MOCK_WEIGHTS[petId] || []
    }
    return records.value.filter(r => r.pet_id === petId)
  })

  // 最新体重
  const latestWeight = computed(() => {
    if (currentRecords.value.length === 0) return null
    return currentRecords.value[0]
  })

  // 体重变化
  const weightChange = computed(() => {
    if (currentRecords.value.length < 2) return null
    const latest = currentRecords.value[0].weight
    const previous = currentRecords.value[1].weight
    return {
      value: latest - previous,
      isUp: latest > previous,
    }
  })

  async function fetchRecords() {
    if (isDemoMode()) return
    loading.value = true
    try {
      // TODO: 调用 API
    } catch (err: any) {
      error.value = err.message
    } finally {
      loading.value = false
    }
  }

  async function addRecord(record: Omit<WeightRecord, 'id'>) {
    if (isDemoMode()) {
      const newRecord: WeightRecord = {
        id: `w-${Date.now()}`,
        ...record,
      }
      records.value.unshift(newRecord)
      return newRecord
    }
    // TODO: 调用 API
    return null
  }

  async function deleteRecord(id: string) {
    if (isDemoMode()) {
      records.value = records.value.filter(r => r.id !== id)
      return
    }
    // TODO: 调用 API
  }

  return {
    records,
    currentRecords,
    latestWeight,
    weightChange,
    loading,
    error,
    fetchRecords,
    addRecord,
    deleteRecord,
  }
})
