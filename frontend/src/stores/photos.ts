import { defineStore } from 'pinia'
import { ref, computed, watch } from 'vue'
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
  source: 'manual' | 'record'
  record_id?: string
  record_type?: 'weight' | 'expense' | 'event'
  category?: string
  tags: string[]
  is_favorite: boolean
  taken_at?: string
}

export interface TagInfo {
  name: string
  color: string
  count: number
}

interface AggregateResult {
  allTags: string[]
  tagsWithInfo: TagInfo[]
  byMonth: Record<string, Photo[]>
  byCategory: Record<string, Photo[]>
  favoritePhotos: Photo[]
  photoIndexMap: Map<string, number>
  totalCount: number
  thisMonthCount: number
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

function buildAggregate(photos: Photo[], tagColorOverrides: Map<string, string>): AggregateResult {
  const tagCountMap = new Map<string, number>()
  const byMonth: Record<string, Photo[]> = {}
  const byCategory: Record<string, Photo[]> = {}
  const favoritePhotos: Photo[] = []
  const photoIndexMap = new Map<string, number>()

  const now = new Date()
  const thisMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`
  let thisMonthCount = 0

  for (let i = 0; i < photos.length; i++) {
    const p = photos[i]
    photoIndexMap.set(p.id, i)

    if (p.is_favorite) favoritePhotos.push(p)

    if (p.created_at.startsWith(thisMonth)) thisMonthCount++

    const month = p.created_at.slice(0, 7)
    if (!byMonth[month]) byMonth[month] = []
    byMonth[month].push(p)

    const cat = p.category || 'uncategorized'
    if (!byCategory[cat]) byCategory[cat] = []
    byCategory[cat].push(p)

    if (p.tags) {
      for (const t of p.tags) {
        tagCountMap.set(t, (tagCountMap.get(t) || 0) + 1)
      }
    }
  }

  const allTags = Array.from(tagCountMap.keys()).sort()
  const tagsWithInfo: TagInfo[] = allTags.map(name => ({
    name,
    color: tagColorOverrides.get(name) || getTagColor(name),
    count: tagCountMap.get(name) || 0,
  }))

  return { allTags, tagsWithInfo, byMonth, byCategory, favoritePhotos, photoIndexMap, totalCount: photos.length, thisMonthCount }
}

const EMPTY_AGGREGATE: AggregateResult = {
  allTags: [],
  tagsWithInfo: [],
  byMonth: {},
  byCategory: {},
  favoritePhotos: [],
  photoIndexMap: new Map(),
  totalCount: 0,
  thisMonthCount: 0,
}

export const usePhotosStore = defineStore('photos', () => {
  const photos = ref<Photo[]>([])
  const loading = ref(false)
  const petStore = usePetStore()

  const searchQuery = ref('')
  const filterSource = ref<'all' | 'manual' | 'record'>('all')
  const filterTags = ref<string[]>([])
  const customTags = ref<string[]>([])
  const filterMonth = ref<string | null>(null)
  const filterYear = ref<number | null>(null)
  const dateRange = ref<[string, string] | null>(null)

  // Time scope: 'month' | 'quarter' | 'year' | 'all'
  const timeScope = ref<'month' | 'quarter' | 'year' | 'all'>('all')
  // Current navigation month/year (1-12)
  const currentMonth = ref(new Date().getMonth() + 1)
  const currentYear = ref(new Date().getFullYear())

  const tagColorOverrides = ref<Map<string, string>>(new Map())

  // Pagination
  const PAGE_SIZE = 30
  const pageSize = ref(PAGE_SIZE)
  const displayCount = ref(PAGE_SIZE)

  // --- Cached mock data (only remaps when pet changes) ---
  const cachedMockPetId = ref<string | null>(null)
  const cachedMockPhotos = ref<Photo[]>([])

  const currentPhotos = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []

    if (isDemoMode()) {
      if (cachedMockPetId.value !== petId) {
        cachedMockPetId.value = petId
        cachedMockPhotos.value = (MOCK_PHOTOS[petId] || []).map(p => ({ ...p, pet_id: petId }))
      }
      return cachedMockPhotos.value
    }

    return photos.value.filter(p => p.pet_id === petId)
  })

  // --- Single-pass aggregate over currentPhotos ---
  const aggregate = computed<AggregateResult>(() => {
    const list = currentPhotos.value
    if (list.length === 0) return EMPTY_AGGREGATE
    return buildAggregate(list, tagColorOverrides.value)
  })

  const allTags = computed(() => aggregate.value.allTags)
  const tagsWithInfo = computed<TagInfo[]>(() => aggregate.value.tagsWithInfo)
  const byMonth = computed(() => aggregate.value.byMonth)
  const byCategory = computed(() => aggregate.value.byCategory)
  const favoritePhotos = computed(() => aggregate.value.favoritePhotos)
  const photoIndexMap = computed(() => aggregate.value.photoIndexMap)
  const totalCount = computed(() => aggregate.value.totalCount)
  const thisMonthCount = computed(() => aggregate.value.thisMonthCount)

  // Available months for filter UI
  const months = computed(() => Object.keys(byMonth.value).sort((a, b) => b.localeCompare(a)))

  // Manual / record subsets (lazy — only computed if accessed)
  const manualPhotos = computed(() => currentPhotos.value.filter(p => p.source === 'manual'))
  const recordPhotos = computed(() => currentPhotos.value.filter(p => p.source === 'record'))

  // --- Filtered photos (includes source, tags, search, month, year, dateRange) ---
  const filteredPhotos = computed(() => {
    let result = currentPhotos.value

    if (filterSource.value !== 'all') {
      result = result.filter(p => p.source === filterSource.value)
    }

    if (filterTags.value.length > 0) {
      const tags = filterTags.value
      result = result.filter(p => tags.some(tag => p.tags?.includes(tag)))
    }

    // Time scope filtering
    if (timeScope.value === 'month') {
      const monthStr = `${currentYear.value}-${String(currentMonth.value).padStart(2, '0')}`
      result = result.filter(p => p.created_at.startsWith(monthStr))
    } else if (timeScope.value === 'quarter') {
      const q = Math.ceil(currentMonth.value / 3)
      const startMonth = (q - 1) * 3
      const startStr = `${currentYear.value}-${String(startMonth + 1).padStart(2, '0')}`
      const endStr = `${currentYear.value}-${String(startMonth + 4).padStart(2, '0')}`
      result = result.filter(p => p.created_at >= startStr && p.created_at < endStr)
    } else if (timeScope.value === 'year') {
      const yearStr = String(currentYear.value)
      result = result.filter(p => p.created_at.startsWith(yearStr))
    }

    // Legacy month filter (if set directly)
    if (filterMonth.value && timeScope.value === 'all') {
      const m = filterMonth.value
      result = result.filter(p => p.created_at.startsWith(m))
    }

    if (dateRange.value) {
      const [start, end] = dateRange.value
      result = result.filter(p => p.created_at >= start && p.created_at <= end)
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

  // --- Paginated display slice ---
  const displayedPhotos = computed(() => filteredPhotos.value.slice(0, displayCount.value))
  const hasMore = computed(() => displayCount.value < filteredPhotos.value.length)

  function loadMore(): void {
    if (hasMore.value) {
      displayCount.value += pageSize.value
    }
  }

  function resetPagination(): void {
    displayCount.value = pageSize.value
  }

  // Reset pagination when filters change
  watch([filterSource, filterTags, filterMonth, dateRange, searchQuery], () => {
    resetPagination()
  })

  // --- Filter helpers ---
  function setMonth(month: string | null): void {
    filterMonth.value = month
    dateRange.value = null
  }

  function setDateRange(start: string, end: string): void {
    dateRange.value = [start, end]
    filterMonth.value = null
  }

  function setTimeScope(scope: 'month' | 'quarter' | 'year' | 'all'): void {
    timeScope.value = scope
    // Reset month filter when changing scope
    if (scope !== 'all') {
      filterMonth.value = null
      dateRange.value = null
    }
  }

  function setFilterYear(year: number): void {
    currentYear.value = year
  }

  function setCurrentMonth(month: number): void {
    currentMonth.value = month
  }

  // 定位到最新照片的日期
  function goToLatest(): void {
    const photos = currentPhotos.value
    if (photos.length === 0) return
    
    // 找到最新照片的日期
    const sorted = [...photos].sort((a, b) => b.created_at.localeCompare(a.created_at))
    const latest = sorted[0]
    if (!latest) return
    
    const date = new Date(latest.created_at)
    currentYear.value = date.getFullYear()
    currentMonth.value = date.getMonth() + 1
    timeScope.value = 'month'
  }

  function getTagColorFromStore(tagName: string): string {
    return tagColorOverrides.value.get(tagName) || getTagColor(tagName)
  }

  // --- Mutations ---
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

    photos.value.unshift(newPhoto)
    return newPhoto
  }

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

  async function deletePhoto(id: string): Promise<boolean> {
    if (isDemoMode()) {
      photos.value = photos.value.filter(p => p.id !== id)
      return true
    }

    photos.value = photos.value.filter(p => p.id !== id)
    return true
  }

  async function toggleFavorite(id: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    if (photo) photo.is_favorite = !photo.is_favorite
  }

  async function addTagToPhoto(id: string, tag: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    if (photo && !photo.tags.includes(tag)) photo.tags.push(tag)
  }

  async function removeTagFromPhoto(id: string, tag: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    if (photo) photo.tags = photo.tags.filter(t => t !== tag)
  }

  function addCustomTag(tag: string): void {
    if (!customTags.value.includes(tag)) customTags.value.push(tag)
  }

  function removeCustomTag(tag: string): void {
    customTags.value = customTags.value.filter(t => t !== tag)
  }

  function renameTag(oldName: string, newName: string): void {
    if (!oldName || !newName || oldName === newName) return
    currentPhotos.value.forEach(photo => {
      const idx = photo.tags.indexOf(oldName)
      if (idx !== -1) {
        photo.tags[idx] = newName
      }
    })
    const color = tagColorOverrides.value.get(oldName)
    if (color) {
      tagColorOverrides.value.delete(oldName)
      tagColorOverrides.value.set(newName, color)
    }
    const customIdx = customTags.value.indexOf(oldName)
    if (customIdx !== -1) {
      customTags.value[customIdx] = newName
    }
  }

  function setTagColor(tagName: string, color: string): void {
    tagColorOverrides.value.set(tagName, color)
  }

  function toggleTag(tag: string): void {
    const index = filterTags.value.indexOf(tag)
    if (index === -1) {
      filterTags.value.push(tag)
    } else {
      filterTags.value.splice(index, 1)
    }
  }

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
    displayedPhotos,
    favoritePhotos,
    tagColorOverrides,
    photoIndexMap,
    months,
    filterMonth,
    filterYear,
    timeScope,
    currentMonth,
    currentYear,
    dateRange,
    pageSize,
    displayCount,
    hasMore,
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
    loadMore,
    resetPagination,
    setMonth,
    setDateRange,
    setTimeScope,
    setFilterYear,
    setCurrentMonth,
    goToLatest,
  }
})
