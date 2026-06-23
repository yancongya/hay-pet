import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { petsApi, type Pet, type CreatePetRequest, type UpdatePetRequest } from '@/api/pets'

// 开发模式：使用模拟数据
const DEV_MODE = true

const MOCK_PETS: Pet[] = [
  {
    id: 'pet-001',
    name: '小白',
    type: 'cat',
    species: '英国短毛猫',
    birth_date: '2022-03-15',
    gender: 'male',
    avatar_url: '',
    notes: '很乖的蓝猫',
    created_at: '2024-01-01T00:00:00Z',
    updated_at: '2024-01-01T00:00:00Z',
  },
  {
    id: 'pet-002',
    name: '旺财',
    type: 'dog',
    species: '金毛寻回犬',
    birth_date: '2021-08-20',
    gender: 'male',
    avatar_url: '',
    notes: '活泼好动',
    created_at: '2024-01-01T00:00:00Z',
    updated_at: '2024-01-01T00:00:00Z',
  },
  {
    id: 'pet-003',
    name: '小花',
    type: 'cat',
    species: '布偶猫',
    birth_date: '2023-01-10',
    gender: 'female',
    avatar_url: '',
    notes: '粘人的小公主',
    created_at: '2024-01-01T00:00:00Z',
    updated_at: '2024-01-01T00:00:00Z',
  },
]

export const usePetStore = defineStore('pet', () => {
  const pets = ref<Pet[]>(DEV_MODE ? MOCK_PETS : [])
  const currentPetId = ref<string | null>(DEV_MODE ? MOCK_PETS[0]?.id : null)
  const loading = ref(false)
  const error = ref<string | null>(null)

  const currentPet = computed(() =>
    pets.value.find((p) => p.id === currentPetId.value)
  )

  const hasPets = computed(() => pets.value.length > 0)

  async function fetchPets() {
    if (DEV_MODE) return
    loading.value = true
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
    if (DEV_MODE) {
      const newPet: Pet = {
        id: `pet-${Date.now()}`,
        ...pet,
        gender: pet.gender || 'unknown',
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      }
      pets.value.push(newPet)
      if (!currentPetId.value) {
        currentPetId.value = newPet.id
      }
      return newPet
    }
    loading.value = true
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
    if (DEV_MODE) {
      const index = pets.value.findIndex((p) => p.id === id)
      if (index !== -1) {
        pets.value[index] = { ...pets.value[index], ...pet, updated_at: new Date().toISOString() }
        return pets.value[index]
      }
      return null
    }
    loading.value = true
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
    if (DEV_MODE) {
      pets.value = pets.value.filter((p) => p.id !== id)
      if (currentPetId.value === id) {
        currentPetId.value = pets.value[0]?.id || null
      }
      return
    }
    loading.value = true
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
    pets, currentPetId, currentPet, hasPets, loading, error,
    fetchPets, addPet, updatePet, deletePet, setCurrentPet, clearError,
  }
})
