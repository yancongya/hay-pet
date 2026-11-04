import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { flushPromises } from '@vue/test-utils'
import { userTagsApi, type UserTag } from '@/api/userTags'
import { useAuthStore } from '@/stores/auth'
import { useUserTagsStore } from '@/stores/userTags'

vi.mock('@/api/userTags', () => ({
  userTagsApi: { list: vi.fn(), create: vi.fn(), update: vi.fn(), delete: vi.fn() },
}))
vi.mock('@/api/auth', () => ({ authApi: { getMe: vi.fn(), login: vi.fn(), register: vi.fn() } }))
vi.mock('@/api/client', async (importOriginal) => ({
  ...await importOriginal<typeof import('@/api/client')>(),
  isDemoMode: () => false,
}))

const item = (id = 'tag-1'): UserTag => ({ id, user_id: 'user-1', scope: 'event', name: '复诊', normalized_name: '复诊', sort: 10, enabled: true, version: 1, created_at: '2026-07-12T00:00:00Z', updated_at: '2026-07-12T00:00:00Z' })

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

describe('userTags store', () => {
  let pinia: ReturnType<typeof createPinia>
  beforeEach(() => { pinia = createPinia(); setActivePinia(pinia); localStorage.clear(); vi.clearAllMocks() })
  beforeEach(() => {
    const storage = new Map<string, string>()
    vi.mocked(localStorage.getItem).mockImplementation(key => storage.get(key) ?? null)
    vi.mocked(localStorage.setItem).mockImplementation((key, value) => { storage.set(key, value) })
    vi.mocked(localStorage.removeItem).mockImplementation(key => { storage.delete(key) })
    vi.mocked(localStorage.clear).mockImplementation(() => { storage.clear() })
    vi.mocked(userTagsApi.list).mockReset().mockResolvedValue([])
    vi.mocked(userTagsApi.create).mockReset()
    vi.mocked(userTagsApi.update).mockReset()
    vi.mocked(userTagsApi.delete).mockReset()
  })
  afterEach(() => disposePinia(pinia))

  it('uses API CRUD for a real account', async () => {
    const auth = useAuthStore(); auth.authMode = 'real'; auth.user = { id: 'user-1' } as any
    vi.mocked(userTagsApi.list).mockResolvedValue([item()])
    vi.mocked(userTagsApi.create).mockResolvedValue(item('tag-2'))
    const store = useUserTagsStore()
    await store.fetchAll(true); await store.create({ scope: 'event', name: '复诊' })
    expect(userTagsApi.list).toHaveBeenCalledOnce(); expect(userTagsApi.create).toHaveBeenCalledOnce(); expect(store.tags).toHaveLength(2)
  })

  it('clears cached tags when the account changes', async () => {
    const auth = useAuthStore(); auth.authMode = 'real'; auth.user = { id: 'user-1' } as any
    vi.mocked(userTagsApi.list).mockResolvedValue([item()])
    const store = useUserTagsStore(); await store.fetchAll(true)
    auth.user = { id: 'user-2' } as any
    await Promise.resolve()
    expect(store.tags).toEqual([]); expect(store.loadedUserId).toBeNull()
  })

  it('keeps demo CRUD visual-only', async () => {
    const auth = useAuthStore(); auth.enterDemoMode('Demo')
    const store = useUserTagsStore(); await store.create({ scope: 'photo', name: '演示' })
    expect(userTagsApi.create).not.toHaveBeenCalled(); expect(store.tags[0]?.name).toBe('演示')
  })

  it('keeps the newest load when responses arrive out of order', async () => {
    signIn()
    const older = deferred<UserTag[]>()
    vi.mocked(userTagsApi.list).mockReturnValueOnce(older.promise).mockResolvedValueOnce([item('new')])
    const store = useUserTagsStore()
    const first = store.fetchAll(true)
    await store.fetchAll(true)
    older.resolve([item('old')])
    await first
    expect(store.tags).toEqual([item('new')])
    expect(store.loadedUserId).toBe('user-1')
    expect(store.loading).toBe(false)
  })

  it.each(['resolve', 'reject'] as const)('does not let an older %s clear newer loading state', async outcome => {
    signIn()
    const older = deferred<UserTag[]>()
    const current = deferred<UserTag[]>()
    vi.mocked(userTagsApi.list).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
    const store = useUserTagsStore()
    const first = store.fetchAll(true)
    const second = store.fetchAll(true)
    if (outcome === 'resolve') older.resolve([item('old')])
    else older.reject(new Error('Old failure'))
    await expect(first).resolves.toBeUndefined()
    expect(store.tags).toEqual([])
    expect(store.loadedUserId).toBeNull()
    expect(store.loading).toBe(true)
    expect(store.error).toBeNull()
    current.resolve([item('new')])
    await second
    expect(store.tags).toEqual([item('new')])
    expect(store.loading).toBe(false)
  })

  it.each(['resolve', 'reject'] as const)('preserves a newer load error after an older %s', async outcome => {
    signIn()
    const older = deferred<UserTag[]>()
    vi.mocked(userTagsApi.list).mockReturnValueOnce(older.promise).mockRejectedValueOnce(new Error('Current failure'))
    const store = useUserTagsStore()
    const first = store.fetchAll(true)
    await expect(store.fetchAll(true)).rejects.toThrow('Current failure')
    if (outcome === 'resolve') older.resolve([item('old')])
    else older.reject(new Error('Old failure'))
    await expect(first).resolves.toBeUndefined()
    expect(store.error).toBe('Current failure')
    expect(store.tags).toEqual([])
    expect(store.loadedUserId).toBeNull()
    expect(store.loading).toBe(false)
  })

  it.each(['logout', 'switch', 'relogin', 'same-token-relogin'] as const)('invalidates loads synchronously on %s and reloads the final session', async transition => {
    const auth = signIn()
    const older = deferred<UserTag[]>()
    const current = deferred<UserTag[]>()
    vi.mocked(userTagsApi.list).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
    const store = useUserTagsStore()
    store.tags = [item()]
    const first = store.fetchAll(true)
    if (transition === 'logout' || transition === 'same-token-relogin') auth.logout()
    if (transition !== 'logout') signIn(transition === 'switch' ? 'user-2' : 'user-1', transition === 'same-token-relogin' ? 'token-1' : 'token-2')
    expect(store.tags).toEqual([])
    expect(store.loadedUserId).toBeNull()
    expect(store.loading).toBe(false)
    await flushPromises()
    expect(userTagsApi.list).toHaveBeenCalledTimes(transition === 'logout' ? 1 : 2)
    older.resolve([item('old')])
    await first
    expect(store.tags).toEqual([])
    expect(store.loading).toBe(transition !== 'logout')
    expect(store.error).toBeNull()
    if (transition !== 'logout') {
      const nextTag = { ...item('new'), user_id: auth.user!.id }
      current.resolve([nextTag])
      await flushPromises()
      expect(store.tags).toEqual([nextTag])
      expect(store.loadedUserId).toBe(auth.user!.id)
      expect(store.loading).toBe(false)
    }
  })

  it('handles watcher load rejection and allows a later retry', async () => {
    signIn()
    const store = useUserTagsStore()
    vi.mocked(userTagsApi.list).mockRejectedValueOnce(new Error('Watcher failure'))
    signIn('user-2', 'token-2')
    await flushPromises()
    expect(store.error).toBe('Watcher failure')
    expect(store.loading).toBe(false)
    expect(store.loadedUserId).toBeNull()
    vi.mocked(userTagsApi.list).mockResolvedValueOnce([{ ...item(), user_id: 'user-2' }])
    await store.fetchAll()
    expect(store.error).toBeNull()
    expect(store.loadedUserId).toBe('user-2')
  })

  it('suppresses rejected watcher loads belonging to a previous session', async () => {
    signIn()
    const store = useUserTagsStore()
    const older = deferred<UserTag[]>()
    const current = deferred<UserTag[]>()
    vi.mocked(userTagsApi.list).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
    signIn('user-2', 'token-2')
    await flushPromises()
    signIn('user-3', 'token-3')
    await flushPromises()
    older.reject(new Error('Old watcher failure'))
    await flushPromises()
    expect(store.error).toBeNull()
    expect(store.loading).toBe(true)
    current.resolve([])
    await flushPromises()
    expect(store.loadedUserId).toBe('user-3')
    expect(store.loading).toBe(false)
  })

  it('invalidates a pending load when explicitly cleared', async () => {
    signIn()
    const pending = deferred<UserTag[]>()
    vi.mocked(userTagsApi.list).mockReturnValueOnce(pending.promise)
    const store = useUserTagsStore()
    const request = store.fetchAll(true)
    store.clear()
    expect(store.loading).toBe(false)
    pending.reject(new Error('Cleared request'))
    await expect(request).resolves.toBeUndefined()
    expect(store.tags).toEqual([])
    expect(store.error).toBeNull()
  })

  describe.each(['create', 'update', 'delete', 'reorder'] as const)('%s completion', action => {
    function start(store: ReturnType<typeof useUserTagsStore>, pending: ReturnType<typeof deferred<UserTag>>) {
      vi.mocked(userTagsApi.create).mockReturnValueOnce(pending.promise)
      vi.mocked(userTagsApi.update).mockReturnValueOnce(pending.promise)
      vi.mocked(userTagsApi.delete).mockReturnValueOnce(pending.promise.then(() => {}))
      return action === 'create' ? store.create({ scope: 'event', name: 'Created' })
        : action === 'update' ? store.update('tag-1', { name: 'Updated' })
          : action === 'delete' ? store.remove('tag-1')
            : store.reorder('event', ['tag-1'])
    }

    it.each(['logout', 'switch', 'relogin', 'clear'] as const)('does not apply results after %s', async transition => {
      const auth = signIn()
      const store = useUserTagsStore()
      store.tags = [item()]
      const pending = deferred<UserTag>()
      const mutation = start(store, pending)
      if (transition === 'logout') auth.logout()
      else if (transition === 'clear') store.clear()
      else signIn(transition === 'switch' ? 'user-2' : 'user-1', 'token-2')
      const replacement = transition === 'logout' || transition === 'clear' ? []
        : [{ ...item(), user_id: auth.user!.id, name: 'New session' }]
      vi.mocked(userTagsApi.list).mockResolvedValueOnce(replacement)
      await flushPromises()
      store.error = 'New session error'
      pending.resolve({ ...item(), name: 'Old response', sort: 0 })
      if (action === 'delete') await expect(mutation).resolves.toBeUndefined()
      else await expect(mutation).rejects.toThrow('登录状态已变化，请重试')
      expect(store.tags).toEqual(replacement)
      expect(store.error).toBe('New session error')
      expect(store.loading).toBe(false)
    })

    it('does not allow an older list to undo an acknowledged mutation', async () => {
      signIn()
      const store = useUserTagsStore()
      store.tags = [item()]
      const oldList = deferred<UserTag[]>()
      vi.mocked(userTagsApi.list).mockReturnValueOnce(oldList.promise)
      const load = store.fetchAll(true)
      const pending = deferred<UserTag>()
      const mutation = start(store, pending)
      pending.resolve({ ...item(action === 'create' ? 'tag-2' : 'tag-1'), name: 'Saved', sort: 0 })
      await mutation
      const saved = [...store.tags]
      expect(store.loading).toBe(true)
      oldList.resolve([item()])
      await load
      expect(store.tags).toEqual(saved)
      expect(store.loading).toBe(false)
    })
  })

  it('looks up the update target again after another tag is removed', async () => {
    signIn()
    const store = useUserTagsStore()
    store.tags = [item('first'), item('second'), item('third')]
    const pending = deferred<UserTag>()
    vi.mocked(userTagsApi.update).mockReturnValueOnce(pending.promise)
    const mutation = store.update('second', { name: 'Updated' })
    await store.remove('first')
    pending.resolve({ ...item('second'), name: 'Updated' })
    await mutation
    expect(store.tags).toEqual([{ ...item('second'), name: 'Updated' }, item('third')])
  })

  it('does not restore an update target removed while its request was pending', async () => {
    signIn()
    const store = useUserTagsStore()
    store.tags = [item(), item('other')]
    const pending = deferred<UserTag>()
    vi.mocked(userTagsApi.update).mockReturnValueOnce(pending.promise)
    const mutation = store.update('tag-1', { name: 'Updated' })
    await store.remove('tag-1')
    pending.resolve({ ...item(), name: 'Updated' })
    await mutation
    expect(store.tags).toEqual([item('other')])
  })

  it('reorders only its scope and relocates each target at completion', async () => {
    signIn()
    const store = useUserTagsStore()
    const photo = { ...item('photo'), scope: 'photo' as const }
    store.tags = [item(), item('second'), photo]
    const first = deferred<UserTag>()
    const second = deferred<UserTag>()
    vi.mocked(userTagsApi.update).mockReturnValueOnce(first.promise).mockReturnValueOnce(second.promise)
    const mutation = store.reorder('event', ['photo', 'second', 'tag-1'])
    expect(vi.mocked(userTagsApi.update).mock.calls).toEqual([['second', { sort: 0 }], ['tag-1', { sort: 10 }]])
    store.tags = [photo, item('second'), item()]
    second.resolve({ ...item(), sort: 10 })
    first.resolve({ ...item('second'), sort: 0 })
    await mutation
    expect(store.tags).toEqual([photo, { ...item('second'), sort: 0 }, item()])
  })
})
