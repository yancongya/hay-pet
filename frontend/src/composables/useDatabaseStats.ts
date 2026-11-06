import { computed, onMounted, onScopeDispose, ref, watch } from 'vue'
import client from '@/api/client'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import { useAccountSync } from '@/composables/useAccountSync'

export interface DataCategory {
  key: string
  name: string
  count: number | null
  sizeBytes: number | null
  percentage: number | null
  color: string
  icon: string
}

interface StorageStats {
  schema_version?: number
  record_count?: number | null
  total_bytes?: number | null
  structured_bytes?: number | null
  account_structured_bytes?: number | null
  media_bytes?: number | null
  media_file_count?: number | null
  unassigned_media_bytes?: number | null
  pending_upload_bytes?: number | null
  measurement_complete?: boolean
  warnings?: string[]
}

interface PetStorageStats extends StorageStats {
  pet_id: string
  categories?: Record<string, { count?: number | null; bytes?: number | null }>
}

interface AccountStorageStats extends StorageStats {
  user_id: string
  pet_count?: number | null
}

export interface StorageWarning {
  scope: 'pet' | 'account' | 'browser'
  code: string
}

export type StorageMeasurementStatus = 'complete' | 'partial' | 'unverified' | 'unavailable'

const categoryMeta: Record<string, Pick<DataCategory, 'name' | 'color' | 'icon'>> = {
  weights: { name: '体重记录', color: '#10b981', icon: '⚖️' },
  expenses: { name: '花费记录', color: '#8b5cf6', icon: '💰' },
  events: { name: '事件记录', color: '#3b82f6', icon: '📋' },
  media: { name: '照片/视频/音频', color: '#f59e0b', icon: '📷' },
  profile: { name: '宠物档案', color: '#ff8c42', icon: '🐾' },
}

function localStorageSize(): number | null {
  try {
    let total = 0
    for (let index = 0; index < localStorage.length; index += 1) {
      const key = localStorage.key(index)
      const value = key !== null ? localStorage.getItem(key) : null
      if (key !== null && value !== null) total += new Blob([key, value]).size
    }
    return total
  } catch {
    return null
  }
}

function storedToken(): string | null {
  try { return localStorage.getItem('access_token') } catch { return null }
}

function measuredNumber(value: unknown): number | null {
  return typeof value === 'number' && Number.isFinite(value) && value >= 0 ? value : null
}

function measurementComplete(stats: StorageStats | null): boolean {
  return !!stats && (stats.schema_version ?? 0) >= 2 && stats.measurement_complete === true &&
    !stats.warnings?.length && measuredNumber(stats.total_bytes) !== null
}

function measurementStatus(stats: StorageStats | null): StorageMeasurementStatus {
  if (!stats) return 'unavailable'
  if ((stats.schema_version ?? 0) < 2) return 'unverified'
  return measurementComplete(stats) ? 'complete' : 'partial'
}

