import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import type { Pet } from '@/api/pets'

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
  const activePetId = ref<string | null>(
    localStorage.getItem('activePetId') || (DEV_MODE ? MOCK_PETS[0]?.id : null)
  )
  const loading = ref(false)
  const error = ref<string | null>(null)

  // 当前宠物 (派生值，类似 BeeCount 的 currentLedger)
  const currentPet = computed(() =>
    pets.value.find((p) => p.id === activePetId.value) || null
  )

  // 是否有宠物
  const hasPets = computed(() => pets.value.length > 0)

  // 切换宠物 (类似 BeeCount 的 setActiveLedgerId)
  function setActivePet(id: string) {
    activePetId.value = id
    localStorage.setItem('activePetId', id)
  }

  // 刷新宠物列表 (类似 BeeCount 的 refreshLedgers)
  async function refreshPets() {
    if (DEV_MODE) return
    loading.value = true
    try {
      // TODO: 调用 API 获取宠物列表
      // const data = await petsApi.list()
      // pets.value = data
    } catch (err: any) {
      error.value = err.message || '获取宠物列表失败'
    } finally {
      loading.value = false
    }
  }

  async function addPet(pet: Omit<Pet, 'id' | 'created_at' | 'updated_at'>) {
    if (DEV_MODE) {
      const newPet: Pet = {
        id: `pet-${Date.now()}`,
        ...pet,
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      }
      pets.value.push(newPet)
      if (!activePetId.value) {
        setActivePet(newPet.id)
      }
      return newPet
    }
    // TODO: 调用 API 创建宠物
    return null
  }

  async function updatePet(id: string, data: Partial<Pet>) {
    if (DEV_MODE) {
      const index = pets.value.findIndex((p) => p.id === id)
      if (index !== -1) {
        pets.value[index] = { ...pets.value[index], ...data, updated_at: new Date().toISOString() }
        return pets.value[index]
      }
      return null
    }
    // TODO: 调用 API 更新宠物
    return null
  }

  async function deletePet(id: string) {
    if (DEV_MODE) {
      pets.value = pets.value.filter((p) => p.id !== id)
      if (activePetId.value === id) {
        setActivePet(pets.value[0]?.id || '')
      }
      return
    }
    // TODO: 调用 API 删除宠物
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
