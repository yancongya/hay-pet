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
  /** 标签数组 */
  tags: string[]
  /** 收藏标记 */
  is_favorite: boolean
  /** 实际拍摄时间 (区别于上传时间) */
  taken_at?: string
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

export const usePhotosStore = defineStore('photos', () => {
  const photos = ref<Photo[]>([])
  const loading = ref(false)
  const petStore = usePetStore()

  const searchQuery = ref('')
  const filterSource = ref<'all' | 'manual' | 'record'>('all')
  const filterTag = ref('')
  const customTags = ref<string[]>([])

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

  // 所有唯一标签
  const allTags = computed(() => {
    const tagSet = new Set<string>()
    currentPhotos.value.forEach(p => p.tags?.forEach(t => tagSet.add(t)))
    return Array.from(tagSet).sort()
  })

  // 过滤后的照片
  const filteredPhotos = computed(() => {
    let result = currentPhotos.value
    if (filterSource.value !== 'all') result = result.filter(p => p.source === filterSource.value)
    if (filterTag.value) result = result.filter(p => p.tags?.includes(filterTag.value))
    if (searchQuery.value) {
      const q = searchQuery.value.toLowerCase()
      result = result.filter(p =>
        p.name.toLowerCase().includes(q) ||
        p.tags?.some(t => t.toLowerCase().includes(q)),
      )
    }
    return result
  })

  // 收藏的照片
  const favoritePhotos = computed(() => currentPhotos.value.filter(p => p.is_favorite))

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

  // 从记录同步图片 (自动标签)
  async function syncFromRecord(params: {
    record_id: string
    record_type: 'weight' | 'expense' | 'event'
    images: string[]
    category?: string
  }): Promise<void> {
    const autoTags: string[] = []

    if (params.record_type === 'weight') autoTags.push('体重记录')
    if (params.record_type === 'expense') autoTags.push('花费记录')
    if (params.record_type === 'event') autoTags.push('事件记录')

    if (params.category) {
      autoTags.push(params.category)
      if (params.category.includes('疫苗') || params.category.includes('体检') ||
          params.category.includes('驱虫') || params.category.includes('医疗')) {
        autoTags.push('医疗')
      }
    }

    for (const url of params.images) {
      await addPhoto({
        name: `${params.record_type} record`,
        url,
        type: 'image',
        source: 'record',
        record_id: params.record_id,
        record_type: params.record_type,
        category: params.category,
        tags: autoTags,
        is_favorite: false,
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

  // 切换收藏
  async function toggleFavorite(id: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    if (photo) photo.is_favorite = !photo.is_favorite
  }

  // 添加标签
  async function addTagToPhoto(id: string, tag: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    if (photo && !photo.tags.includes(tag)) photo.tags.push(tag)
  }

  // 移除标签
  async function removeTagFromPhoto(id: string, tag: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    if (photo) photo.tags = photo.tags.filter(t => t !== tag)
  }

  // 添加自定义标签
  function addCustomTag(tag: string): void {
    if (!customTags.value.includes(tag)) customTags.value.push(tag)
  }

  // 移除自定义标签
  function removeCustomTag(tag: string): void {
    customTags.value = customTags.value.filter(t => t !== tag)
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
    searchQuery,
    filterSource,
    filterTag,
    customTags,
    allTags,
    filteredPhotos,
    favoritePhotos,
    addPhoto,
    syncFromRecord,
    deletePhoto,
    toggleFavorite,
    addTagToPhoto,
    removeTagFromPhoto,
    addCustomTag,
    removeCustomTag,
  }
})
