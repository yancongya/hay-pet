import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { flushPromises } from '@vue/test-utils'
import { petsApi, type Pet } from '@/api/pets'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'

const mocks = vi.hoisted(() => ({
  beforeEach: vi.fn(), afterEach: vi.fn(), createRouter: vi.fn(),
  weight: { fetchRecords: vi.fn(), error: { value: null as string | null } },
  expense: { fetchRecords: vi.fn(), error: { value: null as string | null } },
  event: { fetchRecords: vi.fn(), error: { value: null as string | null } },
}))
vi.mock('vue-router', () => ({
  createWebHistory: vi.fn(),
  createRouter: mocks.createRouter.mockImplementation(() => ({ beforeEach: mocks.beforeEach, afterEach: mocks.afterEach })),
}))
vi.mock('@/api/pets', () => ({ petsApi: { list: vi.fn(), create: vi.fn(), update: vi.fn(), delete: vi.fn() } }))
vi.mock('@/api/auth', () => ({ authApi: { getMe: vi.fn(), login: vi.fn(), register: vi.fn() } }))
vi.mock('@/stores/weight', () => ({ useWeightStore: () => mocks.weight }))
vi.mock('@/stores/expenses', () => ({ useExpensesStore: () => mocks.expense }))
vi.mock('@/stores/events', () => ({ useEventsStore: () => mocks.event }))
import './index'

const guard = mocks.beforeEach.mock.calls[0]![0]
const configuredRoutes = mocks.createRouter.mock.calls[0]![0].routes
const recordStores = [mocks.weight, mocks.expense, mocks.event]

function pet(id = 'pet-1'): Pet {
  return { id, name: id, type: 'cat', gender: 'unknown', created_at: '2026-11-03', updated_at: '2026-11-03' }
}

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (cause: unknown) => void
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

function navigate(name = 'Home', standalone = false) {
  const next = vi.fn()
  return { next, done: Promise.resolve(guard({ name, meta: { standalone } }, {}, next)) }
}

