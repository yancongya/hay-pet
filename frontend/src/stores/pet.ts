import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { petsApi, type Pet, type CreatePetRequest, type UpdatePetRequest } from '@/api/pets'
import { MOCK_PETS } from '@/mock/data'

// 演示模式判断
function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || 
         localStorage.getItem('access_token') === 'demo-token'
}

export const usePetStore = defineStore('pet', () => {
  const pets = ref<Pet[]>(isDemoMode() ? MOCK_PETS : [])
  const activePetId = ref<string | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)

  // 初始化 activePetId（延迟判断，避免 mock ID 残留）
  function initActivePet() {
    const stored = localStorage.getItem('activePetId')
    if (stored && !stored.startsWith('pet-')) {
      activePetId.value = stored
    } else if (isDemoMode() && MOCK_PETS[0]) {
      activePetId.value = MOCK_PETS[0].id
    } else {
      activePetId.value = null
    }
  }
  initActivePet()

  const currentPet = computed(() =>
    pets.value.find((p) => p.id === activePetId.value) || null
  )

  const hasPets = computed(() => pets.value.length > 0)

  function setActivePet(id: string) {
    activePetId.value = id
    localStorage.setItem('activePetId', id)
  }

  async function refreshPets() {
    if (isDemoMode()) return
    loading.value = true
    try {
      const data = await petsApi.list()
      pets.value = data
      // 如果 activePetId 是 mock ID 或无效，重置为第一个真实宠物
      if (data.length > 0) {
        const isValid = data.some(p => p.id === activePetId.value)
        if (!isValid) {
          setActivePet(data[0].id)
        }
      } else {
        activePetId.value = null
        localStorage.removeItem('activePetId')
      }
    } catch (err: any) {
      error.value = err.message || '获取宠物列表失败'
    } finally {
      loading.value = false
    }
  }

  async function addPet(pet: CreatePetRequest) {
    if (isDemoMode()) {
      const newPet: Pet = {
        id: `pet-${Date.now()}`,
        ...pet,
        gender: pet.gender || 'unknown',
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      }
      pets.value.push(newPet)
      if (!activePetId.value) {
        setActivePet(newPet.id)
      }
      return newPet
    }
    const data = await petsApi.create(pet)
    pets.value.push(data)
    if (!activePetId.value) {
      setActivePet(data.id)
    }
    return data
  }

  async function updatePet(id: string, data: UpdatePetRequest) {
    if (isDemoMode()) {
      const index = pets.value.findIndex((p) => p.id === id)
      if (index !== -1) {
        pets.value[index] = { ...pets.value[index], ...data, updated_at: new Date().toISOString() }
        return pets.value[index]
      }
      return null
    }
    const result = await petsApi.update(id, data)
    const index = pets.value.findIndex((p) => p.id === id)
    if (index !== -1) {
      pets.value[index] = { ...pets.value[index], ...result }
    }
    return result
  }

  async function deletePet(id: string) {
    if (isDemoMode()) {
      pets.value = pets.value.filter((p) => p.id !== id)
      if (activePetId.value === id) {
        setActivePet(pets.value[0]?.id || '')
      }
      return
    }
    await petsApi.delete(id)
    pets.value = pets.value.filter((p) => p.id !== id)
    if (activePetId.value === id) {
      setActivePet(pets.value[0]?.id || '')
    }
  }

  function reorderPets(fromIndex: number, toIndex: number) {
    const list = [...pets.value]
    const [moved] = list.splice(fromIndex, 1)
    list.splice(toIndex, 0, moved)
    pets.value = list
    localStorage.setItem('pets', JSON.stringify(list))
  }

  return {
    pets,
    activePetId,
    currentPet,
    hasPets,
    loading,
    error,
    setActivePet,
    refreshPets,
    addPet,
    updatePet,
    deletePet,
    reorderPets,
  }
})
