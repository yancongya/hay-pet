import { computed } from 'vue'
import { weightToGrams } from '@/utils/weightUnits'
import { useRecordStore } from '@/composables/useRecordStore'
import type { BaseRecord } from '@/composables/useRecordStore'
import { MOCK_WEIGHTS } from '@/mock/data'
import { weightApi } from '@/api/weight'

export interface WeightRecord extends BaseRecord {
  weight: number
  unit?: 'kg' | 'g' | 'lb'
}

export const useWeightStore = () => {
  const store = useRecordStore<WeightRecord>({
    type: 'weight',
    mockData: MOCK_WEIGHTS as any,
    idPrefix: 'w',
    api: {
      list: weightApi.list,
      create: weightApi.create,
      update: weightApi.update,
      delete: weightApi.delete,
    },
  })

  // Analytics consume grams. Keep source records untouched for edits and sync.
  function inGrams(record: WeightRecord): WeightRecord {
    if (!record.unit || record.unit === 'g') return record
    return { ...record, weight: weightToGrams(record.weight, record.unit), unit: 'g' }
  }
  const currentRecords = computed(() => store.currentRecords.value.map(inGrams))
  const sortedRecords = computed(() => store.sortedRecords.value.map(inGrams))

  // 最新体重
  const latestWeight = computed(() => sortedRecords.value[0]?.weight ?? null)

  // 体重变化 (与上一次对比)
  const weightChange = computed(() => {
    const records = sortedRecords.value
    if (records.length < 2) return null
    const latest = records[0].weight
    const previous = records[1].weight
    return {
      value: latest - previous,
      isUp: latest > previous,
    }
  })

  // 平均体重
  const averageWeight = computed(() => {
    const records = currentRecords.value
    if (records.length === 0) return null
    const sum = records.reduce((acc, r) => acc + r.weight, 0)
    return Number((sum / records.length).toFixed(1))
  })

  return {
    ...store,
    currentRecords,
    sortedRecords,
    latestWeight,
    weightChange,
    averageWeight,
  }
}
