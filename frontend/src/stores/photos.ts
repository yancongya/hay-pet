import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { usePetStore } from './pet'
import { MOCK_PHOTOS } from '@/mock/data'
import { getTagColor } from '@/utils/tagColors'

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

/** 标签信息（含颜色和计数） */
export interface TagInfo {
  name: string
  color: string
  count: number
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
  const filterTags = ref<string[]>([])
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

  // 标签颜色映射 (用户自定义颜色覆盖)
  const tagColorOverrides = ref<Map<string, string>>(new Map())

  // 所有唯一标签
  const allTags = computed(() => {
    const tagSet = new Set<string>()
    currentPhotos.value.forEach(p => p.tags?.forEach(t => tagSet.add(t)))
    return Array.from(tagSet).sort()
  })

  // 标签信息（含颜色和计数）
  const tagsWithInfo = computed<TagInfo[]>(() => {
    const countMap = new Map<string, number>()
    currentPhotos.value.forEach(p => {
      p.tags?.forEach(t => {
        countMap.set(t, (countMap.get(t) || 0) + 1)
      })
    })
    return allTags.value.map(name => ({
      name,
      color: tagColorOverrides.value.get(name) || getTagColor(name),
      count: countMap.get(name) || 0,
    }))
  })

  // 获取标签颜色
  function getTagColorFromStore(tagName: string): string {
    return tagColorOverrides.value.get(tagName) || getTagColor(tagName)
  }

  // 过滤后的照片
  const filteredPhotos = computed(() => {
    let result = currentPhotos.value
    if (filterSource.value !== 'all') result = result.filter(p => p.source === filterSource.value)
    if (filterTags.value.length > 0) {
      result = result.filter(p => filterTags.value.some(tag => p.tags?.includes(tag)))
    }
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

  // 重命名标签（更新所有照片中的标签名）
  function renameTag(oldName: string, newName: string): void {
    if (!oldName || !newName || oldName === newName) return
    currentPhotos.value.forEach(photo => {
      const idx = photo.tags.indexOf(oldName)
      if (idx !== -1) {
        photo.tags[idx] = newName
      }
    })
    // 更新颜色覆盖
    const color = tagColorOverrides.value.get(oldName)
    if (color) {
      tagColorOverrides.value.delete(oldName)
      tagColorOverrides.value.set(newName, color)
    }
    // 更新自定义标签
    const customIdx = customTags.value.indexOf(oldName)
    if (customIdx !== -1) {
      customTags.value[customIdx] = newName
    }
  }

  // 设置标签颜色
  function setTagColor(tagName: string, color: string): void {
    tagColorOverrides.value.set(tagName, color)
  }

  // 切换标签选择状态（多选，支持取消）
  function toggleTag(tag: string): void {
    const index = filterTags.value.indexOf(tag)
    if (index === -1) {
      filterTags.value.push(tag)
    } else {
      filterTags.value.splice(index, 1)
    }
  }

  // 清除所有标签筛选
  function clearTagFilter(): void {
    filterTags.value = []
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
    filterTags,
    customTags,
    allTags,
    tagsWithInfo,
    filteredPhotos,
    favoritePhotos,
    tagColorOverrides,
    getTagColorFromStore,
    addPhoto,
    syncFromRecord,
    deletePhoto,
    toggleFavorite,
    addTagToPhoto,
    removeTagFromPhoto,
    addCustomTag,
    removeCustomTag,
    renameTag,
    setTagColor,
    toggleTag,
    clearTagFilter,
  }
})
