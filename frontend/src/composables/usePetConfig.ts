import { computed, onScopeDispose, ref, watch } from 'vue'
import { defineStore, storeToRefs } from 'pinia'
import { petConfigApi, type PetConfig } from '@/api/petConfig'
import { isDemoMode } from '@/api/client'
import { useAuthStore } from '@/stores/auth'
import { PET_TYPES, PARROT_BREEDS, OTHER_PET_BREEDS } from '@/config/pet-types'
import { getColorsForBreed } from '@/config/parrot-colors'
import { setBreedLookupConfig } from '@/utils/breedLookup'
import {
  taxonomyColor,
  taxonomyIcon,
  taxonomyItems,
  taxonomyLabel,
  type TaxonomyGroup,
} from '@/utils/taxonomyLookup'

export interface ConfigOption {
  value: string
  label: string
}

const usePetConfigStore = defineStore('petConfig', () => {
  const auth = useAuthStore()
  const config = ref<PetConfig | null>(null)
  const loading = ref(false)
  const loaded = ref(false)
  const error = ref<string | null>(null)
  let generation = 0
  let sequence = 0
  let pending: Promise<void> | null = null
  let requested = false
  let disposed = false

  function clear() {
    generation++
    sequence++
    pending = null
    config.value = null
    loading.value = false
    loaded.value = false
    error.value = null
    setBreedLookupConfig(null)
  }

  function canLoad() {
    return !disposed && auth.isReal && !!auth.user?.id && !!auth.token &&
      auth.token === localStorage.getItem('access_token') && !isDemoMode()
  }

  async function loadPetConfig(force = false): Promise<void> {
    requested = true
    if (!canLoad()) {
      clear()
      return
    }
    if (!force && pending) return pending
    if (!force && loaded.value) return
    const session = generation
    const request = ++sequence
    const userId = auth.user?.id
    const token = auth.token
    const mode = auth.authMode
    const isLatest = () => session === generation && request === sequence && canLoad() &&
      userId === auth.user?.id && token === auth.token && mode === auth.authMode
    loading.value = true
    error.value = null
    pending = (async () => {
      try {
        await Promise.resolve()
        if (!isLatest()) return
        const result = await petConfigApi.getEffective()
        if (!isLatest()) return
        config.value = result
        setBreedLookupConfig(config.value)
        loaded.value = true
      } catch (cause: unknown) {
        if (!isLatest()) return
        error.value = cause instanceof Error ? cause.message : String(cause)
        loaded.value = false
      } finally {
        if (session === generation && request === sequence) {
          if (!canLoad()) clear()
          else {
            loading.value = false
            pending = null
          }
        }
      }
    })()
    return pending
  }

  function invalidateSession() {
    clear()
    const session = generation
    // Auth actions update multiple fields; fetch only for their final session.
    void Promise.resolve().then(() => {
      if (session === generation && requested && canLoad()) return loadPetConfig()
    })
  }

  watch([() => auth.user?.id, () => auth.token, () => auth.authMode], invalidateSession, { flush: 'sync' })
  onScopeDispose(auth.$onAction(({ name, after }) => {
    if (name !== 'login' && name !== 'register') return
    after(() => {
      // A successful relogin may return the same user ID and token.
      if (!disposed) invalidateSession()
    })
  }, true))
  onScopeDispose(() => {
    disposed = true
    clear()
  })
  clear()

  return { config, loading, loaded, error, loadPetConfig }
})

function fallbackTypeOptions(): ConfigOption[] {
  const labels: Record<string, string> = {
    parrot: '鹦鹉',
    cat: '猫',
    dog: '狗',
    fish: '鱼',
    rabbit: '兔子',
    hamster: '仓鼠',
    other: '其他',
  }
  return PET_TYPES.map(item => ({
    value: item.value,
    label: labels[item.value] || item.value,
  }))
}

function fallbackBreedOptions(type: string): ConfigOption[] {
  if (type === 'parrot') {
    const labels: Record<string, string> = {
      budgerigar: '虎皮鹦鹉',
      cockatiel: '玄凤鹦鹉',
      lovebird: '牡丹鹦鹉',
      sun_conure: '小太阳鹦鹉',
      monk_parakeet: '和尚鹦鹉',
      eclectus: '折衷鹦鹉',
      ringneck: '环颈鹦鹉',
      conure: '锥尾鹦鹉',
      african_grey: '非洲灰鹦鹉',
      amazon: '亚马逊鹦鹉',
      cockatoo: '凤头鹦鹉',
      macaw: '金刚鹦鹉',
    }
    return PARROT_BREEDS.map(item => ({
      value: item.value,
      label: labels[item.value] || item.value,
    }))
  }
  return (OTHER_PET_BREEDS[type] || []).map(item => ({ value: item, label: item }))
}

