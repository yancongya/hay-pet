import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, setActivePinia } from 'pinia'
import { userTagsApi, type UserTag } from '@/api/userTags'
import { useAuthStore } from '@/stores/auth'
import { useUserTagsStore } from '@/stores/userTags'

vi.mock('@/api/userTags', () => ({
  userTagsApi: { list: vi.fn(), create: vi.fn(), update: vi.fn(), delete: vi.fn() },
}))
vi.mock('@/api/auth', () => ({ authApi: { getMe: vi.fn(), login: vi.fn(), register: vi.fn() } }))
vi.mock('@/api/client', () => ({ isDemoMode: () => false }))

const item = (id = 'tag-1'): UserTag => ({ id, user_id: 'user-1', scope: 'event', name: '复诊', normalized_name: '复诊', sort: 10, enabled: true, version: 1, created_at: '2026-07-12T00:00:00Z', updated_at: '2026-07-12T00:00:00Z' })

describe('userTags store', () => {
  beforeEach(() => { setActivePinia(createPinia()); localStorage.clear(); vi.clearAllMocks() })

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
})
