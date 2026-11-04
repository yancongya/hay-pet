import { ref, computed, onScopeDispose, watch, type Ref } from 'vue'
import { defineStore, getActivePinia } from 'pinia'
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
    update: (petId: string, id: string, data: Partial<Omit<T, 'id' | 'pet_id' | 'created_at' | 'updated_at'>>) => Promise<T>
    delete: (petId: string, id: string) => Promise<void>
  }
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

interface RecordRuntime<T = BaseRecord> {
  records: Ref<T[]>
  loading: Ref<boolean>
  error: Ref<string | null>
  sequence: number
  latestRequest: number
  latestFetch: Map<string, number>
  latestMutation: Map<string, number>
  mutations: Map<string, number>
}

const useRecordRuntimeStore = defineStore('recordRuntime', () => {
  const pinia = getActivePinia()!
  const runtimes = new Map<string, RecordRuntime>()
  let generation = 0
  // Observe auth without initializing it; records also work before authentication.
  const authState = () => pinia.state.value.auth
  const currentToken = (): string | null => authState()
    ? authState()!.token ?? null
    : localStorage.getItem('access_token')
  let sessionToken = currentToken()

  function clear() {
    generation++
    for (const runtime of runtimes.values()) {
      runtime.records.value = []
      runtime.loading.value = false
      runtime.error.value = null
      runtime.latestRequest = ++runtime.sequence
      runtime.latestFetch.clear()
      runtime.latestMutation.clear()
      runtime.mutations.clear()
    }
  }

  function syncSession() {
    const token = currentToken()
    if (sessionToken !== token) {
      sessionToken = token
      clear()
    }
  }

  watch([() => authState()?.user?.id, () => authState()?.token, () => authState()?.authMode], () => {
    sessionToken = currentToken()
    clear()
  }, { flush: 'sync' })
  onScopeDispose(clear)

  function captureSession() {
    syncSession()
    const requestGeneration = generation
    const token = sessionToken
    const userId = authState()?.user?.id
    return () => {
      syncSession()
      return requestGeneration === generation && userId === authState()?.user?.id &&
        token === sessionToken && token === localStorage.getItem('access_token')
    }
  }

  function getRuntime<T>(type: string): RecordRuntime<T> {
    syncSession()
    if (!runtimes.has(type)) {
      runtimes.set(type, {
        records: ref<BaseRecord[]>([]), loading: ref(false), error: ref<string | null>(null),
        sequence: 0, latestRequest: 0,
        latestFetch: new Map(), latestMutation: new Map(), mutations: new Map(),
      })
    }
    return runtimes.get(type) as RecordRuntime<T>
  }

  return { getRuntime, captureSession, syncSession }
})

function compareStringsDesc(a: string, b: string): number {
  return a === b ? 0 : a > b ? -1 : 1
}

