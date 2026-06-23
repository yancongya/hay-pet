import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { usePetStore } from './pet'
import { MOCK_PHOTOS } from '@/mock/data'

export interface Photo {
  id: string
  pet_id: string
  name: string
  url: string
  type: 'image' | 'video'
  created_at: string
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

export const usePhotosStore = defineStore('photos', () => {
  const photos = ref<Photo[]>([])
  const loading = ref(false)
  const petStore = usePetStore()

  const currentPhotos = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    const demoData = (MOCK_PHOTOS[petId] || []).map(p => ({ ...p, pet_id: petId }))
    return isDemoMode() ? demoData : photos.value.filter(p => p.pet_id === petId)
  })

  return { photos, currentPhotos, loading }
})
