import { computed } from 'vue'
import { usePetStore } from '@/stores/pet'
import { acquisitionExpense } from '@/utils/acquisitionExpense'
import { useRecordStore } from '@/composables/useRecordStore'
import type { BaseRecord } from '@/composables/useRecordStore'
import { MOCK_EXPENSES } from '@/mock/data'
import { expensesApi } from '@/api/expenses'

export interface ExpenseRecord extends BaseRecord {
  category: string
  amount: number
  description?: string
}

export const useExpensesStore = () => {
  const petStore = usePetStore()
  const store = useRecordStore<ExpenseRecord>({
    type: 'expense',
    mockData: MOCK_EXPENSES as any,
    idPrefix: 'x',
    api: {
      list: expensesApi.list,
      create: expensesApi.create,
      update: expensesApi.update,
      delete: expensesApi.delete,
    },
  })

  // 总花费
  const totalAmount = computed(() => {
    return store.currentRecords.value.reduce((sum, r) => sum + r.amount, 0) + (acquisitionExpense(petStore.currentPet) ?? 0)
  })

  // 按分类汇总
  const byCategory = computed(() => {
    const map: Record<string, number> = {}
    store.currentRecords.value.forEach(r => {
      map[r.category] = (map[r.category] || 0) + r.amount
    })
    return Object.entries(map)
      .map(([category, amount]) => ({ category, amount }))
      .sort((a, b) => b.amount - a.amount)
  })

  // 平均花费
  const averageAmount = computed(() => {
    if (store.count.value === 0) return 0
    return Math.round(store.currentRecords.value.reduce((sum, r) => sum + r.amount, 0) / store.count.value)
  })

  return {
    ...store,
    totalAmount,
    byCategory,
    averageAmount,
  }
}
