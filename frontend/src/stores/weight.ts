import { computed } from 'vue'
import { useRecordStore } from '@/composables/useRecordStore'
import type { BaseRecord } from '@/composables/useRecordStore'
import { MOCK_WEIGHTS } from '@/mock/data'
import { weightApi } from '@/api/weight'
import { usePetStore } from '@/stores/pet'

export interface WeightRecord extends BaseRecord {
  weight: number
  unit?: 'kg' | 'g' | 'lb'
}

export const useWeightStore = () => {
  const petStore = usePetStore()
  const store = useRecordStore<WeightRecord>({
    type: 'weight',
    mockData: MOCK_WEIGHTS as any,
    idPrefix: 'w',
    api: {
      list: weightApi.list,
      create: weightApi.create,
      delete: (id: string) => {
        const petId = petStore.activePetId
        if (!petId) return Promise.resolve()
        return weightApi.delete(petId, id)
      },
    },
  })

  // 最新体重
  const latestWeight = computed(() => store.latest.value?.weight ?? null)

  // 体重变化 (与上一次对比)
  const weightChange = computed(() => {
    const records = store.sortedRecords.value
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
    const records = store.currentRecords.value
    if (records.length === 0) return null
    const sum = records.reduce((acc, r) => acc + r.weight, 0)
    return Number((sum / records.length).toFixed(1))
  })

  return {
    ...store,
    latestWeight,
    weightChange,
    averageWeight,
  }
}
