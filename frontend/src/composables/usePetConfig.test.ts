import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, disposePinia, setActivePinia } from 'pinia'
import { effectScope } from 'vue'
import { flushPromises } from '@vue/test-utils'
import { authApi, type AuthTokenResponse } from '@/api/auth'
import { petConfigApi, type PetConfig } from '@/api/petConfig'
import { useAuthStore } from '@/stores/auth'
import { getAllBreeds, getBreedInfo } from '@/utils/breedLookup'
import { usePetConfig } from './usePetConfig'

vi.mock('@/api/auth', () => ({ authApi: { getMe: vi.fn(), login: vi.fn(), register: vi.fn() } }))
vi.mock('@/api/petConfig', () => ({ petConfigApi: { getEffective: vi.fn(), get: vi.fn(), update: vi.fn() } }))

function deferred<T>() {
  let resolve!: (value: T) => void
  let reject!: (cause: unknown) => void
  const promise = new Promise<T>((res, rej) => { resolve = res; reject = rej })
  return { promise, resolve, reject }
}

function account(id = 'A', token = `token-${id}`): AuthTokenResponse {
  return {
    access_token: token,
    token_type: 'bearer',
    user: {
      id, username: id, email: `${id}@example.test`, is_admin: false,
      is_active: true, is_enabled: true, created_at: '2026-11-03T00:00:00Z',
    },
  }
}

function configFor(id: string, version = 1): PetConfig {
  return {
    schema_version: '1.0.0', version, updated_at: '2026-11-03T00:00:00Z',
    units: { weight: 'g', currency: 'CNY' },
    types: [{ id: 'test-type', label: 'Test type', enabled: true }],
    age_stages: [],
    breeds: [{ id: `breed-${id}`, type: 'test-type', label: `Breed ${id}`, colors: ['green'] }],
    colors: [{ id: 'green', label: 'Green' }],
    record_categories: {
      event: [{ id: 'checkup', label: 'Checkup', icon: 'Heart', color: '#123456', sort: 0 }],
    },
    avatar_presets: [{ id: `avatar-${id}`, name: id, asset: `/uploads/accounts/${id}/avatar.png` }],
  }
}

function signIn(id = 'A', token = `token-${id}`) {
  const auth = useAuthStore()
  const data = account(id, token)
  auth.token = data.access_token
  auth.user = data.user
  auth.authMode = 'real'
  localStorage.setItem('access_token', token)
  return auth
}

type ConfigState = ReturnType<typeof usePetConfig>

function expectEmpty(state: ConfigState) {
  expect(state.config.value).toBeNull()
  expect(state.loaded.value).toBe(false)
  expect(state.loading.value).toBe(false)
  expect(state.error.value).toBeNull()
  expect(getBreedInfo('breed-A')).toBeNull()
}

async function start(state: ConfigState, force = false) {
  const promise = state.loadPetConfig(force)
  await flushPromises()
  return { promise }
}