describe('router account bootstrap', () => {
  let pinia: ReturnType<typeof createPinia>
  beforeEach(() => {
    vi.clearAllMocks()
    const storage = new Map<string, string>()
    vi.mocked(localStorage.getItem).mockImplementation(key => storage.get(key) ?? null)
    vi.mocked(localStorage.setItem).mockImplementation((key, value) => { storage.set(key, value) })
    vi.mocked(localStorage.removeItem).mockImplementation(key => { storage.delete(key) })
    vi.mocked(localStorage.clear).mockImplementation(() => { storage.clear() })
    vi.mocked(petsApi.list).mockReset().mockResolvedValue([pet()])
    for (const store of recordStores) {
      store.fetchRecords.mockReset().mockResolvedValue(undefined)
      store.error.value = null
    }
    vi.spyOn(console, 'error').mockImplementation(() => {})
    pinia = createPinia()
    setActivePinia(pinia)
    signIn()
  })
  afterEach(() => { disposePinia(pinia); vi.restoreAllMocks() })

  it('loads once per session and only loads records after pets have selected an ID', async () => {
    for (const store of recordStores) store.fetchRecords.mockImplementation(async () => {
      expect(usePetStore().activePetId).toBe('pet-1')
    })
    const first = navigate()
    await first.done
    expect(first.next).toHaveBeenCalledExactlyOnceWith()
    await navigate('Settings').done
    expect(petsApi.list).toHaveBeenCalledTimes(1)
    for (const store of recordStores) expect(store.fetchRecords).toHaveBeenCalledTimes(1)
  })

  it('shares an in-flight bootstrap across navigation attempts', async () => {
    const pending = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise)
    const first = navigate()
    const second = navigate('Settings')
    await flushPromises()
    expect(first.next).not.toHaveBeenCalled()
    expect(second.next).not.toHaveBeenCalled()
    expect(petsApi.list).toHaveBeenCalledTimes(1)
    pending.resolve([pet()])
    await Promise.all([first.done, second.done])
    for (const store of recordStores) expect(store.fetchRecords).toHaveBeenCalledTimes(1)
  })

  it.each(['switch', 'relogin', 'same-token-relogin'] as const)('loads again after %s', async transition => {
    await navigate().done
    if (transition === 'same-token-relogin') useAuthStore().logout()
    signIn(transition === 'switch' ? 'user-2' : 'user-1', transition === 'same-token-relogin' ? 'token-1' : 'token-2')
    vi.mocked(petsApi.list).mockResolvedValueOnce([pet('new')])
    await navigate('Settings').done
    expect(petsApi.list).toHaveBeenCalledTimes(2)
    expect(usePetStore().activePetId).toBe('new')
    for (const store of recordStores) expect(store.fetchRecords).toHaveBeenCalledTimes(2)
  })

  it('resets bootstrap even when logout takes the early protected-route redirect', async () => {
    await navigate().done
    useAuthStore().logout()
    const loggedOut = navigate('Settings')
    await loggedOut.done
    expect(loggedOut.next).toHaveBeenCalledExactlyOnceWith('/login')
    signIn()
    await navigate().done
    expect(petsApi.list).toHaveBeenCalledTimes(2)
  })

  it.each(['resolve', 'reject'] as const)('drops an old pet %s without skipping or clearing the new bootstrap', async outcome => {
    const older = deferred<Pet[]>()
    const current = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
    const first = navigate()
    signIn('user-2', 'token-2')
    const second = navigate('Settings')
    if (outcome === 'resolve') older.resolve([pet('old')])
    else older.reject(new Error('Old failure'))
    await flushPromises()
    expect(petsApi.list).toHaveBeenCalledTimes(2)
    expect(second.next).not.toHaveBeenCalled()
    for (const store of recordStores) expect(store.fetchRecords).not.toHaveBeenCalled()
    current.resolve([pet('new')])
    await Promise.all([first.done, second.done])
    expect(usePetStore().activePetId).toBe('new')
    for (const store of recordStores) expect(store.fetchRecords).toHaveBeenCalledTimes(1)
    expect(console.error).not.toHaveBeenCalled()
    await navigate('Profile').done
    expect(petsApi.list).toHaveBeenCalledTimes(2)
  })

  it('rechecks a session change while loading records even without a second navigation', async () => {
    const pending = deferred<void>()
    mocks.weight.fetchRecords.mockReturnValueOnce(pending.promise)
    const first = navigate()
    await flushPromises()
    signIn('user-2', 'token-2')
    vi.mocked(petsApi.list).mockResolvedValueOnce([pet('new')])
    pending.reject(new Error('Old record failure'))
    await first.done
    expect(petsApi.list).toHaveBeenCalledTimes(2)
    expect(usePetStore().activePetId).toBe('new')
    expect(console.error).not.toHaveBeenCalled()
  })

  it('redirects if logout happens while bootstrap is pending', async () => {
    const pending = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise)
    const navigation = navigate()
    useAuthStore().logout()
    pending.resolve([pet()])
    await navigation.done
    expect(navigation.next).toHaveBeenCalledExactlyOnceWith('/login')
    for (const store of recordStores) expect(store.fetchRecords).not.toHaveBeenCalled()
  })

  it('restarts in-flight initialization after logout and relogin with the same user and token', async () => {
    const pending = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise).mockResolvedValueOnce([pet('new')])
    const navigation = navigate()
    useAuthStore().logout()
    signIn()
    pending.resolve([pet('old')])
    await navigation.done
    expect(petsApi.list).toHaveBeenCalledTimes(2)
    expect(usePetStore().activePetId).toBe('new')
    for (const store of recordStores) expect(store.fetchRecords).toHaveBeenCalledTimes(1)
  })

  it.each(['pending', 'loaded'] as const)('does not proceed with a replaced HTTP token after bootstrap is %s', async stage => {
    const pending = deferred<Pet[]>()
    if (stage === 'pending') vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise)
    const first = navigate()
    if (stage === 'loaded') await first.done
    localStorage.setItem('access_token', 'external-token')
    if (stage === 'pending') {
      pending.resolve([pet()])
      await first.done
      expect(first.next).toHaveBeenCalledExactlyOnceWith(false)
      for (const store of recordStores) expect(store.fetchRecords).not.toHaveBeenCalled()
    } else {
      const nextRoute = navigate('Settings')
      await nextRoute.done
      expect(nextRoute.next).toHaveBeenCalledExactlyOnceWith(false)
    }
    expect(petsApi.list).toHaveBeenCalledTimes(1)
  })

  it.each(['pets', 'records'] as const)('does not mark %s failures as bootstrapped and retries on another route', async source => {
    if (source === 'pets') vi.mocked(petsApi.list).mockRejectedValueOnce(new Error('Pet failure'))
    else mocks.weight.fetchRecords.mockImplementationOnce(async () => { mocks.weight.error.value = 'Record failure' })
    await navigate().done
    for (const store of recordStores) store.error.value = null
    await navigate('Settings').done
    expect(petsApi.list).toHaveBeenCalledTimes(2)
    expect(console.error).toHaveBeenCalledTimes(1)
  })

  it('retries when the current user identity finishes loading during bootstrap', async () => {
    useAuthStore().user = null
    const pending = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise)
    const navigation = navigate()
    useAuthStore().user = { id: 'user-1' } as any
    pending.resolve([pet()])
    await navigation.done
    expect(petsApi.list).toHaveBeenCalledTimes(2)
    expect(usePetStore().activePetId).toBe('pet-1')
    expect(navigation.next).toHaveBeenCalledExactlyOnceWith()
  })

  it('keeps login/demo redirects and does not restore the unused sync route', async () => {
    const loggedIn = navigate('Login', true)
    await loggedIn.done
    expect(loggedIn.next).toHaveBeenCalledExactlyOnceWith('/')
    useAuthStore().logout()
    const login = navigate('Login', true)
    await login.done
    expect(login.next).toHaveBeenCalledExactlyOnceWith()
    useAuthStore().enterDemoMode('Demo')
    await navigate().done
    expect(petsApi.list).not.toHaveBeenCalled()
    expect(JSON.stringify(configuredRoutes)).not.toMatch(/SyncView|"sync"|\/sync/)
  })
})
