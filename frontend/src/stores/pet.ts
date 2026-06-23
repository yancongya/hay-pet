import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { petsApi, type Pet, type CreatePetRequest, type UpdatePetRequest } from '@/api/pets'

export const usePetStore = defineStore('pet', () => {
  const pets = ref<Pet[]>([])
  const currentPetId = ref<string | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)

  const currentPet = computed(() =>
    pets.value.find((p) => p.id === currentPetId.value)
  )

  const hasPets = computed(() => pets.value.length > 0)

  async function fetchPets() {
    loading.value = true
    error.value = null
    try {
      const data = await petsApi.list()
      pets.value = data
      if (!currentPetId.value && data.length > 0) {
        currentPetId.value = data[0].id
      }
    } catch (err: any) {
      error.value = err.response?.data?.detail || '获取宠物列表失败'
    } finally {
      loading.value = false
    }
  }

  async function addPet(pet: CreatePetRequest) {
    loading.value = true
    error.value = null
    try {
      const data = await petsApi.create(pet)
      pets.value.push(data)
      if (!currentPetId.value) {
        currentPetId.value = data.id
      }
      return data
    } catch (err: any) {
      error.value = err.response?.data?.detail || '创建宠物失败'
      throw err
    } finally {
      loading.value = false
    }
  }

  async function updatePet(id: string, pet: UpdatePetRequest) {
    loading.value = true
    error.value = null
    try {
      const data = await petsApi.update(id, pet)
      const index = pets.value.findIndex((p) => p.id === id)
      if (index !== -1) {
        pets.value[index] = { ...pets.value[index], ...data }
      }
      return data
    } catch (err: any) {
      error.value = err.response?.data?.detail || '更新宠物失败'
      throw err
    } finally {
      loading.value = false
    }
  }

  async function deletePet(id: string) {
    loading.value = true
    error.value = null
    try {
      await petsApi.delete(id)
      pets.value = pets.value.filter((p) => p.id !== id)
      if (currentPetId.value === id) {
        currentPetId.value = pets.value[0]?.id || null
      }
    } catch (err: any) {
      error.value = err.response?.data?.detail || '删除宠物失败'
      throw err
    } finally {
      loading.value = false
    }
  }

  function setCurrentPet(id: string) {
    currentPetId.value = id
  }

  function clearError() {
    error.value = null
  }

  return {
    pets,
    currentPetId,
    currentPet,
    hasPets,
    loading,
    error,
    fetchPets,
    addPet,
    updatePet,
    deletePet,
    setCurrentPet,
    clearError,
  }
})