export function useRecordStore<T extends BaseRecord>(config: RecordStoreConfig<T>) {
  const session = useRecordRuntimeStore()
  const runtime = session.getRuntime<T>(config.type)
  const { records: runtimeRecords, loading, error } = runtime

  const petStore = usePetStore()

  const currentRecords = computed(() => {
    session.syncSession()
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
    // Keep the API's ISO timestamp precision and use locale-independent ID order.
    return [...currentRecords.value].sort((a, b) =>
      compareStringsDesc(a.date, b.date) ||
      compareStringsDesc(a.created_at ?? '', b.created_at ?? '') ||
      compareStringsDesc(a.id, b.id),
    )
  })

  const count = computed(() => currentRecords.value.length)

  function getById(id: string): T | undefined {
    return currentRecords.value.find(r => r.id === id)
  }

  function cacheRecord(record: T): void {
    const index = runtimeRecords.value.findIndex(r => r.id === record.id && r.pet_id === record.pet_id)
    if (index === -1) {
      runtimeRecords.value.unshift(record)
    } else {
      runtimeRecords.value[index] = record
    }
  }

  const latest = computed(() => sortedRecords.value[0] || null)

  function beginRequest() {
    const isCurrent = session.captureSession()
    if (!isCurrent()) return null
    const sequence = ++runtime.sequence
    runtime.latestRequest = sequence
    loading.value = true
    error.value = null
    return { sequence, isCurrent, isLatest: () => isCurrent() && runtime.latestRequest === sequence }
  }

  function markMutation(petId: string) {
    runtime.mutations.set(petId, (runtime.mutations.get(petId) ?? 0) + 1)
  }

  async function addRecord(record: Omit<T, 'id' | 'pet_id' | 'created_at'>): Promise<T | null> {
    session.syncSession()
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

    const request = beginRequest()
    if (!request) return null
    try {
      const data = await config.api.create({ ...record, pet_id: petId })
      if (!request.isCurrent()) return null
      if (data.pet_id !== petId) throw new Error('记录响应与目标宠物不匹配')
      markMutation(petId)
      cacheRecord(data)
      return data
    } catch (err: any) {
      if (request.isLatest()) error.value = err.message
      return null
    } finally {
      if (request.isLatest()) loading.value = false
    }
  }

  async function updateRecord(id: string, data: Partial<T>): Promise<T | null> {
    session.syncSession()
    const petId = petStore.activePetId
    if (!petId) return null
    error.value = null
    const { id: _id, pet_id: _petId, created_at: _createdAt, updated_at: _updatedAt, ...changes } = data

    if (isDemoMode()) {
      const existing = runtimeRecords.value.find(r => r.id === id && r.pet_id === petId)
        ?? (config.mockData[petId] || []).find(r => r.id === id)
      if (!existing) return null
      const updated = { ...existing, ...changes, id, pet_id: petId, updated_at: new Date().toISOString() }
      cacheRecord(updated)
      return updated
    }

    if (!config.api) return null

    const request = beginRequest()
    if (!request) return null
    const key = `${petId}:${id}`
    runtime.latestMutation.set(key, request.sequence)
    const canApply = () => request.isCurrent() && runtime.latestMutation.get(key) === request.sequence
    try {
      const updated = await config.api.update(petId, id, changes)
      if (!canApply()) return null
      if (updated.id !== id || updated.pet_id !== petId) {
        throw new Error('记录更新响应与目标宠物或记录不匹配')
      }
      // The active pet and cache positions may have changed while awaiting the API.
      markMutation(petId)
      cacheRecord(updated)
      return updated
    } catch (err: any) {
      if (canApply() && request.isLatest()) error.value = err?.message || '更新记录失败'
      return null
    } finally {
      if (request.isLatest()) loading.value = false
    }
  }

  async function deleteRecord(id: string): Promise<boolean> {
    session.syncSession()
    const petId = petStore.activePetId
    if (!petId) return false
    error.value = null
    const matches = (record: T) => record.id === id && record.pet_id === petId

    if (isDemoMode()) {
      const exists = runtimeRecords.value.some(matches)
      runtimeRecords.value = runtimeRecords.value.filter(record => !matches(record))
      return exists
    }

    if (!config.api) return false

    const request = beginRequest()
    if (!request) return false
    const key = `${petId}:${id}`
    runtime.latestMutation.set(key, request.sequence)
    const canApply = () => request.isCurrent() && runtime.latestMutation.get(key) === request.sequence
    try {
      await config.api.delete(petId, id)
      if (!canApply()) return false
      markMutation(petId)
      runtimeRecords.value = runtimeRecords.value.filter(record => !matches(record))
      return true
    } catch (err: any) {
      if (canApply() && request.isLatest()) error.value = err?.message || '删除记录失败'
      return false
    } finally {
      if (request.isLatest()) loading.value = false
    }
  }

  async function fetchRecords(): Promise<void> {
    session.syncSession()
    if (isDemoMode()) return
    if (!config.api) return

    const petId = petStore.activePetId
    if (!petId) return

    const request = beginRequest()
    if (!request) return
    runtime.latestFetch.set(petId, request.sequence)
    const mutations = runtime.mutations.get(petId) ?? 0
    const canApply = () => request.isCurrent() && runtime.latestFetch.get(petId) === request.sequence &&
      mutations === (runtime.mutations.get(petId) ?? 0)
    try {
      const data = await config.api.list(petId)
      if (!canApply()) return
      if (data.some(record => record.pet_id !== petId)) throw new Error('记录响应与目标宠物不匹配')
      // 替换 runtimeRecords 中该 pet 的记录
      const otherRecords = runtimeRecords.value.filter((r: any) => r.pet_id !== petId)
      runtimeRecords.value = [...otherRecords, ...data] as any
    } catch (err: any) {
      if (canApply() && request.isLatest()) error.value = err.message
    } finally {
      if (request.isLatest()) loading.value = false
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
