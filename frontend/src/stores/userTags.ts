import { computed, ref, watch } from 'vue'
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

  const activeTags = computed(() => tags.value.filter(tag => !tag.deleted_at))
  const byScope = (scope: UserTagScope, includeDisabled = false) => computed(() =>
    activeTags.value
      .filter(tag => tag.scope === scope && (includeDisabled || tag.enabled))
      .sort((a, b) => a.sort - b.sort || a.name.localeCompare(b.name, 'zh-CN')),
  )

  function clear(): void {
    tags.value = []
    loadedUserId.value = null
    error.value = null
  }

  async function fetchAll(force = false): Promise<void> {
    const userId = auth.user?.id || null
    if (!auth.isReal || !userId) {
      tags.value = VISUAL_FALLBACK.map(tag => ({ ...tag }))
      loadedUserId.value = userId
      return
    }
    if (!force && loadedUserId.value === userId) return
    loading.value = true
    error.value = null
    try {
      tags.value = await userTagsApi.list()
      loadedUserId.value = userId
    } catch (cause: any) {
      error.value = cause?.response?.data?.detail || cause?.message || '加载标签失败'
      throw cause
    } finally {
      loading.value = false
    }
  }

  async function create(data: CreateUserTag): Promise<UserTag> {
    if (!auth.isReal) {
      const now = new Date().toISOString()
      const tag: UserTag = { id: `visual-${Date.now()}`, user_id: auth.user?.id || 'visitor', normalized_name: data.name.trim().toLocaleLowerCase(), sort: data.sort ?? tags.value.length * 10, enabled: data.enabled ?? true, version: 1, created_at: now, updated_at: now, deleted_at: null, icon: data.icon, color: data.color, ...data }
      tags.value.push(tag)
      return tag
    }
    const tag = await userTagsApi.create(data)
    tags.value.push(tag)
    return tag
  }

  async function update(id: string, data: UpdateUserTag): Promise<UserTag> {
    const index = tags.value.findIndex(tag => tag.id === id)
    if (index < 0) throw new Error('Tag not found')
    const tag = auth.isReal ? await userTagsApi.update(id, data) : { ...tags.value[index], ...data, updated_at: new Date().toISOString() }
    tags.value[index] = tag
    return tag
  }

  async function remove(id: string): Promise<void> {
    if (auth.isReal) await userTagsApi.delete(id)
    tags.value = tags.value.filter(tag => tag.id !== id)
  }

  async function reorder(scope: UserTagScope, ids: string[]): Promise<void> {
    const scopedIds = new Set(tags.value.filter(tag => tag.scope === scope).map(tag => tag.id))
    await Promise.all(ids.filter(id => scopedIds.has(id)).map((id, index) => update(id, { sort: index * 10 })))
  }

  watch(() => auth.user?.id, (userId, previous) => {
    if (userId !== previous) clear()
    if (userId) void fetchAll()
  })

  return { tags, activeTags, loading, error, loadedUserId, byScope, fetchAll, create, update, remove, reorder, clear }
})
