import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { petsApi, type Pet } from '@/api/pets'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import { MOCK_PETS } from '@/mock/data'

vi.mock('@/api/pets', () => ({ petsApi: { list: vi.fn(), create: vi.fn(), update: vi.fn(), delete: vi.fn() } }))
vi.mock('@/api/auth', () => ({ authApi: { getMe: vi.fn(), login: vi.fn(), register: vi.fn() } }))

function pet(id = 'pet-1', name = 'Original'): Pet {
  return { id, name, type: 'cat', gender: 'unknown', created_at: '2026-11-03', updated_at: '2026-11-03' }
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

describe('pet session and request ownership', () => {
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
  })
  afterEach(() => disposePinia(pinia))

  it('preserves visitor preview data when the empty auth store is first initialized', () => {
    const visitorPinia = createPinia()
    try {
      localStorage.clear()
      setActivePinia(visitorPinia)
      const store = usePetStore()
      store.pets = [pet('visual')]
      useAuthStore()
      expect(store.pets).toEqual([pet('visual')])
    } finally {
      disposePinia(visitorPinia)
      setActivePinia(pinia)
    }
  })

  it.each(['logout', 'switch', 'relogin', 'same-token-relogin'] as const)('clears private state immediately on %s', transition => {
    const store = usePetStore()
    store.pets = [pet(), pet('pet-2')]
    store.setActivePet('pet-2')
    store.reorderPets(0, 1)
    store.error = 'Old failure'
    store.loading = true
    if (transition === 'logout' || transition === 'same-token-relogin') useAuthStore().logout()
    if (transition !== 'logout') signIn(transition === 'switch' ? 'user-2' : 'user-1', transition === 'same-token-relogin' ? 'token-1' : 'token-2')
    expect(store.pets).toEqual([])
    expect(store.activePetId).toBeNull()
    expect(store.currentPet).toBeNull()
    expect(store.error).toBeNull()
    expect(store.loading).toBe(false)
    expect(localStorage.getItem('activePetId')).toBeNull()
    expect(localStorage.getItem('pets')).toBeNull()
  })

  it('validates persisted selection against the first real list before exposing it', async () => {
    localStorage.setItem('activePetId', 'saved-selection')
    const store = usePetStore()
    expect(store.activePetId).toBeNull()
    vi.mocked(petsApi.list).mockResolvedValueOnce([pet(), pet('saved-selection')])
    expect(await store.refreshPets()).toBe(true)
    expect(store.activePetId).toBe('saved-selection')
    vi.mocked(petsApi.list).mockResolvedValueOnce([pet()])
    await store.refreshPets()
    expect(store.activePetId).toBe('pet-1')
    vi.mocked(petsApi.list).mockResolvedValueOnce([])
    expect(await store.refreshPets()).toBe(true)
    expect(store.activePetId).toBeNull()
    expect(localStorage.getItem('activePetId')).toBeNull()
  })

  it('preserves an active selection made while a same-session refresh is pending', async () => {
    const store = usePetStore()
    store.pets = [pet(), pet('pet-2')]
    store.setActivePet('pet-1')
    const pending = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise)
    const load = store.refreshPets()
    store.setActivePet('pet-2')
    pending.resolve([pet(), pet('pet-2')])
    await load
    expect(store.activePetId).toBe('pet-2')
  })

  it('retains an unverified selection when getMe completes for the current token', async () => {
    useAuthStore().user = null
    localStorage.setItem('activePetId', 'pet-2')
    const store = usePetStore()
    const pending = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise).mockResolvedValueOnce([pet(), pet('pet-2')])
    const first = store.refreshPets()
    useAuthStore().user = { id: 'user-1' } as any
    expect(store.activePetId).toBeNull()
    pending.resolve([pet('old')])
    expect(await first).toBe(false)
    expect(await store.refreshPets()).toBe(true)
    expect(store.activePetId).toBe('pet-2')
  })

  it('restores a valid selection after token rotation but never carries it to another account', async () => {
    const store = usePetStore()
    store.pets = [pet(), pet('pet-2')]
    store.setActivePet('pet-2')
    signIn('user-1', 'token-2')
    vi.mocked(petsApi.list).mockResolvedValueOnce([pet(), pet('pet-2')])
    await store.refreshPets()
    expect(store.activePetId).toBe('pet-2')
    signIn('user-2', 'token-3')
    vi.mocked(petsApi.list).mockResolvedValueOnce([pet(), pet('pet-2')])
    await store.refreshPets()
    expect(store.activePetId).toBe('pet-1')
  })

  it('keeps only the newest out-of-order list and its selection', async () => {
    const store = usePetStore()
    const pending = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise).mockResolvedValueOnce([pet('new')])
    const older = store.refreshPets()
    expect(await store.refreshPets()).toBe(true)
    pending.resolve([pet('old')])
    expect(await older).toBe(false)
    expect(store.pets).toEqual([pet('new')])
    expect(store.activePetId).toBe('new')
    expect(store.loading).toBe(false)
  })

  it.each(['resolve', 'reject'] as const)('does not let an old list %s unset newer loading', async outcome => {
    const store = usePetStore()
    const older = deferred<Pet[]>()
    const current = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
    const first = store.refreshPets()
    const second = store.refreshPets()
    if (outcome === 'resolve') older.resolve([pet('old')])
    else older.reject(new Error('Old failure'))
    expect(await first).toBe(false)
    expect(store.loading).toBe(true)
    expect(store.error).toBeNull()
    expect(store.pets).toEqual([])
    current.resolve([pet('new')])
    expect(await second).toBe(true)
    expect(store.loading).toBe(false)
  })

  it('keeps newer errors and allows a later retry', async () => {
    const store = usePetStore()
    const older = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(older.promise).mockRejectedValueOnce(new Error('Current failure'))
    const first = store.refreshPets()
    expect(await store.refreshPets()).toBe(false)
    older.reject(new Error('Old failure'))
    expect(await first).toBe(false)
    expect(store.error).toBe('Current failure')
    vi.mocked(petsApi.list).mockResolvedValueOnce([pet()])
    expect(await store.refreshPets()).toBe(true)
    expect(store.error).toBeNull()
  })

  describe.each(['list', 'create', 'update', 'delete'] as const)('%s response', action => {
    function start(store: ReturnType<typeof usePetStore>, pending: ReturnType<typeof deferred<any>>) {
      vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise)
      vi.mocked(petsApi.create).mockReturnValueOnce(pending.promise)
      vi.mocked(petsApi.update).mockReturnValueOnce(pending.promise)
      vi.mocked(petsApi.delete).mockReturnValueOnce(pending.promise)
      return action === 'list' ? store.refreshPets() : action === 'create' ? store.addPet({ name: 'New', type: 'cat' })
        : action === 'update' ? store.updatePet('pet-1', { name: 'Updated' }) : store.deletePet('pet-1')
    }

    it.each(['logout', 'switch', 'relogin', 'same-token-relogin'] as const)('does not apply after %s', async transition => {
      const store = usePetStore()
      store.pets = [pet()]
      store.setActivePet('pet-1')
      const pending = deferred<any>()
      const request = start(store, pending)
      if (transition === 'logout' || transition === 'same-token-relogin') useAuthStore().logout()
      if (transition !== 'logout') signIn(transition === 'switch' ? 'user-2' : 'user-1', transition === 'same-token-relogin' ? 'token-1' : 'token-2')
      const replacement = transition === 'logout' ? [] : [pet('pet-1', 'New session')]
      store.pets = replacement
      if (transition !== 'logout') store.setActivePet('pet-1')
      store.error = 'New session error'
      pending.resolve(action === 'list' ? [pet('old')] : pet('pet-1', 'Old result'))
      expect(await request).toBe(action === 'list' ? false : action === 'delete' ? undefined : null)
      expect(store.pets).toEqual(replacement)
      expect(store.activePetId).toBe(transition === 'logout' ? null : 'pet-1')
      expect(store.error).toBe('New session error')
    })

    it('suppresses an old rejection while the new account is still loading', async () => {
      const store = usePetStore()
      const older = deferred<any>()
      const request = start(store, older)
      signIn('user-2', 'token-2')
      const current = deferred<Pet[]>()
      vi.mocked(petsApi.list).mockReset().mockReturnValueOnce(current.promise)
      const load = store.refreshPets()
      older.reject(new Error('Old failure'))
      await request
      expect(store.loading).toBe(true)
      expect(store.error).toBeNull()
      current.resolve([pet('new')])
      await load
      expect(store.pets).toEqual([pet('new')])
      expect(store.loading).toBe(false)
    })

    it('checks the actual HTTP token before applying results', async () => {
      const store = usePetStore()
      const pending = deferred<any>()
      const request = start(store, pending)
      localStorage.setItem('access_token', 'external-token')
      pending.resolve(action === 'list' ? [pet()] : pet())
      await request
      expect(store.pets).toEqual([])
      expect(store.activePetId).toBeNull()
    })
  })

  it.each(['create', 'update', 'delete', 'reorder'] as const)('prevents a previous list from undoing %s', async action => {
    const store = usePetStore()
    store.pets = [pet(), pet('pet-2')]
    store.setActivePet('pet-1')
    const pending = deferred<Pet[]>()
    vi.mocked(petsApi.list).mockReturnValueOnce(pending.promise)
    const load = store.refreshPets()
    vi.mocked(petsApi.create).mockResolvedValueOnce(pet('new'))
    vi.mocked(petsApi.update).mockResolvedValueOnce(pet('pet-1', 'Updated'))
    if (action === 'create') await store.addPet({ name: 'New', type: 'cat' })
    else if (action === 'update') await store.updatePet('pet-1', { name: 'Updated' })
    else if (action === 'delete') await store.deletePet('pet-1')
    else store.reorderPets(0, 1)
    const saved = [...store.pets]
    pending.resolve([pet(), pet('pet-2')])
    expect(await load).toBe(false)
    expect(store.pets).toEqual(saved)
    expect(store.activePetId).toBe(action === 'delete' ? 'pet-2' : 'pet-1')
  })

  it('ignores an update superseded by a delete and does not change a newer selection', async () => {
    const store = usePetStore()
    store.pets = [pet(), pet('pet-2')]
    store.setActivePet('pet-1')
    const pending = deferred<Pet>()
    vi.mocked(petsApi.update).mockReturnValueOnce(pending.promise)
    const update = store.updatePet('pet-1', { name: 'Updated' })
    await store.deletePet('pet-1')
    pending.resolve(pet('pet-1', 'Updated'))
    expect(await update).toBeNull()
    expect(store.pets).toEqual([pet('pet-2')])
    expect(store.activePetId).toBe('pet-2')
    await store.deletePet('pet-2')
    expect(store.activePetId).toBeNull()
    expect(localStorage.getItem('activePetId')).toBeNull()
  })

  it.each(['create', 'update', 'delete'] as const)('preserves current-session %s failure reporting', async action => {
    const store = usePetStore()
    store.pets = [pet()]
    vi.mocked(petsApi.create).mockRejectedValueOnce(new Error('Write failed'))
    vi.mocked(petsApi.update).mockRejectedValueOnce(new Error('Write failed'))
    vi.mocked(petsApi.delete).mockRejectedValueOnce(new Error('Write failed'))
    const request = action === 'create' ? store.addPet({ name: 'New', type: 'cat' })
      : action === 'update' ? store.updatePet('pet-1', { name: 'Updated' }) : store.deletePet('pet-1')
    await expect(request).rejects.toThrow('Write failed')
    expect(store.pets).toEqual([pet()])
    expect(store.loading).toBe(false)
  })

  it('uses isolated visual data for demo CRUD and clears it before real login', async () => {
    const store = usePetStore()
    useAuthStore().enterDemoMode('Demo')
    expect(store.pets).toEqual(MOCK_PETS)
    const created = await store.addPet({ name: 'Visual', type: 'cat' })
    expect(created).not.toBeNull()
    await store.updatePet(created!.id, { name: 'Edited' })
    await store.deletePet(created!.id)
    expect(store.pets).toEqual(MOCK_PETS)
    expect(petsApi.create).not.toHaveBeenCalled()
    expect(petsApi.update).not.toHaveBeenCalled()
    expect(petsApi.delete).not.toHaveBeenCalled()
    signIn('user-2', 'token-2')
    expect(store.pets).toEqual([])
    expect(store.activePetId).toBeNull()
  })
})
