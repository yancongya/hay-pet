import { defineStore } from 'pinia'
import { ref, computed, watch } from 'vue'
import { usePetStore } from './pet'
import { MOCK_PHOTOS } from '@/mock/data'
import { getTagColor } from '@/utils/tagColors'
import { usePetConfig } from '@/composables/usePetConfig'
import { normalizePhotoTagValue, photoTagsMatch, resolvePhotoTag } from '@/utils/photoTaxonomy'
import type { PetConfig } from '@/api/petConfig'
import { mediaApi, type MediaItem } from '@/api/media'
import { useUserTagsStore } from '@/stores/userTags'
import { resolveScopedTag } from '@/utils/userTagResolver'

export interface Photo {
  id: string
  pet_id: string
  name: string
  url: string
  type: 'image' | 'video' | 'audio'
  created_at: string
  source: 'manual' | 'record' | 'course'
  record_id?: string
  record_type?: 'weight' | 'expense' | 'event'
  category?: string
  tags: string[]
  is_favorite: boolean
  taken_at?: string
  mime_type?: string
  size_bytes?: number
  duration_seconds?: number
  storage_key?: string
  metadata?: Record<string, unknown> | string
}

export interface TagInfo {
  id: string
  name: string
  color: string
  count: number
  sourceNames: string[]
  fixed: boolean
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

function buildAggregate(
  photos: Photo[],
  tagColorOverrides: Map<string, string>,
  config: PetConfig | null,
): AggregateResult {
  const tagCountMap = new Map<string, { resolved: ReturnType<typeof resolvePhotoTag>, count: number, sourceNames: Set<string> }>()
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
        const override = tagColorOverrides.get(t)
        const resolved = resolvePhotoTag(config, t, override || getTagColor(t))
        const key = resolved.configured ? resolved.id : resolved.label
        const existing = tagCountMap.get(key)
        if (existing) {
          existing.count += 1
          existing.sourceNames.add(t)
        } else {
          tagCountMap.set(key, { resolved, count: 1, sourceNames: new Set([t]) })
        }
      }
    }
  }

  const tagsWithInfo: TagInfo[] = Array.from(tagCountMap.values())
    .map(({ resolved, count, sourceNames }) => ({
      id: resolved.id,
      name: resolved.label,
      color: resolved.color,
      count,
      sourceNames: Array.from(sourceNames),
      fixed: resolved.fixed,
    }))
    .sort((a, b) => a.name.localeCompare(b.name, 'zh-CN'))
  const allTags = tagsWithInfo.map(tag => tag.name)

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
  const petConfig = usePetConfig()
  const userTagsStore = useUserTagsStore()
  void petConfig.loadPetConfig()
  void userTagsStore.fetchAll()

  const searchQuery = ref('')
  const filterSource = ref<'all' | 'manual' | 'record'>('all')
  const filterTags = ref<string[]>([])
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
        cachedMockPhotos.value = (MOCK_PHOTOS[petId] || []).map(p => ({
          ...p,
          pet_id: petId,
          record_type: p.record_type === 'weight' || p.record_type === 'expense' || p.record_type === 'event'
            ? p.record_type
            : undefined,
        })) as Photo[]
      }
      return cachedMockPhotos.value
    }

    return photos.value.filter(p => p.pet_id === petId)
  })

  // --- Single-pass aggregate over currentPhotos ---
  const aggregate = computed<AggregateResult>(() => {
    const list = currentPhotos.value
    if (list.length === 0) return EMPTY_AGGREGATE
    return buildAggregate(list, tagColorOverrides.value, petConfig.config.value)
  })

  const allTags = computed(() => aggregate.value.allTags)
  const tagsWithInfo = computed<TagInfo[]>(() => {
    const counts = new Map(aggregate.value.tagsWithInfo.map(tag => [tag.id, tag]))
    return userTagsStore.byScope('photo', true).value.map(tag => ({
      id: tag.id,
      name: tag.name,
      color: tag.color || getTagColor(tag.name),
      count: counts.get(tag.id)?.count || 0,
      sourceNames: counts.get(tag.id)?.sourceNames || [tag.id],
      fixed: false,
    })).concat(aggregate.value.tagsWithInfo.filter(tag => !userTagsStore.activeTags.some(userTag => userTag.id === tag.id)))
  })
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
      result = result.filter(p => tags.some(tag => p.tags?.some(photoTag => photoTagsMatch(petConfig.config.value, photoTag, tag))))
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
        p.tags?.some(t => resolvePhotoTag(petConfig.config.value, t).label.toLowerCase().includes(q)),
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
    return resolvePhotoTag(petConfig.config.value, tagName, tagColorOverrides.value.get(tagName) || getTagColor(tagName)).color
  }

  function getTagDisplayName(tagName: string): string {
    return resolveScopedTag('photo', tagName, userTagsStore.activeTags, petConfig.config.value).label
  }

  function normalizeMedia(item: MediaItem): Photo | null {
    if (item.type !== 'image' && item.type !== 'video') return null
    const recordType = item.record_type === 'weight' || item.record_type === 'expense' || item.record_type === 'event'
      ? item.record_type
      : undefined
    let tags: string[] = []
    if (Array.isArray(item.tags)) tags = item.tags
    else if (item.tags) { try { tags = JSON.parse(item.tags) } catch { tags = [item.tags] } }
    return { ...item, type: item.type, source: item.source === 'record' ? 'record' : 'manual', record_type: recordType, tags }
  }

  async function fetchPhotos(): Promise<void> {
    const petId = petStore.activePetId
    if (!petId || isDemoMode()) return
    loading.value = true
    try {
      const media = await mediaApi.list(petId)
      photos.value = [...photos.value.filter(photo => photo.pet_id !== petId), ...media.map(normalizeMedia).filter((item): item is Photo => item !== null)]
    } finally { loading.value = false }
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

    const created = await mediaApi.create(petId, photo)
    const persisted = normalizeMedia(created)
    if (!persisted) return null
    photos.value.unshift(persisted)
    return persisted
  }

  async function uploadPhoto(file: File): Promise<Photo | null> {
    const petId = petStore.activePetId
    if (!petId) return null
    if (isDemoMode()) {
      return addPhoto({
        name: file.name,
        url: URL.createObjectURL(file),
        type: 'image',
        source: 'manual',
        tags: [],
        is_favorite: false,
      })
    }
    const uploaded = await mediaApi.upload(petId, file)
    return addPhoto({
      name: uploaded.name,
      url: uploaded.url,
      type: uploaded.type === 'video' ? 'video' : 'image',
      source: 'manual',
      tags: [],
      mime_type: uploaded.mime_type,
      size_bytes: uploaded.size_bytes,
      storage_key: uploaded.storage_key,
      metadata: {
        thumbnail_url: uploaded.thumbnail_url,
        thumbnail_storage_key: uploaded.thumbnail_storage_key,
        original_size_bytes: uploaded.original_size_bytes,
        compressed: uploaded.compressed,
        width: uploaded.width,
        height: uploaded.height,
      },
      is_favorite: false,
    })
  }

  async function syncFromRecord(params: {
    record_id: string
    record_type: 'weight' | 'expense' | 'event'
    images: string[]
    category?: string
  }): Promise<void> {
    const autoTags: string[] = []

    autoTags.push(params.record_type)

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
    const resolved = resolveScopedTag('photo', tag, userTagsStore.activeTags, petConfig.config.value)
    const normalized = resolved.source === 'user' ? resolved.id : normalizePhotoTagValue(petConfig.config.value, tag)
    if (photo && !photo.tags.some(existing => photoTagsMatch(petConfig.config.value, existing, normalized))) {
      const tags = [...photo.tags, normalized]
      if (!isDemoMode()) await mediaApi.update(photo.pet_id, photo.id, { tags })
      photo.tags = tags
    }
  }

  async function removeTagFromPhoto(id: string, tag: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    if (photo) {
      const resolved = resolveScopedTag('photo', tag, userTagsStore.activeTags, petConfig.config.value)
      const tags = photo.tags.filter(value => value !== resolved.id && !photoTagsMatch(petConfig.config.value, value, tag))
      if (!isDemoMode()) await mediaApi.update(photo.pet_id, photo.id, { tags })
      photo.tags = tags
    }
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
    getTagDisplayName,
    addPhoto,
    uploadPhoto,
    syncFromRecord,
    deletePhoto,
    toggleFavorite,
    addTagToPhoto,
    removeTagFromPhoto,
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
    fetchPhotos,
  }
})
