import { computed, ref } from 'vue'
import { petConfigApi, type PetConfig } from '@/api/petConfig'
import { PET_TYPES, PARROT_BREEDS, OTHER_PET_BREEDS } from '@/config/pet-types'
import { getColorsForBreed } from '@/config/parrot-colors'
import { setBreedLookupConfig } from '@/utils/breedLookup'

export interface ConfigOption {
  value: string
  label: string
}

const config = ref<PetConfig | null>(null)
const loading = ref(false)
const loaded = ref(false)
const error = ref<string | null>(null)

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

async function loadPetConfig(force = false) {
  if (loaded.value && !force) return
  loading.value = true
  error.value = null
  try {
    config.value = await petConfigApi.get()
    setBreedLookupConfig(config.value)
    loaded.value = true
  } catch (err: any) {
    error.value = err?.message || String(err)
    loaded.value = true
  } finally {
    loading.value = false
  }
}

export function usePetConfig() {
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

  return {
    config,
    loading,
    loaded,
    error,
    typeOptions,
    loadPetConfig,
    breedOptionsForType,
    colorOptionsForBreed,
    getTypeLabel,
    getBreedLabel,
    getColorLabel,
  }
}
