import { computed } from 'vue'
import type { UserTagScope } from '@/api/userTags'
import { usePetConfig } from '@/composables/usePetConfig'
import { useUserTagsStore } from '@/stores/userTags'
import { resolveScopedTag } from '@/utils/userTagResolver'

export function useUserTags(scope: UserTagScope) {
  const store = useUserTagsStore()
  const petConfig = usePetConfig()
  const tags = store.byScope(scope)
  const allTags = store.byScope(scope, true)
  const resolve = (value: string) => resolveScopedTag(scope, value, store.activeTags, petConfig.config.value)
  return { store, tags, allTags, resolve, load: store.fetchAll, create: store.create, update: store.update, remove: store.remove, loading: computed(() => store.loading) }
}
