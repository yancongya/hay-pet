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
  /** 来源: manual = 手动上传, record = 记录附件 */
  source: 'manual' | 'record'
  /** 关联的记录 ID (source='record' 时) */
  record_id?: string
  /** 关联的记录类型 (source='record' 时) */
  record_type?: 'weight' | 'expense' | 'event'
  /** 分类标签 */
  category?: string
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

export const usePhotosStore = defineStore('photos', () => {
  const photos = ref<Photo[]>([])
  const loading = ref(false)
  const petStore = usePetStore()

  // 当前宠物的所有照片 (手动 + 记录附件)
  const currentPhotos = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    const demoData = (MOCK_PHOTOS[petId] || []).map(p => ({ ...p, pet_id: petId }))
    return isDemoMode() ? demoData : photos.value.filter(p => p.pet_id === petId)
  })

  // 手动上传的照片
  const manualPhotos = computed(() => currentPhotos.value.filter(p => p.source === 'manual'))

  // 来自记录的照片
  const recordPhotos = computed(() => currentPhotos.value.filter(p => p.source === 'record'))

  // 按分类分组
  const byCategory = computed(() => {
    const groups: Record<string, Photo[]> = {}
    currentPhotos.value.forEach(photo => {
      const cat = photo.category || 'uncategorized'
      if (!groups[cat]) groups[cat] = []
      groups[cat].push(photo)
    })
    return groups
  })

  // 按月分组
  const byMonth = computed(() => {
    const groups: Record<string, Photo[]> = {}
    currentPhotos.value.forEach(photo => {
      const month = photo.created_at.slice(0, 7) // YYYY-MM
      if (!groups[month]) groups[month] = []
      groups[month].push(photo)
    })
    return groups
  })

  // 照片总数
  const totalCount = computed(() => currentPhotos.value.length)

  // 本月照片数
  const thisMonthCount = computed(() => {
    const now = new Date()
    const thisMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`
    return currentPhotos.value.filter(p => p.created_at.startsWith(thisMonth)).length
  })

  // 添加照片
  async function addPhoto(photo: Omit<Photo, 'id' | 'pet_id' | 'created_at'>): Promise<Photo | null> {
    const petId = petStore.activePetId
    if (!petId) return null

    const newPhoto: Photo = {
      ...photo,
      id: `p-${Date.now()}`,
      pet_id: petId,
      created_at: new Date().toISOString(),
    }

    if (isDemoMode()) {
      photos.value.unshift(newPhoto)
      return newPhoto
    }

    // TODO: 调用 API
    photos.value.unshift(newPhoto)
    return newPhoto
  }

  // 从记录同步图片
  async function syncFromRecord(params: {
    record_id: string
    record_type: 'weight' | 'expense' | 'event'
    images: string[]
    category?: string
  }): Promise<void> {
    for (const url of params.images) {
      await addPhoto({
        name: `${params.record_type} record`,
        url,
        type: 'image',
        source: 'record',
        record_id: params.record_id,
        record_type: params.record_type,
        category: params.category,
      })
    }
  }

  // 删除照片
  async function deletePhoto(id: string): Promise<boolean> {
    if (isDemoMode()) {
      photos.value = photos.value.filter(p => p.id !== id)
      return true
    }

    // TODO: 调用 API
    photos.value = photos.value.filter(p => p.id !== id)
    return true
  }

  return {
    photos,
    currentPhotos,
    manualPhotos,
    recordPhotos,
    byCategory,
    byMonth,
    totalCount,
    thisMonthCount,
    loading,
    addPhoto,
    syncFromRecord,
    deletePhoto,
  }
})
