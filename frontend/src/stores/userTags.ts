import { computed, onScopeDispose, ref, watch } from 'vue'
import { defineStore } from 'pinia'
import { userTagsApi, type CreateUserTag, type UpdateUserTag, type UserTag, type UserTagScope } from '@/api/userTags'
import { useAuthStore } from '@/stores/auth'

const VISUAL_FALLBACK: UserTag[] = []

export const useUserTagsStore = defineStore('userTags', () => {
  const auth = useAuthStore()
  const tags = ref<UserTag[]>([])
  const loading = ref(false)
  const loadedUserId = ref<string | null>(null)
  const error = ref<string | null>(null)
  let sessionGeneration = 0
  let fetchSequence = 0
  let mutationGeneration = 0

  const activeTags = computed(() => tags.value.filter(tag => !tag.deleted_at))
  const byScope = (scope: UserTagScope, includeDisabled = false) => computed(() =>
    activeTags.value
      .filter(tag => tag.scope === scope && (includeDisabled || tag.enabled))
      .sort((a, b) => a.sort - b.sort || a.name.localeCompare(b.name, 'zh-CN')),
  )

  function clear(): void {
    sessionGeneration++
    fetchSequence++
    tags.value = []
    loading.value = false
    loadedUserId.value = null
    error.value = null
  }

  function captureSession() {
    const generation = sessionGeneration
    const userId = auth.user?.id
    const token = auth.token
    const mode = auth.authMode
    return () => generation === sessionGeneration && userId === auth.user?.id &&
      token === auth.token && mode === auth.authMode && token === localStorage.getItem('access_token')
  }

  async function fetchAll(force = false): Promise<void> {
    const userId = auth.user?.id || null
    if (!auth.isReal || !userId) {
      clear()
      tags.value = VISUAL_FALLBACK.map(tag => ({ ...tag }))
      loadedUserId.value = userId
      return
    }
    if (!force && loadedUserId.value === userId) return
    const isCurrent = captureSession()
    if (!isCurrent()) return
    const request = ++fetchSequence
    const mutations = mutationGeneration
    const isLatest = () => isCurrent() && request === fetchSequence
    loading.value = true
    error.value = null
    try {
      const result = await userTagsApi.list()
      if (!isLatest() || mutations !== mutationGeneration) return
      tags.value = result
      loadedUserId.value = userId
    } catch (cause: any) {
      if (!isLatest() || mutations !== mutationGeneration) return
      error.value = cause?.response?.data?.detail || cause?.message || '加载标签失败'
      throw cause
    } finally {
      if (isLatest()) loading.value = false
    }
  }

  async function create(data: CreateUserTag): Promise<UserTag> {
    if (!auth.isReal) {
      const now = new Date().toISOString()
      const tag: UserTag = { id: `visual-${Date.now()}`, user_id: auth.user?.id || 'visitor', normalized_name: data.name.trim().toLocaleLowerCase(), sort: data.sort ?? tags.value.length * 10, enabled: data.enabled ?? true, version: 1, created_at: now, updated_at: now, deleted_at: null, icon: data.icon, color: data.color, ...data }
      tags.value.push(tag)
      return tag
    }
    const isCurrent = captureSession()
    if (!isCurrent()) throw new Error('登录状态已变化，请重试')
    const tag = await userTagsApi.create(data)
    if (!isCurrent()) throw new Error('登录状态已变化，请重试')
    mutationGeneration++
    tags.value = [...tags.value.filter(existing => existing.id !== tag.id), tag]
    return tag
  }

  async function update(id: string, data: UpdateUserTag): Promise<UserTag> {
    const existing = tags.value.find(tag => tag.id === id)
    if (!existing) throw new Error('标签不存在或已删除')
    const isCurrent = captureSession()
    if (!isCurrent()) throw new Error('登录状态已变化，请重试')
    const tag = auth.isReal ? await userTagsApi.update(id, data) : { ...existing, ...data, updated_at: new Date().toISOString() }
    if (!isCurrent()) throw new Error('登录状态已变化，请重试')
    mutationGeneration++
    const index = tags.value.findIndex(tag => tag.id === id)
    if (index >= 0) tags.value[index] = tag
    return tag
  }

  async function remove(id: string): Promise<void> {
    const isCurrent = captureSession()
    if (!isCurrent()) return
    if (auth.isReal) await userTagsApi.delete(id)
    if (!isCurrent()) return
    mutationGeneration++
    tags.value = tags.value.filter(tag => tag.id !== id)
  }

  async function reorder(scope: UserTagScope, ids: string[]): Promise<void> {
    const scopedIds = new Set(tags.value.filter(tag => tag.scope === scope).map(tag => tag.id))
    await Promise.all(ids.filter(id => scopedIds.has(id)).map((id, index) => update(id, { sort: index * 10 })))
  }

  watch([() => auth.user?.id, () => auth.token, () => auth.authMode], () => {
    clear()
    const isCurrent = captureSession()
    // Login/logout changes several fields synchronously; load only the final session.
    void Promise.resolve().then(() => {
      if (isCurrent() && auth.user?.id && !loading.value) return fetchAll()
    }).catch(() => {})
  }, { flush: 'sync' })
  onScopeDispose(clear)

  return { tags, activeTags, loading, error, loadedUserId, byScope, fetchAll, create, update, remove, reorder, clear }
})
