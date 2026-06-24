import { ref, computed } from 'vue'
import { usePetStore } from '@/stores/pet'

/**
 * 通用记录 Store Composable
 * 
 * 体重/花费/事件共用同一套 CRUD 接口，方便后续数据库对接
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
  /** 记录类型标识 */
  type: string
  /** Mock 数据 (演示模式使用) */
  mockData: Record<string, T[]>
  /** 获取 ID 前缀 (用于生成新 ID) */
  idPrefix: string
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

export function useRecordStore<T extends BaseRecord>(config: RecordStoreConfig<T>) {
  const records = ref<T[]>([])
  const loading = ref(false)
  const error = ref<string | null>(null)

  const petStore = usePetStore()

  // 当前宠物的记录
  const currentRecords = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    if (isDemoMode()) {
      return (config.mockData[petId] || []).map(r => ({ ...r, pet_id: petId }))
    }
    return records.value.filter(r => r.pet_id === petId)
  })

  // 按日期排序（最新在前）
  const sortedRecords = computed(() => {
    return [...currentRecords.value].sort((a, b) => b.date.localeCompare(a.date))
  })

  // 记录数量
  const count = computed(() => currentRecords.value.length)

  // 获取记录 by ID
  function getById(id: string): T | undefined {
    return currentRecords.value.find(r => r.id === id)
  }

  // 获取最新记录
  const latest = computed(() => sortedRecords.value[0] || null)

  // 添加记录
  async function addRecord(record: Omit<T, 'id' | 'pet_id' | 'created_at'>): Promise<T | null> {
    const petId = petStore.activePetId
    if (!petId) return null

    const newRecord = {
      ...record,
      id: `${config.idPrefix}-${Date.now()}`,
      pet_id: petId,
      created_at: new Date().toISOString(),
    } as T

    if (isDemoMode()) {
      // 演示模式：直接添加到本地
      records.value.unshift(newRecord)
      return newRecord
    }

    loading.value = true
    try {
      // TODO: 调用 API POST
      records.value.unshift(newRecord)
      return newRecord
    } catch (err: any) {
      error.value = err.message
      return null
    } finally {
      loading.value = false
    }
  }

  // 更新记录
  async function updateRecord(id: string, data: Partial<T>): Promise<T | null> {
    if (isDemoMode()) {
      const index = records.value.findIndex(r => r.id === id)
      if (index !== -1) {
        records.value[index] = { ...records.value[index], ...data, updated_at: new Date().toISOString() }
        return records.value[index]
      }
      return null
    }

    loading.value = true
    try {
      // TODO: 调用 API PUT
      const index = records.value.findIndex(r => r.id === id)
      if (index !== -1) {
        records.value[index] = { ...records.value[index], ...data, updated_at: new Date().toISOString() }
        return records.value[index]
      }
      return null
    } catch (err: any) {
      error.value = err.message
      return null
    } finally {
      loading.value = false
    }
  }

  // 删除记录
  async function deleteRecord(id: string): Promise<boolean> {
    if (isDemoMode()) {
      records.value = records.value.filter(r => r.id !== id)
      return true
    }

    loading.value = true
    try {
      // TODO: 调用 API DELETE
      records.value = records.value.filter(r => r.id !== id)
      return true
    } catch (err: any) {
      error.value = err.message
      return false
    } finally {
      loading.value = false
    }
  }

  // 刷新记录 (从 API 获取)
  async function fetchRecords(): Promise<void> {
    if (isDemoMode()) return

    loading.value = true
    try {
      // TODO: 调用 API GET
    } catch (err: any) {
      error.value = err.message
    } finally {
      loading.value = false
    }
  }

  return {
    records,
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