describe('effective config session isolation', () => {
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

  it('shares one pending read across callers, caches success, and preserves config helpers', async () => {
    const first = usePetConfig()
    const second = usePetConfig()
    const pending = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective).mockReturnValueOnce(pending.promise)
    const a = first.loadPetConfig()
    let finished = false
    const b = second.loadPetConfig().then(() => { finished = true })
    await flushPromises()
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(1)
    expect(finished).toBe(false)
    expect(first.loading.value).toBe(true)
    expect(second.loading.value).toBe(true)
    pending.resolve(configFor('A'))
    await Promise.all([a, b])
    expect(first.config.value).toEqual(configFor('A'))
    expect(second.config.value).toBe(first.config.value)
    expect(second.loaded.value).toBe(true)
    expect(second.loading.value).toBe(false)
    expect(second.getTypeLabel('test-type')).toBe('Test type')
    expect(second.getBreedLabel('test-type', 'breed-A')).toBe('Breed A')
    expect(second.getColorLabel('test-type', 'breed-A', 'green')).toBe('Green')
    expect(second.getEventTypeLabel('checkup')).toBe('Checkup')
    expect(getBreedInfo('breed-A')?.nameKey).toBe('Breed A')
    await first.loadPetConfig()
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(1)
    expect(petConfigApi.get).not.toHaveBeenCalled()
    expect(petConfigApi.update).not.toHaveBeenCalled()
  })

  it.each(['user', 'token', 'mode', 'logout', 'same-token-relogin'] as const)(
    'clears cached private config, status and shared breed data synchronously on %s', async transition => {
      const state = usePetConfig()
      vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A'))
      await state.loadPetConfig()
      state.error.value = 'Previous failure'
      state.loading.value = true
      const auth = useAuthStore()
      if (transition === 'user') auth.user = account('B').user
      if (transition === 'token') auth.token = 'rotated-token'
      if (transition === 'mode') auth.authMode = 'demo'
      if (transition === 'logout' || transition === 'same-token-relogin') auth.logout()
      if (transition === 'same-token-relogin') signIn()
      expectEmpty(state)
      expect(state.typeOptions.value.some(item => item.value === 'test-type')).toBe(false)
      expect(getAllBreeds().some(item => item.value === 'breed-A')).toBe(false)
      if (transition === 'user' || transition === 'same-token-relogin') {
        vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('B'))
        await flushPromises()
        expect(state.config.value).toEqual(configFor('B'))
      }
    },
  )

  describe.each(['resolve', 'reject'] as const)('a delayed old request that will %s', outcome => {
    it.each(['logout', 'switch', 'token', 'mode', 'same-token-relogin'] as const)(
      'cannot overwrite the state after %s', async transition => {
        const state = usePetConfig()
        const older = deferred<PetConfig>()
        const current = deferred<PetConfig>()
        vi.mocked(petConfigApi.getEffective).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
        const old = await start(state)
        const auth = useAuthStore()
        if (transition === 'logout' || transition === 'same-token-relogin') auth.logout()
        if (transition === 'switch') signIn('B')
        if (transition === 'token') signIn('A', 'rotated-token')
        if (transition === 'mode') auth.enterDemoMode('Preview')
        if (transition === 'same-token-relogin') signIn()
        expectEmpty(state)
        await flushPromises()
        const hasCurrent = transition !== 'logout' && transition !== 'mode'
        expect(petConfigApi.getEffective).toHaveBeenCalledTimes(hasCurrent ? 2 : 1)
        if (outcome === 'resolve') older.resolve(configFor('A'))
        else older.reject(new Error('Old failure'))
        await old.promise
        expect(state.config.value).toBeNull()
        expect(state.loaded.value).toBe(false)
        expect(state.error.value).toBeNull()
        expect(state.loading.value).toBe(hasCurrent)
        expect(getBreedInfo('breed-A')).toBeNull()
        if (hasCurrent) {
          current.resolve(configFor('B'))
          await state.loadPetConfig()
          expect(state.config.value).toEqual(configFor('B'))
          expect(state.loading.value).toBe(false)
          expect(state.loaded.value).toBe(true)
          expect(getBreedInfo('breed-B')?.nameKey).toBe('Breed B')
        }
      },
    )
  })

  it.each(['login', 'register'] as const)('invalidates a successful same-ID/token %s without editing auth', async action => {
    const state = usePetConfig()
    const older = deferred<PetConfig>()
    const current = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
    const old = await start(state)
    vi.mocked(authApi.login).mockResolvedValueOnce(account())
    vi.mocked(authApi.register).mockResolvedValueOnce(account())
    const auth = useAuthStore()
    if (action === 'login') await auth.login('A', 'test-password')
    else await auth.register('A', 'a@example.test', 'test-password')
    await flushPromises()
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(2)
    older.resolve(configFor('A'))
    await old.promise
    expect(state.config.value).toBeNull()
    expect(state.loading.value).toBe(true)
    current.resolve(configFor('fresh-A'))
    await state.loadPetConfig()
    expect(state.config.value).toEqual(configFor('fresh-A'))
  })

  it('retains valid config after a failed login and after same-session profile refresh', async () => {
    const state = usePetConfig()
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A'))
    await state.loadPetConfig()
    vi.mocked(authApi.login).mockRejectedValueOnce(new Error('Bad credentials'))
    await expect(useAuthStore().login('B', 'test-password')).rejects.toThrow()
    vi.mocked(authApi.getMe).mockResolvedValueOnce({ ...account().user, username: 'Updated name' })
    await useAuthStore().fetchCurrentUser()
    await state.loadPetConfig()
    expect(state.config.value).toEqual(configFor('A'))
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(1)
  })

  it.each(['A', 'B'])('reloads cached config exactly once after successful login as %s', async id => {
    const state = usePetConfig()
    const current = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A')).mockReturnValueOnce(current.promise)
    await state.loadPetConfig()
    vi.mocked(authApi.login).mockResolvedValueOnce(account(id))
    await useAuthStore().login(id, 'test-password')
    await flushPromises()
    expect(state.config.value).toBeNull()
    expect(state.loaded.value).toBe(false)
    expect(getBreedInfo('breed-A')).toBeNull()
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(2)
    current.resolve(configFor(id, 2))
    await state.loadPetConfig()
    expect(state.config.value).toEqual(configFor(id, 2))
  })

  it('invalidates a same-token relogin even if auth changed while login was pending', async () => {
    const state = usePetConfig()
    const auth = useAuthStore()
    const login = deferred<AuthTokenResponse>()
    vi.mocked(authApi.login).mockReturnValueOnce(login.promise)
    const signingIn = auth.login('A', 'test-password')
    auth.logout()
    signIn()
    const older = deferred<PetConfig>()
    const current = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
    const old = await start(state)
    login.resolve(account())
    await signingIn
    await flushPromises()
    older.resolve(configFor('old-A'))
    await old.promise
    expect(state.config.value).toBeNull()
    expect(state.loading.value).toBe(true)
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(2)
    current.resolve(configFor('fresh-A'))
    await state.loadPetConfig()
    expect(state.config.value).toEqual(configFor('fresh-A'))
  })

  it('waits for restored identity and reloads a long-lived consumer exactly once after login', async () => {
    const auth = useAuthStore()
    auth.logout()
    const state = usePetConfig()
    await state.loadPetConfig()
    expect(petConfigApi.getEffective).not.toHaveBeenCalled()
    auth.token = 'token-A'
    auth.authMode = 'real'
    localStorage.setItem('access_token', 'token-A')
    await state.loadPetConfig()
    expect(petConfigApi.getEffective).not.toHaveBeenCalled()
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A'))
    auth.user = account().user
    await flushPromises()
    expect(state.config.value).toEqual(configFor('A'))
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(1)
  })

  it('uses the complete generated public catalog offline and resolves historical names', async () => {
    useAuthStore().logout()
    const state = usePetConfig()
    await state.loadPetConfig()
    expect(state.typeOptions.value).toHaveLength(7)
    expect(state.typeOptions.value.flatMap(type => state.breedOptionsForType(type.value))).toHaveLength(45)
    expect(state.avatarPresets.value).toHaveLength(7)
    expect(state.getBreedLabel('cat', '布偶猫')).toBe('布偶猫')
    expect(state.breedOptionsForType('cat')).toContainEqual({ value: 'ragdoll', label: '布偶猫' })
    expect(state.colorOptionsForBreed('parrot', 'cockatiel').map(item => item.value)).toContain('pearl')
    expect(petConfigApi.getEffective).not.toHaveBeenCalled()
  })

  it.each(['none', 'demo', 'mock', 'mismatched-token'] as const)('does not send an effective request in %s state', async mode => {
    const auth = useAuthStore()
    if (mode === 'none') auth.logout()
    if (mode === 'demo') auth.enterDemoMode('Preview')
    if (mode === 'mock') signIn('A', 'dev-mock-A')
    if (mode === 'mismatched-token') localStorage.setItem('access_token', 'external-token')
    const state = usePetConfig()
    await state.loadPetConfig(true)
    expectEmpty(state)
    expect(state.typeOptions.value.length).toBeGreaterThan(0)
    expect(petConfigApi.getEffective).not.toHaveBeenCalled()
  })

  it('cancels a queued read before transport if the session changes synchronously', async () => {
    const state = usePetConfig()
    const pending = state.loadPetConfig()
    useAuthStore().logout()
    await pending
    expectEmpty(state)
    expect(petConfigApi.getEffective).not.toHaveBeenCalled()
  })

  it('clears cached config if the actual HTTP token changes during refresh', async () => {
    const state = usePetConfig()
    const pending = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A')).mockReturnValueOnce(pending.promise)
    await state.loadPetConfig()
    const refresh = await start(state, true)
    localStorage.setItem('access_token', 'external-token')
    pending.resolve(configFor('old-A'))
    await refresh.promise
    expectEmpty(state)
    await state.loadPetConfig()
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(2)
  })

  it.each(['resolve', 'reject'] as const)('preserves new-session failure and retry after an old %s', async outcome => {
    const state = usePetConfig()
    const older = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective).mockReturnValueOnce(older.promise).mockRejectedValueOnce(new Error('Current failure'))
    const old = await start(state)
    signIn('B')
    await flushPromises()
    if (outcome === 'resolve') older.resolve(configFor('A'))
    else older.reject(new Error('Old failure'))
    await old.promise
    expect(state.error.value).toBe('Current failure')
    expect(state.config.value).toBeNull()
    expect(state.loaded.value).toBe(false)
    expect(state.loading.value).toBe(false)
    expect(getBreedInfo('breed-A')).toBeNull()
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('B'))
    await state.loadPetConfig()
    expect(state.config.value).toEqual(configFor('B'))
    expect(state.error.value).toBeNull()
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(3)
  })

  it('keeps invalidation alive after the first consumer unmounts', async () => {
    const scope = effectScope()
    const state = scope.run(() => usePetConfig())!
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A'))
    await state.loadPetConfig()
    scope.stop()
    useAuthStore().logout()
    expectEmpty(state)
  })

  it.each(['resolve', 'reject'] as const)('ignores a pending %s after Pinia disposal', async outcome => {
    const state = usePetConfig()
    const older = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective).mockReturnValueOnce(older.promise)
    const old = await start(state)
    disposePinia(pinia)
    expectEmpty(state)
    if (outcome === 'resolve') older.resolve(configFor('A'))
    else older.reject(new Error('Old failure'))
    await old.promise
    expectEmpty(state)
    await state.loadPetConfig()
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(1)
  })

  it('does not reuse cached config in a new Pinia instance', async () => {
    const first = usePetConfig()
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A'))
    await first.loadPetConfig()
    const otherPinia = createPinia()
    try {
      localStorage.clear()
      setActivePinia(otherPinia)
      signIn('B')
      const second = usePetConfig()
      expectEmpty(second)
      vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('B'))
      await second.loadPetConfig()
      expect(second.config.value).toEqual(configFor('B'))
      expect(first.config.value).toEqual(configFor('A'))
    } finally {
      disposePinia(otherPinia)
      setActivePinia(pinia)
    }
  })
})

