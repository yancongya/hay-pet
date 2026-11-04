import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { effectScope } from 'vue'
import { useRecordStore, type BaseRecord } from '@/composables/useRecordStore'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'

vi.mock('@/api/auth', () => ({ authApi: { getMe: vi.fn(), login: vi.fn(), register: vi.fn() } }))

const api = { list: vi.fn(), create: vi.fn(), update: vi.fn(), delete: vi.fn() }

function record(overrides: Partial<BaseRecord> = {}): BaseRecord {
  return { id: 'record-1', pet_id: 'pet-1', date: '2026-11-03', notes: 'Original', ...overrides }
}

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (reason: unknown) => void
  const promise = new Promise<T>((res, rej) => { resolve = res; reject = rej })
  return { promise, resolve, reject }
}

function signIn(userId = 'user-1', token = 'token-1') {
  const auth = useAuthStore()
  auth.token = token
  auth.user = { id: userId } as any
  auth.authMode = 'real'
  localStorage.setItem('access_token', token)
  return auth
}

function useStore(type = 'session-records') {
  return useRecordStore<BaseRecord>({ type, idPrefix: 'test', mockData: {}, api })
}

describe('record session ownership', () => {
  let pinia: ReturnType<typeof createPinia>

  beforeEach(() => {
    vi.resetAllMocks()
    const storage = new Map<string, string>()
    vi.mocked(localStorage.getItem).mockImplementation(key => storage.get(key) ?? null)
    vi.mocked(localStorage.setItem).mockImplementation((key, value) => { storage.set(key, value) })
    vi.mocked(localStorage.removeItem).mockImplementation(key => { storage.delete(key) })
    vi.mocked(localStorage.clear).mockImplementation(() => { storage.clear() })
    pinia = createPinia()
    setActivePinia(pinia)
    signIn()
    usePetStore().setActivePet('pet-1')
  })

  afterEach(() => disposePinia(pinia))

  it.each(['logout', 'switch', 'relogin', 'same-token-relogin'] as const)('clears every record type immediately on %s', transition => {
    const first = useStore()
    const second = useStore('other-records')
    first.records.value = [record()]
    second.records.value = [record()]
    first.error.value = second.error.value = 'Old error'
    first.loading.value = second.loading.value = true
    if (transition === 'logout' || transition === 'same-token-relogin') useAuthStore().logout()
    if (transition !== 'logout') signIn(transition === 'switch' ? 'user-2' : 'user-1', transition === 'same-token-relogin' ? 'token-1' : 'token-2')
    for (const store of [first, second]) {
      expect(store.records.value).toEqual([])
      expect(store.currentRecords.value).toEqual([])
      expect(store.error.value).toBeNull()
      expect(store.loading.value).toBe(false)
    }
  })

  it('shares state within one Pinia but never across independent Pinia instances', () => {
    const first = useStore()
    const second = useStore()
    first.records.value = [record()]
    first.loading.value = true
    first.error.value = 'Shared error'
    expect(second.records.value).toEqual([record()])
    expect(second.loading.value).toBe(true)
    expect(second.error.value).toBe('Shared error')
    const otherPinia = createPinia()
    try {
      setActivePinia(otherPinia)
      expect(useStore().records.value).toEqual([])
    } finally {
      disposePinia(otherPinia)
      setActivePinia(pinia)
    }
  })

  it('keeps session invalidation alive after a consuming component scope stops', () => {
    const scope = effectScope()
    const store = scope.run(() => useStore())!
    store.records.value = [record()]
    scope.stop()
    signIn('user-2', 'token-2')
    expect(store.records.value).toEqual([])
  })

  describe.each(['fetch', 'create', 'update', 'delete'] as const)('%s', action => {
    function start(store: ReturnType<typeof useStore>, pending: ReturnType<typeof deferred<any>>) {
      api.list.mockReturnValueOnce(pending.promise)
      api.create.mockReturnValueOnce(pending.promise)
      api.update.mockReturnValueOnce(pending.promise)
      api.delete.mockReturnValueOnce(pending.promise)
      return action === 'fetch' ? store.fetchRecords()
        : action === 'create' ? store.addRecord({ date: '2026-11-03', notes: 'Saved' })
          : action === 'update' ? store.updateRecord('record-1', { notes: 'Saved' })
            : store.deleteRecord('record-1')
    }

    it.each(['logout', 'switch', 'relogin', 'same-token-relogin'] as const)('ignores successful replies after %s', async transition => {
      const store = useStore()
      store.records.value = [record()]
      const pending = deferred<any>()
      const request = start(store, pending)
      if (transition === 'logout' || transition === 'same-token-relogin') useAuthStore().logout()
      if (transition !== 'logout') signIn(transition === 'switch' ? 'user-2' : 'user-1', transition === 'same-token-relogin' ? 'token-1' : 'token-2')
      const replacement = transition === 'logout' ? [] : [record({ notes: 'New session' })]
      store.records.value = replacement
      store.error.value = 'New session error'
      pending.resolve(action === 'fetch' ? [record({ notes: 'Stale' })] : record({ notes: 'Stale' }))
      const result = await request
      expect(result).toBe(action === 'fetch' ? undefined : action === 'delete' ? false : null)
      expect(store.records.value).toEqual(replacement)
      expect(store.error.value).toBe('New session error')
      expect(store.loading.value).toBe(false)
    })

    it('does not let an old failure replace the new session loading or error', async () => {
      const store = useStore()
      const pending = deferred<any>()
      const request = start(store, pending)
      signIn('user-2', 'token-2')
      usePetStore().setActivePet('pet-1')
      const current = deferred<BaseRecord[]>()
      api.list.mockReset().mockReturnValueOnce(current.promise)
      const load = store.fetchRecords()
      pending.reject(new Error('Old failure'))
      await request
      expect(store.error.value).toBeNull()
      expect(store.loading.value).toBe(true)
      expect(store.records.value).toEqual([])
      current.resolve([record({ notes: 'Current' })])
      await load
      expect(store.loading.value).toBe(false)
      expect(store.records.value).toEqual([record({ notes: 'Current' })])
    })

    it('ignores results when the actual HTTP token was replaced independently', async () => {
      const store = useStore()
      const pending = deferred<any>()
      const request = start(store, pending)
      localStorage.setItem('access_token', 'external-token')
      pending.resolve(action === 'fetch' ? [record()] : record())
      await request
      expect(store.records.value).toEqual([])
    })
  })

  it('applies only the newest list for the same pet across composable instances', async () => {
    const first = useStore()
    const second = useStore()
    const pending = deferred<BaseRecord[]>()
    api.list.mockReturnValueOnce(pending.promise).mockResolvedValueOnce([record({ notes: 'Newest' })])
    const old = first.fetchRecords()
    await second.fetchRecords()
    pending.resolve([record({ notes: 'Old' })])
    await old
    expect(first.records.value).toEqual([record({ notes: 'Newest' })])
    expect(first.loading.value).toBe(false)
  })

  it.each(['resolve', 'reject'] as const)('preserves newer loading when an older list will %s', async outcome => {
    const store = useStore()
    const older = deferred<BaseRecord[]>()
    const current = deferred<BaseRecord[]>()
    api.list.mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
    const first = store.fetchRecords()
    const second = store.fetchRecords()
    if (outcome === 'resolve') older.resolve([record()])
    else older.reject(new Error('Old failure'))
    await first
    expect(store.records.value).toEqual([])
    expect(store.loading.value).toBe(true)
    expect(store.error.value).toBeNull()
    current.reject(new Error('Current failure'))
    await second
    expect(store.error.value).toBe('Current failure')
    expect(store.loading.value).toBe(false)
  })

  it('retains both pets when a previous pet load finishes after switching pets', async () => {
    const store = useStore()
    const older = deferred<BaseRecord[]>()
    api.list.mockReturnValueOnce(older.promise).mockResolvedValueOnce([record({ pet_id: 'pet-2' })])
    const first = store.fetchRecords()
    usePetStore().setActivePet('pet-2')
    await store.fetchRecords()
    older.resolve([record()])
    await first
    expect(store.records.value).toHaveLength(2)
    expect(store.currentRecords.value).toEqual([record({ pet_id: 'pet-2' })])
    usePetStore().setActivePet('pet-1')
    expect(store.currentRecords.value).toEqual([record()])
  })

  it.each(['create', 'update', 'delete'] as const)('does not let an old list undo acknowledged %s', async action => {
    const store = useStore()
    store.records.value = [record()]
    const older = deferred<BaseRecord[]>()
    api.list.mockReturnValueOnce(older.promise)
    const load = store.fetchRecords()
    api.create.mockResolvedValueOnce(record({ id: 'new', notes: 'Saved' }))
    api.update.mockResolvedValueOnce(record({ notes: 'Saved' }))
    if (action === 'create') await store.addRecord({ date: '2026-11-03', notes: 'Saved' })
    else if (action === 'update') await store.updateRecord('record-1', { notes: 'Saved' })
    else await store.deleteRecord('record-1')
    const saved = [...store.records.value]
    older.resolve([record()])
    await load
    expect(store.records.value).toEqual(saved)
    expect(store.loading.value).toBe(false)
  })

  it('does not invalidate a different pet load when a mutation completes', async () => {
    const store = useStore()
    const pending = deferred<BaseRecord>()
    api.update.mockReturnValueOnce(pending.promise)
    const mutation = store.updateRecord('record-1', { notes: 'Saved' })
    usePetStore().setActivePet('pet-2')
    const current = deferred<BaseRecord[]>()
    api.list.mockReturnValueOnce(current.promise)
    const load = store.fetchRecords()
    pending.resolve(record({ notes: 'Saved' }))
    await mutation
    expect(store.loading.value).toBe(true)
    current.resolve([record({ pet_id: 'pet-2' })])
    await load
    expect(store.records.value).toEqual([record({ notes: 'Saved' }), record({ pet_id: 'pet-2' })])
  })

  it('suppresses an older update after a newer update to the same record', async () => {
    const store = useStore()
    const pending = deferred<BaseRecord>()
    api.update.mockReturnValueOnce(pending.promise).mockResolvedValueOnce(record({ notes: 'Newest' }))
    const first = store.updateRecord('record-1', { notes: 'Old' })
    await useStore().updateRecord('record-1', { notes: 'Newest' })
    pending.resolve(record({ notes: 'Old' }))
    expect(await first).toBeNull()
    expect(store.records.value).toEqual([record({ notes: 'Newest' })])
  })

  it('does not resurrect a record from an update superseded by deletion', async () => {
    const store = useStore()
    store.records.value = [record()]
    const pending = deferred<BaseRecord>()
    api.update.mockReturnValueOnce(pending.promise)
    const first = store.updateRecord('record-1', { notes: 'Old' })
    expect(await store.deleteRecord('record-1')).toBe(true)
    pending.resolve(record({ notes: 'Old' }))
    expect(await first).toBeNull()
    expect(store.records.value).toEqual([])
  })

  it('rejects a list for a different pet without replacing cached records', async () => {
    const store = useStore()
    store.records.value = [record()]
    api.list.mockResolvedValueOnce([record({ pet_id: 'pet-2' })])
    await store.fetchRecords()
    expect(store.records.value).toEqual([record()])
    expect(store.error.value).toBeTruthy()
  })
})