export function useDatabaseStats() {
  const auth = useAuthStore()
  const petStore = usePetStore()
  const accountSync = useAccountSync()
  const petStats = ref<PetStorageStats | null>(null)
  const accountStats = ref<AccountStorageStats | null>(null)
  const browserOriginLocalStorageBytes = ref<number | null>(null)
  const loading = ref(false)
  const petError = ref(false)
  const accountError = ref(false)
  const error = computed(() => accountError.value ? 'account_unavailable' : petError.value ? 'pet_unavailable' : null)
  const hasPet = computed(() => !!petStore.activePetId)
  let generation = 0
  let disposed = false
  let controller: AbortController | undefined

  function isRealSession() {
    return !disposed && auth.isReal && !!auth.user?.id && !!auth.token &&
      auth.token !== 'demo-token' && !auth.token.startsWith('dev-mock-') && auth.token === storedToken()
  }

  const canRefresh = computed(isRealSession)

  function invalidate() {
    generation++
    controller?.abort()
    controller = undefined
    petStats.value = null
    accountStats.value = null
    petError.value = false
    accountError.value = false
    loading.value = false
  }

  async function load() {
    if (disposed) return false
    invalidate()
    browserOriginLocalStorageBytes.value = localStorageSize()
    if (!isRealSession()) return false
    const revision = generation
    const token = auth.token
    const userId = auth.user!.id
    const session = auth.accountSession
    const petId = petStore.activePetId
    controller = new AbortController()
    // Bind queued requests to the captured session before Axios adds authorization.
    const config = {
      _sessionBound: true, _sessionToken: token, signal: controller.signal,
      headers: { 'Cache-Control': 'no-cache' },
    } as Parameters<typeof client.get>[1]
    const current = () => revision === generation && isRealSession() &&
      auth.token === token && auth.user?.id === userId && auth.accountSession === session &&
      petStore.activePetId === petId
    loading.value = true

    const accountRequest = async () => {
      try {
        const account = await client.get<unknown, AccountStorageStats>('/storage/me', config)
        if (!current()) return
        if (account?.user_id !== userId) throw new Error('Account response identity mismatch')
        accountStats.value = account
      } catch {
        if (current()) accountError.value = true
      }
    }
    const petRequest = async () => {
      if (!petId) return
      try {
        const pet = await client.get<unknown, PetStorageStats>(`/storage/pets/${encodeURIComponent(petId)}`, config)
        if (!current()) return
        if (pet?.pet_id !== petId) throw new Error('Pet response identity mismatch')
        petStats.value = pet
      } catch {
        if (current()) petError.value = true
      }
    }
    await Promise.all([accountRequest(), petRequest()])
    if (!current()) {
      // Also discard data if storage changed before the auth store observed it.
      if (!disposed && revision === generation) invalidate()
      return false
    }
    loading.value = false
    controller = undefined
    return !error.value
  }

  const context = [() => auth.accountSession, () => auth.token, () => auth.user?.id,
    () => auth.isReal, () => petStore.activePetId]
  watch(context, invalidate, { flush: 'sync' })
  watch([...context, () => accountSync?.lastSyncTime.value], () => { void load() })

  function storageChanged(event: StorageEvent) {
    if (event.key === null || event.key === 'access_token') void load()
    else browserOriginLocalStorageBytes.value = localStorageSize()
  }
  function refreshOnFocus() { void load() }
  onMounted(() => {
    void load()
    window.addEventListener('focus', refreshOnFocus)
    window.addEventListener('storage', storageChanged)
  })
  onScopeDispose(() => {
    disposed = true
    invalidate()
    window.removeEventListener('focus', refreshOnFocus)
    window.removeEventListener('storage', storageChanged)
  })

  const petMeasurementComplete = computed(() => measurementComplete(petStats.value))
  const accountMeasurementComplete = computed(() => measurementComplete(accountStats.value))
  const petMeasurementStatus = computed(() => measurementStatus(petStats.value))
  const accountMeasurementStatus = computed(() => measurementStatus(accountStats.value))

  const categories = computed<DataCategory[]>(() => {
    const entries = Object.entries(petStats.value?.categories ?? {})
      .map(([key, value]) => ({
        key,
        ...(categoryMeta[key] ?? { name: '其他数据', color: '#94a3b8', icon: '📦' }),
        count: measuredNumber(value?.count),
        sizeBytes: measuredNumber(value?.bytes),
        percentage: null as number | null,
      }))
    const total = entries.reduce((sum, item) => sum + (item.sizeBytes ?? 0), 0)
    if (petMeasurementComplete.value && entries.every(item => item.sizeBytes !== null)) {
      entries.forEach(item => { item.percentage = total ? Math.round(item.sizeBytes! / total * 100) : 0 })
    }
    return entries.sort((a, b) => (b.sizeBytes ?? 0) - (a.sizeBytes ?? 0))
  })

  const warnings = computed<StorageWarning[]>(() => {
    const result: StorageWarning[] = []
    for (const [scope, stats, failed] of [
      ['pet', petStats.value, petError.value], ['account', accountStats.value, accountError.value],
    ] as const) {
      if (failed) result.push({ scope, code: 'unavailable' })
      if (!stats) continue
      const codes = Array.isArray(stats.warnings) ? stats.warnings.filter(code => typeof code === 'string') : []
      if (!measurementComplete(stats)) codes.push((stats.schema_version ?? 0) < 2 ? 'unverified' : 'partial')
      for (const code of new Set(codes)) result.push({ scope, code })
    }
    if (browserOriginLocalStorageBytes.value === null) result.push({ scope: 'browser', code: 'unavailable' })
    return result
  })

  const totalSizeBytes = computed(() => measuredNumber(petStats.value?.total_bytes))
  const totalSizeKB = computed(() => totalSizeBytes.value === null ? null : (totalSizeBytes.value / 1024).toFixed(1))
  const totalSizeMB = computed(() => totalSizeBytes.value === null ? null : (totalSizeBytes.value / 1024 / 1024).toFixed(2))
  const recordCount = computed(() => measuredNumber(petStats.value?.record_count))
  const mediaFileCount = computed(() => measuredNumber(petStats.value?.media_file_count))
  const globalStats = computed(() => ({
    petCount: measuredNumber(accountStats.value?.pet_count),
    recordCount: measuredNumber(accountStats.value?.record_count),
    serverTotalBytes: measuredNumber(accountStats.value?.total_bytes),
    structuredBytes: measuredNumber(accountStats.value?.structured_bytes),
    accountStructuredBytes: measuredNumber(accountStats.value?.account_structured_bytes),
    mediaBytes: measuredNumber(accountStats.value?.media_bytes),
    mediaFileCount: measuredNumber(accountStats.value?.media_file_count),
    unassignedMediaBytes: measuredNumber(accountStats.value?.unassigned_media_bytes),
    pendingUploadBytes: measuredNumber(accountStats.value?.pending_upload_bytes),
    browserOriginLocalStorageBytes: browserOriginLocalStorageBytes.value,
  }))

  return {
    categories,
    totalSizeBytes,
    totalSizeKB,
    totalSizeMB,
    recordCount,
    mediaFileCount,
    globalStats,
    petMeasurementComplete,
    accountMeasurementComplete,
    petMeasurementStatus,
    accountMeasurementStatus,
    warnings,
    hasPet,
    canRefresh,
    loading,
    error,
    reload: load,
  }
}