describe('effective config refresh ordering', () => {
  let pinia: ReturnType<typeof createPinia>

  beforeEach(() => {
    vi.resetAllMocks()
    vi.mocked(localStorage.getItem).mockReturnValue(null)
    pinia = createPinia()
    setActivePinia(pinia)
    signIn()
    vi.mocked(localStorage.getItem).mockReturnValue('token-A')
  })

  afterEach(() => disposePinia(pinia))

  describe.each(['resolve', 'reject'] as const)('older refresh %s', outcome => {
    it.each(['before', 'after'] as const)('cannot supersede the newest request %s its success', async order => {
      const state = usePetConfig()
      const older = deferred<PetConfig>()
      const current = deferred<PetConfig>()
      vi.mocked(petConfigApi.getEffective).mockReturnValueOnce(older.promise).mockReturnValueOnce(current.promise)
      const first = await start(state)
      const second = await start(usePetConfig(), true)
      let joined = false
      const follower = state.loadPetConfig().then(() => { joined = true })
      const finishOld = async () => {
        if (outcome === 'resolve') older.resolve(configFor('old'))
        else older.reject(new Error('Old failure'))
        await first.promise
      }
      if (order === 'before') {
        await finishOld()
        expect(state.config.value).toBeNull()
        expect(state.loading.value).toBe(true)
        expect(state.loaded.value).toBe(false)
        expect(state.error.value).toBeNull()
        expect(joined).toBe(false)
      }
      current.resolve(configFor('new', 2))
      await Promise.all([second.promise, follower])
      if (order === 'after') await finishOld()
      expect(state.config.value).toEqual(configFor('new', 2))
      expect(state.error.value).toBeNull()
      expect(state.loading.value).toBe(false)
      expect(state.loaded.value).toBe(true)
      expect(getBreedInfo('breed-old')).toBeNull()
      expect(getBreedInfo('breed-new')?.nameKey).toBe('Breed new')
      expect(petConfigApi.getEffective).toHaveBeenCalledTimes(2)
    })
  })

  it('waits for a forced refresh even with a populated cache', async () => {
    const state = usePetConfig()
    const current = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A')).mockReturnValueOnce(current.promise)
    await state.loadPetConfig()
    const forced = await start(state, true)
    let joined = false
    const follower = usePetConfig().loadPetConfig().then(() => { joined = true })
    await flushPromises()
    expect(state.config.value).toEqual(configFor('A'))
    expect(state.loading.value).toBe(true)
    expect(joined).toBe(false)
    current.resolve(configFor('A', 2))
    await Promise.all([forced.promise, follower])
    expect(state.config.value?.version).toBe(2)
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(2)
  })

  it.each(['resolve', 'reject'] as const)('does not revive an older %s after the latest refresh fails', async outcome => {
    const state = usePetConfig()
    const older = deferred<PetConfig>()
    vi.mocked(petConfigApi.getEffective)
      .mockResolvedValueOnce(configFor('A'))
      .mockReturnValueOnce(older.promise)
      .mockRejectedValueOnce(new Error('Latest failure'))
    await state.loadPetConfig()
    const first = await start(state, true)
    await state.loadPetConfig(true)
    if (outcome === 'resolve') older.resolve(configFor('old'))
    else older.reject(new Error('Older failure'))
    await first.promise
    expect(state.config.value).toEqual(configFor('A'))
    expect(state.error.value).toBe('Latest failure')
    expect(state.loaded.value).toBe(false)
    expect(state.loading.value).toBe(false)
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A', 2))
    await state.loadPetConfig()
    expect(state.config.value?.version).toBe(2)
    expect(state.error.value).toBeNull()
    expect(state.loaded.value).toBe(true)
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(4)
  })

  it.each(['async', 'sync'] as const)('allows all concurrent callers to retry after a %s failure', async failure => {
    const state = usePetConfig()
    const error = new Error('Unavailable')
    if (failure === 'async') vi.mocked(petConfigApi.getEffective).mockRejectedValueOnce(error)
    else vi.mocked(petConfigApi.getEffective).mockImplementationOnce(() => { throw error })
    await Promise.all([state.loadPetConfig(), usePetConfig().loadPetConfig()])
    expect(state.config.value).toBeNull()
    expect(state.loading.value).toBe(false)
    expect(state.loaded.value).toBe(false)
    expect(state.error.value).toBe('Unavailable')
    vi.mocked(petConfigApi.getEffective).mockResolvedValueOnce(configFor('A'))
    await Promise.all([state.loadPetConfig(), usePetConfig().loadPetConfig()])
    expect(state.config.value).toEqual(configFor('A'))
    expect(state.loaded.value).toBe(true)
    expect(state.error.value).toBeNull()
    expect(petConfigApi.getEffective).toHaveBeenCalledTimes(2)
  })
})