function fallbackColorOptions(type: string, breed?: string): ConfigOption[] {
  if (type !== 'parrot' || !breed) return []
  return getColorsForBreed(breed).map(item => ({
    value: item.value,
    label: item.value,
  }))
}

export function usePetConfig() {
  const store = usePetConfigStore()
  const { config, loading, loaded, error } = storeToRefs(store)
  const { loadPetConfig } = store
  const expenseCategories = computed(() => taxonomyItems(config.value, 'expense'))
  const eventTypes = computed(() => taxonomyItems(config.value, 'event'))
  const photoTags = computed(() => taxonomyItems(config.value, 'photo_tags'))

  const typeOptions = computed<ConfigOption[]>(() => {
    const types = config.value?.types || []
    if (!types.length) return fallbackTypeOptions()
    return types
      .filter(item => item.enabled !== false)
      .map(item => ({
        value: String(item.id),
        label: String(item.label || item.id),
      }))
  })

  function breedOptionsForType(type: string): ConfigOption[] {
    const breeds = config.value?.breeds || []
    if (!breeds.length) return fallbackBreedOptions(type)
    return breeds
      .filter(item => item.enabled !== false && item.type === type)
      .map(item => ({
        value: String(item.id),
        label: String(item.label || item.id),
      }))
  }

  function colorOptionsForBreed(type: string, breed?: string): ConfigOption[] {
    const colors = config.value?.colors || []
    const breedConfig = (config.value?.breeds || []).find(item => item.id === breed)
    if (!colors.length) return fallbackColorOptions(type, breed)
    const allowed = Array.isArray(breedConfig?.colors) ? new Set(breedConfig.colors) : null
    return colors
      .filter(item => !allowed || allowed.has(item.id))
      .map(item => ({
        value: String(item.id),
        label: String(item.label || item.id),
      }))
  }

  function getTypeLabel(type: string): string {
    return typeOptions.value.find(item => item.value === type)?.label || type
  }

  function getBreedLabel(type: string, breed?: string): string {
    if (!breed) return ''
    return breedOptionsForType(type).find(item => item.value === breed)?.label || breed
  }

  function getColorLabel(type: string, breed: string | undefined, color?: string): string {
    if (!color) return ''
    return colorOptionsForBreed(type, breed).find(item => item.value === color)?.label || color
  }

  function taxonomyOptions(group: TaxonomyGroup) {
    return taxonomyItems(config.value, group)
  }

  function getTaxonomyLabel(group: TaxonomyGroup, value: string): string {
    return taxonomyLabel(config.value, group, value)
  }

  function getTaxonomyColor(group: TaxonomyGroup, value: string): string {
    return taxonomyColor(config.value, group, value)
  }

  function getTaxonomyIcon(group: TaxonomyGroup, value: string): string {
    return taxonomyIcon(config.value, group, value)
  }

  return {
    config,
    loading,
    loaded,
    error,
    typeOptions,
    expenseCategories,
    eventTypes,
    photoTags,
    loadPetConfig,
    breedOptionsForType,
    colorOptionsForBreed,
    getTypeLabel,
    getBreedLabel,
    getColorLabel,
    taxonomyOptions,
    getTaxonomyLabel,
    getTaxonomyColor,
    getTaxonomyIcon,
    getExpenseCategoryLabel: (value: string) => getTaxonomyLabel('expense', value),
    getExpenseCategoryColor: (value: string) => getTaxonomyColor('expense', value),
    getExpenseCategoryIcon: (value: string) => getTaxonomyIcon('expense', value),
    getEventTypeLabel: (value: string) => getTaxonomyLabel('event', value),
    getEventTypeColor: (value: string) => getTaxonomyColor('event', value),
    getEventTypeIcon: (value: string) => getTaxonomyIcon('event', value),
    getPhotoTagLabel: (value: string) => getTaxonomyLabel('photo_tags', value),
    getPhotoTagColor: (value: string) => getTaxonomyColor('photo_tags', value),
    getPhotoTagIcon: (value: string) => getTaxonomyIcon('photo_tags', value),
  }
}
