import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { usePetStore } from './pet'
import { MOCK_EXPENSES } from '@/mock/data'

export interface ExpenseRecord {
  id: string
  pet_id: string
  category: string
  amount: number
  date: string
  description?: string
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

export const useExpensesStore = defineStore('expenses', () => {
  const records = ref<ExpenseRecord[]>([])
  const loading = ref(false)
  const petStore = usePetStore()

  const currentRecords = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    return isDemoMode() ? (MOCK_EXPENSES[petId] || []) : records.value.filter(r => r.pet_id === petId)
  })

  const totalAmount = computed(() => currentRecords.value.reduce((sum, r) => sum + r.amount, 0))

  const byCategory = computed(() => {
    const map: Record<string, number> = {}
    currentRecords.value.forEach(r => {
      map[r.category] = (map[r.category] || 0) + r.amount
    })
    return Object.entries(map).map(([category, amount]) => ({ category, amount }))
  })

  async function addRecord(record: Omit<ExpenseRecord, 'id'>) {
    if (isDemoMode()) {
      const newRecord = { id: `x-${Date.now()}`, ...record }
      records.value.unshift(newRecord)
      return newRecord
    }
    return null
  }

  return { records, currentRecords, totalAmount, byCategory, loading, addRecord }
})
