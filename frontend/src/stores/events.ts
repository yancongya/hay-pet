import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { usePetStore } from './pet'
import { MOCK_EVENTS, MOCK_RECORD_TYPES } from '@/mock/data'

export interface EventRecord {
  id: string
  pet_id: string
  date: string
  record_type: string
  description?: string
  next_due_date?: string
}

export interface RecordType {
  id: string
  value: string
  label: string
  color: string
  is_system: boolean
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || 
         localStorage.getItem('access_token') === 'demo-token'
}

export const useEventsStore = defineStore('events', () => {
  const records = ref<EventRecord[]>([])
  const recordTypes = ref<RecordType[]>(MOCK_RECORD_TYPES)
  const loading = ref(false)
  const error = ref<string | null>(null)

  const petStore = usePetStore()

  const currentRecords = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    if (isDemoMode()) {
      return MOCK_EVENTS[petId] || []
    }
    return records.value.filter(r => r.pet_id === petId)
  })

  function getTypeLabel(value: string): string {
    return recordTypes.value.find(t => t.value === value)?.label || value
  }

  function getTypeColor(value: string): string {
    return recordTypes.value.find(t => t.value === value)?.color || '#909399'
  }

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

  async function addRecord(record: Omit<EventRecord, 'id'>) {
    if (isDemoMode()) {
      const newRecord: EventRecord = {
        id: `e-${Date.now()}`,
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
    recordTypes,
    currentRecords,
    loading,
    error,
    getTypeLabel,
    getTypeColor,
    fetchRecords,
    addRecord,
    deleteRecord,
  }
})
