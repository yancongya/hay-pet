import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { petsApi, type Pet, type CreatePetRequest, type UpdatePetRequest } from '@/api/pets'
import { MOCK_PETS, MOCK_USER } from '@/mock/data'

// 演示模式判断
function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || 
         localStorage.getItem('access_token') === 'demo-token'
}

export const usePetStore = defineStore('pet', () => {
  const pets = ref<Pet[]>(isDemoMode() ? MOCK_PETS : [])
  const activePetId = ref<string | null>(
    localStorage.getItem('activePetId') || (isDemoMode() ? MOCK_PETS[0]?.id : null)
  )
  const loading = ref(false)
  const error = ref<string | null>(null)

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
      if (!activePetId.value && data.length > 0) {
        setActivePet(data[0].id)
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
  }
})
