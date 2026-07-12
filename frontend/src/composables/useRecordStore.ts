import { ref, computed, type Ref } from 'vue'
import { usePetStore } from '@/stores/pet'

/**
 * 通用记录 Store Composable
 *
 * 按 type 共享 runtimeRecords（单例模式）
 * 演示模式下 mock 数据 + 运行时记录合并展示
 */
export interface BaseRecord {
  id: string
  pet_id: string
  date: string
  notes?: string
  images?: string[]
  created_at?: string
  updated_at?: string
}

export interface RecordStoreConfig<T extends BaseRecord> {
  type: string
  mockData: Record<string, T[]>
  idPrefix: string
  api?: {
    list: (petId: string) => Promise<T[]>
    create: (data: any) => Promise<T>
    delete: (id: string) => Promise<void>
  }
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

// 按 type 共享 runtimeRecords，确保所有调用者看到同一份数据
const runtimeStore = new Map<string, Ref<any[]>>()

function getRuntimeRecords<T>(type: string): Ref<T[]> {
  if (!runtimeStore.has(type)) {
    runtimeStore.set(type, ref<T[]>([]) as any)
  }
  return runtimeStore.get(type) as Ref<T[]>
}

export function useRecordStore<T extends BaseRecord>(config: RecordStoreConfig<T>) {
  const runtimeRecords = getRuntimeRecords<T>(config.type)
  const loading = ref(false)
  const error = ref<string | null>(null)

  const petStore = usePetStore()

  const currentRecords = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []

    // 只在 demo 模式下合并 mock 数据
    const mockList = isDemoMode()
      ? (config.mockData[petId] || []).map(r => ({ ...r, pet_id: petId }))
      : []
    const runtimeList = runtimeRecords.value.filter((r: any) => r.pet_id === petId)

    const map = new Map<string, T>()
    for (const r of mockList) {
      map.set(r.id, r)
    }
    for (const r of runtimeList) {
      map.set(r.id, r)
    }
    return Array.from(map.values())
  })

  const sortedRecords = computed(() => {
    return [...currentRecords.value].sort((a, b) => b.date.localeCompare(a.date))
  })

  const count = computed(() => currentRecords.value.length)

  function getById(id: string): T | undefined {
    return currentRecords.value.find(r => r.id === id)
  }

  const latest = computed(() => sortedRecords.value[0] || null)

  async function addRecord(record: Omit<T, 'id' | 'pet_id' | 'created_at'>): Promise<T | null> {
    const petId = petStore.activePetId
    if (!petId) return null

    if (isDemoMode()) {
      const newRecord = {
        ...record,
        id: `${config.idPrefix}-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
        pet_id: petId,
        created_at: new Date().toISOString(),
      } as T
      runtimeRecords.value.unshift(newRecord)
      return newRecord
    }

    if (!config.api) return null

    loading.value = true
    try {
      const data = await config.api.create({ ...record, pet_id: petId })
      runtimeRecords.value.unshift(data)
      return data
    } catch (err: any) {
      error.value = err.message
      return null
    } finally {
      loading.value = false
    }
  }

  async function updateRecord(id: string, data: Partial<T>): Promise<T | null> {
    const index = runtimeRecords.value.findIndex((r: any) => r.id === id)
    if (index !== -1) {
      runtimeRecords.value[index] = { ...runtimeRecords.value[index], ...data, updated_at: new Date().toISOString() }
      return runtimeRecords.value[index]
    }

    const petId = petStore.activePetId
    const mockRecord = petId
      ? (config.mockData[petId] || []).find((record: T) => record.id === id)
      : undefined
    if (mockRecord) {
      const updated = { ...mockRecord, ...data, pet_id: petId, updated_at: new Date().toISOString() } as T
      runtimeRecords.value.unshift(updated)
      return updated
    }

    if (isDemoMode()) return null

    loading.value = true
    try {
      return null
    } catch (err: any) {
      error.value = err.message
      return null
    } finally {
      loading.value = false
    }
  }

  async function deleteRecord(id: string): Promise<boolean> {
    // 先从本地删除
    const beforeCount = runtimeRecords.value.length
    runtimeRecords.value = runtimeRecords.value.filter((r: any) => r.id !== id) as any
    if (runtimeRecords.value.length < beforeCount) {
      // 如果是真实模式，也调用 API 删除
      if (!isDemoMode() && config.api) {
        try {
          await config.api.delete(id)
        } catch (err: any) {
          error.value = err.message
        }
      }
      return true
    }
    return false
  }

  async function fetchRecords(): Promise<void> {
    if (isDemoMode()) return
    if (!config.api) return

    const petId = petStore.activePetId
    if (!petId) return

    loading.value = true
    try {
      const data = await config.api.list(petId)
      // 替换 runtimeRecords 中该 pet 的记录
      const otherRecords = runtimeRecords.value.filter((r: any) => r.pet_id !== petId)
      runtimeRecords.value = [...otherRecords, ...data] as any
    } catch (err: any) {
      error.value = err.message
    } finally {
      loading.value = false
    }
  }

  return {
    records: runtimeRecords,
    currentRecords,
    sortedRecords,
    latest,
    count,
    loading,
    error,
    getById,
    addRecord,
    updateRecord,
    deleteRecord,
    fetchRecords,
  }
}
