import { inject, onUnmounted, provide, ref, watch, type InjectionKey } from 'vue'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import { usePhotosStore } from '@/stores/photos'
import { useUserTagsStore } from '@/stores/userTags'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { useOnlineLessonsStore } from '@/stores/onlineLessons'
import { useSettingsStore } from '@/stores/settings'
import { useSyncSocket } from '@/composables/useSyncSocket'

type EntityTarget = 'pet' | 'photo' | 'user_tag' | 'weight' | 'expense' | 'event' | 'settings'
type Target = EntityTarget | 'lesson'
const entities: EntityTarget[] = ['pet', 'photo', 'user_tag', 'weight', 'expense', 'event', 'settings']
const targets: Target[] = [...entities, 'lesson']
const selectionTargets = targets.filter(target => target !== 'pet' && target !== 'settings')
const accountSyncKey: InjectionKey<ReturnType<typeof provideAccountSync>> = Symbol('account-sync')

/** One connection for the application; pages consume the same stores and status. */
export function provideAccountSync() {
  const auth = useAuthStore()
  const pets = usePetStore()
  const photos = usePhotosStore()
  const tags = useUserTagsStore()
  const weights = useWeightStore()
  const expenses = useExpensesStore()
  const events = useEventsStore()
  const lessons = useOnlineLessonsStore()
  const settings = useSettingsStore()
  const socket = useSyncSocket()
  const syncing = ref(false)
  const error = ref<string | null>(null)
  const lastSyncTime = ref<string | null>(null)
  const pending = new Set<Target>()
  let generation = 0
  let disposed = false
  let timer: ReturnType<typeof setTimeout> | undefined
  let running: Promise<boolean> | undefined

  function isRealSession() {
    return !disposed && auth.isReal && !!auth.user?.id && !!auth.token &&
      auth.token === localStorage.getItem('access_token')
  }

  async function load(target: Target) {
    if (target === 'settings') {
      if (!await settings.synchronize()) throw new Error(settings.error || '设置同步失败，请稍后重试')
      return
    }
    if (target === 'pet') {
      const refreshed = await pets.refreshPets()
      if (!refreshed || pets.error) throw new Error(pets.error || '宠物档案同步失败，请稍后重试')
      return
    }
    if (target === 'photo') return photos.fetchPhotos()
    if (target === 'user_tag') return tags.fetchAll(true)
    if (target === 'lesson') return lessons.fetchAll({ throwOnError: true })
    const store = target === 'weight' ? weights : target === 'expense' ? expenses : events
    await store.fetchRecords()
    if (store.error.value) throw new Error(store.error.value)
  }

  async function drain(revision: number): Promise<boolean> {
    syncing.value = true
    error.value = null
    const current = () => revision === generation && isRealSession()
    try {
      // A notification received during a fetch queues one trailing refresh.
      while (current() && pending.size) {
        const batch = [...pending]
        pending.clear()
        const results = await Promise.allSettled(batch.map(load))
        if (!current()) return false
        const failure = results.find(result => result.status === 'rejected')
        if (failure?.status === 'rejected') throw failure.reason
      }
      if (!current()) return false
      lastSyncTime.value = new Date().toISOString()
      return true
    } catch (cause) {
      if (current()) error.value = cause instanceof Error ? cause.message : '同步失败，请稍后重试'
      return false
    } finally {
      if (current()) {
        syncing.value = false
        running = undefined
      }
    }
  }

  function refresh(requested: Target[] = targets): Promise<boolean> {
    if (!isRealSession()) return Promise.resolve(false)
    for (const target of requested) pending.add(target)
    clearTimeout(timer)
    timer = undefined
    if (!running && pending.size === 0) return Promise.resolve(true)
    if (!running) running = drain(generation)
    return running
  }

  watch(socket.lastMessage, message => {
    if (!isRealSession() || message?.type !== 'sync_change') return
    const target = message.entity_type as EntityTarget
    if (!entities.includes(target)) return
    pending.add(target)
    if (target === 'weight' || target === 'expense' || target === 'event') pending.add('photo')
    if (target === 'photo' || target === 'event') pending.add('lesson')
    clearTimeout(timer)
    timer = setTimeout(() => { void refresh([]) }, 250)
  })

  watch(socket.isConnected, connected => {
    if (connected) void refresh()
  })

  watch([() => auth.token, () => auth.user?.id, () => auth.isReal], () => {
    generation++
    clearTimeout(timer)
    timer = undefined
    pending.clear()
    running = undefined
    syncing.value = false
    error.value = null
    lastSyncTime.value = null
    socket.disconnect()
    if (isRealSession()) socket.connect()
  }, { immediate: true })

  watch(() => pets.activePetId, () => {
    // Catalog reconciliation may change the selection; do not reload that catalog again.
    if (isRealSession()) void refresh(selectionTargets)
  })

  onUnmounted(() => {
    disposed = true
    generation++
    clearTimeout(timer)
    pending.clear()
    socket.disconnect()
  })

  const state = { ...socket, syncing, error, lastSyncTime, refresh }
  provide(accountSyncKey, state)
  return state
}

export function useAccountSync() {
  return inject(accountSyncKey, null)
}
