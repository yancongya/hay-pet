import { defineStore, getActivePinia } from 'pinia'
import { ref, computed, onScopeDispose, watch } from 'vue'
import { petsApi, type Pet, type CreatePetRequest, type UpdatePetRequest } from '@/api/pets'
import { MOCK_PETS } from '@/mock/data'

// 演示模式判断
function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || 
         localStorage.getItem('access_token') === 'demo-token'
}

export const usePetStore = defineStore('pet', () => {
  const pinia = getActivePinia()!
  const authState = () => pinia.state.value.auth
  const currentToken = (): string | null => authState()?.token !== undefined
    ? authState()!.token
    : localStorage.getItem('access_token') ?? null
  const currentMode = () => authState()?.authMode ??
    (currentToken() === 'demo-token' ? 'demo' : currentToken() ? 'real' : 'none')
  const pets = ref<Pet[]>(isDemoMode() ? structuredClone(MOCK_PETS) : [])
  const activePetId = ref<string | null>(null)
  const loading = ref(false)
  const error = ref<string | null>(null)
  let sessionToken = currentToken()
  let sessionUserId = authState()?.user?.id
  let sessionMode = currentMode()
  let sessionGeneration = 0
  let sequence = 0
  let latestRequest = 0
  let latestFetch = 0
  let mutationGeneration = 0
  const latestMutation = new Map<string, number>()
  let preferredActivePetId = localStorage.getItem('activePetId')

  // A persisted real-account selection is only a hint until its list is verified.
  if (isDemoMode()) {
    activePetId.value = pets.value.find(pet => pet.id === preferredActivePetId)?.id ?? pets.value[0]?.id ?? null
  }

  function syncSession() {
    const token = currentToken()
    const userId = authState()?.user?.id
    const mode = currentMode()
    if (token === sessionToken && userId === sessionUserId && mode === sessionMode) return
    const sameAccount = userId && (userId === sessionUserId || (!sessionUserId && token === sessionToken))
    preferredActivePetId = token && sameAccount && mode === 'real' && sessionMode === 'real'
      ? activePetId.value ?? preferredActivePetId
      : null
    sessionToken = token
    sessionUserId = userId
    sessionMode = mode
    sessionGeneration++
    latestRequest = ++sequence
    latestFetch = 0
    latestMutation.clear()
    pets.value = mode === 'demo' && token === 'demo-token' ? structuredClone(MOCK_PETS) : []
    activePetId.value = null
    loading.value = false
    error.value = null
    localStorage.removeItem('activePetId')
    localStorage.removeItem('pets')
    if (pets.value[0]) setActivePet(pets.value[0].id)
  }

  watch([currentToken, () => authState()?.user?.id, currentMode], syncSession, { flush: 'sync' })
  onScopeDispose(() => { sessionGeneration++ })

  function captureSession() {
    syncSession()
    const generation = sessionGeneration
    const token = sessionToken
    return () => {
      syncSession()
      return generation === sessionGeneration && token === sessionToken && token === localStorage.getItem('access_token')
    }
  }

  function beginRequest() {
    const isCurrent = captureSession()
    if (!isCurrent() || !sessionToken || isDemoMode() || (authState() && sessionMode !== 'real')) return null
    const request = ++sequence
    latestRequest = request
    loading.value = true
    error.value = null
    return { request, isCurrent, isLatest: () => isCurrent() && latestRequest === request }
  }

  const currentPet = computed(() =>
    pets.value.find((p) => p.id === activePetId.value) || null
  )

  const hasPets = computed(() => pets.value.length > 0)

  function setActivePet(id: string) {
    syncSession()
    activePetId.value = id || null
    preferredActivePetId = activePetId.value
    if (id) localStorage.setItem('activePetId', id)
    else localStorage.removeItem('activePetId')
  }

  function reconcileActivePet() {
    const preferred = activePetId.value ?? preferredActivePetId
    setActivePet(pets.value.find(pet => pet.id === preferred)?.id ?? pets.value[0]?.id ?? '')
  }

  async function refreshPets(): Promise<boolean> {
    const request = beginRequest()
    if (!request) return false
    latestFetch = request.request
    const mutations = mutationGeneration
    const canApply = () => request.isCurrent() && latestFetch === request.request && mutations === mutationGeneration
    try {
      const data = await petsApi.list()
      if (!canApply()) return false
      pets.value = data
      reconcileActivePet()
      return true
    } catch (err: any) {
      if (canApply() && request.isLatest()) error.value = err?.message || '获取宠物列表失败'
      return false
    } finally {
      if (request.isLatest()) loading.value = false
    }
  }

  async function addPet(pet: CreatePetRequest) {
    syncSession()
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
    const request = beginRequest()
    if (!request) return null
    try {
      const data = await petsApi.create(pet)
      if (!request.isCurrent()) return null
      mutationGeneration++
      pets.value = [...pets.value.filter(pet => pet.id !== data.id), data]
      if (!activePetId.value) setActivePet(data.id)
      return data
    } catch (cause) {
      if (request.isCurrent()) throw cause
      return null
    } finally {
      if (request.isLatest()) loading.value = false
    }
  }

  async function updatePet(id: string, data: UpdatePetRequest) {
    syncSession()
    if (isDemoMode()) {
      const index = pets.value.findIndex((p) => p.id === id)
      if (index !== -1) {
        pets.value[index] = { ...pets.value[index], ...data, updated_at: new Date().toISOString() }
        return pets.value[index]
      }
      return null
    }
    const request = beginRequest()
    if (!request) return null
    latestMutation.set(id, request.request)
    const canApply = () => request.isCurrent() && latestMutation.get(id) === request.request
    try {
      const result = await petsApi.update(id, data)
      if (!canApply()) return null
      if (result.id !== id) throw new Error('Pet response identity mismatch')
      mutationGeneration++
      const index = pets.value.findIndex((p) => p.id === id)
      if (index !== -1) pets.value[index] = { ...pets.value[index], ...result }
      return result
    } catch (cause) {
      if (canApply()) throw cause
      return null
    } finally {
      if (request.isLatest()) loading.value = false
    }
  }

  async function deletePet(id: string) {
    syncSession()
    if (isDemoMode()) {
      pets.value = pets.value.filter((p) => p.id !== id)
      if (activePetId.value === id) {
        setActivePet(pets.value[0]?.id || '')
      }
      return
    }
    const request = beginRequest()
    if (!request) return
    latestMutation.set(id, request.request)
    const canApply = () => request.isCurrent() && latestMutation.get(id) === request.request
    try {
      await petsApi.delete(id)
      if (!canApply()) return
      mutationGeneration++
      pets.value = pets.value.filter((p) => p.id !== id)
      if (activePetId.value === id) reconcileActivePet()
    } catch (cause) {
      if (canApply()) throw cause
    } finally {
      if (request.isLatest()) loading.value = false
    }
  }

  function reorderPets(fromIndex: number, toIndex: number) {
    syncSession()
    if (fromIndex < 0 || toIndex < 0 || fromIndex >= pets.value.length || toIndex >= pets.value.length) return
    const list = [...pets.value]
    const [moved] = list.splice(fromIndex, 1)
    list.splice(toIndex, 0, moved)
    mutationGeneration++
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
