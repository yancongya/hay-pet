import { defineStore } from 'pinia'
import { ref, computed, watch } from 'vue'
import { usePetStore } from './pet'
import { MOCK_PHOTOS } from '@/mock/data'
import { getTagColor } from '@/utils/tagColors'
import { usePetConfig } from '@/composables/usePetConfig'
import { resolvePhotoTag } from '@/utils/photoTaxonomy'
import { mediaApi, resolveMediaUrl, type MediaItem } from '@/api/media'
import { useUserTagsStore } from '@/stores/userTags'
import { useAuthStore } from '@/stores/auth'
import { resolveScopedTag, type ResolvedTag } from '@/utils/userTagResolver'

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
  thumbnail_url?: string
  metadata?: Record<string, unknown> | string
}

export interface TagInfo {
  id: string
  name: string
  color: string
  count: number
  sourceNames: string[]
  fixed: boolean
  enabled?: boolean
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

function buildAggregate(
  photos: Photo[],
  resolveTag: (value: string) => ResolvedTag,
): AggregateResult {
  const tagCountMap = new Map<string, { resolved: ResolvedTag, count: number, sourceNames: Set<string> }>()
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
      const counted = new Set<string>()
      for (const t of p.tags) {
        const resolved = resolveTag(t)
        const key = resolved.id
        if (!key) continue
        const existing = tagCountMap.get(key)
        if (existing) {
          if (!counted.has(key)) existing.count += 1
          existing.sourceNames.add(t)
        } else {
          tagCountMap.set(key, { resolved, count: 1, sourceNames: new Set([t]) })
        }
        counted.add(key)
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
      enabled: resolved.enabled,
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
  const pendingLoads = ref(0)
  const loading = computed(() => pendingLoads.value > 0)
  const petStore = usePetStore()
  const auth = useAuthStore()
  const petConfig = usePetConfig()
  const userTagsStore = useUserTagsStore()
  void petConfig.loadPetConfig()
  void userTagsStore.fetchAll().catch(() => {})
  const accountTags = computed(() => userTagsStore.activeTags.filter(tag =>
    tag.user_id === auth.user?.id && tag.scope === 'photo' && !tag.deleted_at,
  ))
  const isDemoMode = () => auth.isDemo && auth.token === 'demo-token'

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
  let sessionGeneration = 0
  let fetchSequence = 0
  const latestFetch = new Map<string, number>()
  const pendingPhotoIds = ref(new Set<string>())

  watch([() => auth.user?.id, () => auth.token], () => {
    sessionGeneration++
    photos.value = []
    cachedMockPetId.value = null
    cachedMockPhotos.value = []
    pendingLoads.value = 0
    latestFetch.clear()
    pendingPhotoIds.value = new Set()
    searchQuery.value = ''
    filterSource.value = 'all'
    filterTags.value = []
    filterMonth.value = null
    filterYear.value = null
    dateRange.value = null
    timeScope.value = 'all'
    tagColorOverrides.value.clear()
    resetPagination()
  }, { flush: 'sync' })

  function captureSession() {
    const generation = sessionGeneration
    const token = auth.token
    return () => generation === sessionGeneration && token === auth.token &&
      token === localStorage.getItem('access_token')
  }

  function canPersist(): boolean {
    return auth.isReal && !!auth.token && auth.token === localStorage.getItem('access_token')
  }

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

    return canPersist() ? photos.value.filter(p => p.pet_id === petId) : []
  })

  // --- Single-pass aggregate over currentPhotos ---
  const aggregate = computed<AggregateResult>(() => {
    const list = currentPhotos.value
    if (list.length === 0) return EMPTY_AGGREGATE
    return buildAggregate(list, resolveTag)
  })

  const allTags = computed(() => aggregate.value.allTags)
  const tagsWithInfo = computed<TagInfo[]>(() => {
    const counts = new Map(aggregate.value.tagsWithInfo.map(tag => [tag.id, tag]))
    return [...accountTags.value].sort((a, b) => a.sort - b.sort).map<TagInfo>(tag => ({
      id: tag.id,
      name: tag.name,
      color: resolveTag(tag.id).color,
      count: counts.get(tag.id)?.count || 0,
      sourceNames: counts.get(tag.id)?.sourceNames || [tag.id],
      fixed: false,
      enabled: tag.enabled,
    })).concat(aggregate.value.tagsWithInfo.filter(tag => !accountTags.value.some(userTag => userTag.id === tag.id)))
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
      result = result.filter(p => tags.some(tag => p.tags?.some(photoTag => resolveTag(photoTag).id === resolveTag(tag).id)))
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

    if (searchQuery.value.trim()) {
      const q = searchQuery.value.trim().toLocaleLowerCase()
      result = result.filter(p =>
        getPhotoDisplayName(p).toLocaleLowerCase().includes(q) ||
        p.tags?.some(t => resolveTag(t).label.toLocaleLowerCase().includes(q)),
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
  watch([filterSource, filterTags, filterMonth, dateRange, searchQuery, timeScope, currentMonth, currentYear], () => {
    resetPagination()
  }, { deep: true })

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

  function resolveTag(value: string): ResolvedTag {
    const resolved = resolveScopedTag('photo', value, accountTags.value, petConfig.config.value)
    return resolved.source === 'legacy'
      ? { ...resolved, color: tagColorOverrides.value.get(value) || getTagColor(value) }
      : resolved
  }

  function getPhotoTags(photo: Photo): ResolvedTag[] {
    return [...new Map(photo.tags.map(value => {
      const resolved = resolveTag(value)
      return [resolved.id, resolved] as const
    })).values()].filter(tag => tag.id)
  }

  function getPhotoDisplayName(photo: Photo): string {
    return photo.source === 'record' && photo.record_type && photo.name === `${photo.record_type} record`
      ? resolvePhotoTag(petConfig.config.value, photo.record_type).label
      : photo.name
  }

  function getTagColorFromStore(tagName: string): string {
    return resolveTag(tagName).color
  }

  function getTagDisplayName(tagName: string): string {
    return resolveTag(tagName).label
  }

  function normalizeMedia(item: MediaItem): Photo | null {
    if (item.type !== 'image' && item.type !== 'video') return null
    const recordType = item.record_type === 'weight' || item.record_type === 'expense' || item.record_type === 'event'
      ? item.record_type
      : undefined
    let rawTags: unknown = item.tags
    if (typeof rawTags === 'string') {
      try { rawTags = JSON.parse(rawTags) } catch { rawTags = [rawTags] }
    }
    const tags = Array.isArray(rawTags) ? rawTags.filter((tag): tag is string => typeof tag === 'string') : []
    return { ...item, type: item.type, source: item.source === 'record' ? 'record' : 'manual', record_type: recordType, tags }
  }

  async function fetchPhotos(petId = petStore.activePetId): Promise<void> {
    if (!petId || !canPersist()) return
    const isCurrent = captureSession()
    const request = ++fetchSequence
    latestFetch.set(petId, request)
    pendingLoads.value++
    try {
      const media = await mediaApi.list(petId)
      if (!isCurrent() || latestFetch.get(petId) !== request) return
      if (media.some(item => item.pet_id !== petId)) throw new Error('Media response pet mismatch')
      photos.value = [...photos.value.filter(photo => photo.pet_id !== petId), ...media.map(normalizeMedia).filter((item): item is Photo => item !== null)]
    } catch (cause) {
      if (isCurrent()) throw cause
    } finally {
      if (isCurrent()) pendingLoads.value--
    }
  }

  // --- Mutations ---
  async function addPhoto(photo: Omit<Photo, 'id' | 'pet_id' | 'created_at'>): Promise<Photo | null> {
    const petId = petStore.activePetId
    if (!petId) return null
    if (isDemoMode()) {
      // Initialize the existing visual cache before applying local demo edits.
      void currentPhotos.value
      const newPhoto: Photo = { ...photo, id: crypto.randomUUID(), pet_id: petId, created_at: new Date().toISOString() }
      cachedMockPhotos.value.unshift(newPhoto)
      return newPhoto
    }
    if (!canPersist()) return null
    return createPhotoForPet(petId, photo, captureSession())
  }

  async function createPhotoForPet(
    petId: string,
    photo: Omit<Photo, 'id' | 'pet_id' | 'created_at'>,
    isCurrent: () => boolean,
  ): Promise<Photo | null> {
    if (!isCurrent()) return null
    try {
      const created = await mediaApi.create(petId, photo)
      if (!isCurrent()) return null
      const persisted = normalizeMedia(created)
      if (!persisted || persisted.pet_id !== petId) throw new Error('Invalid media create response')
      latestFetch.delete(petId)
      photos.value = [persisted, ...photos.value.filter(item => item.pet_id !== petId || item.id !== persisted.id)]
      return persisted
    } catch (cause) {
      if (isCurrent()) throw cause
      return null
    }
  }

  async function uploadPhoto(file: File): Promise<Photo | null> {
    const petId = petStore.activePetId
    if (!petId) return null
    if (isDemoMode()) {
      return addPhoto({
        name: file.name,
        url: URL.createObjectURL(file),
        type: file.type.startsWith('video/') ? 'video' : 'image',
        source: 'manual',
        tags: [],
        is_favorite: false,
      })
    }
    if (!canPersist()) return null
    const isCurrent = captureSession()
    const uploaded = await mediaApi.upload(petId, file)
    if (!isCurrent()) return null
    if (uploaded.type !== 'image' && uploaded.type !== 'video') throw new Error('Images or videos only')
    return createPhotoForPet(petId, {
      name: uploaded.name,
      url: uploaded.url,
      type: uploaded.type,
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
    }, isCurrent)
  }

  async function syncFromRecord(params: {
    record_id: string
    record_type: 'weight' | 'expense' | 'event'
    images: string[]
    category?: string
  }): Promise<void> {
    const petId = petStore.activePetId
    if (!petId || (!canPersist() && !isDemoMode())) return
    const isCurrent = captureSession()
    // The backend may already project attachments. Reuse its IDs and URLs.
    if (canPersist()) await fetchPhotos(petId)
    if (!isCurrent()) return
    const existing = new Set(photos.value.filter(photo => photo.pet_id === petId &&
      photo.record_id === params.record_id && photo.record_type === params.record_type,
    ).map(photo => resolveMediaUrl(photo.url)))
    const autoTags = [...new Set([params.record_type, ...(params.category ? [params.category] : [])])]

    for (const url of new Set(params.images)) {
      if (!isCurrent()) return
      if (existing.has(resolveMediaUrl(url))) continue
      const pathname = new URL(url, window.location.origin).pathname
      const data = {
        name: resolvePhotoTag(petConfig.config.value, params.record_type).label,
        url,
        type: /\.(mp4|mov|webm|avi|mkv|m4v|ogv|ogg)$/i.test(pathname) || url.startsWith('data:video/') ? 'video' as const : 'image' as const,
        source: 'record' as const,
        record_id: params.record_id,
        record_type: params.record_type,
        category: params.category,
        tags: autoTags,
        is_favorite: false,
      }
      if (isDemoMode()) await addPhoto(data)
      else await createPhotoForPet(petId, data, isCurrent)
      existing.add(resolveMediaUrl(url))
    }
  }

  async function deletePhoto(id: string): Promise<boolean> {
    const photo = currentPhotos.value.find(item => item.id === id)
    if (!photo || photo.source !== 'manual') return false
    return mutatePhoto(photo, null)
  }

  async function toggleFavorite(id: string): Promise<boolean> {
    const photo = currentPhotos.value.find(p => p.id === id)
    return photo ? mutatePhoto(photo, { is_favorite: !photo.is_favorite }) : false
  }

  function isPhotoPending(id: string, petId = petStore.activePetId): boolean {
    return pendingPhotoIds.value.has(`${petId}:${id}`)
  }

  async function mutatePhoto(photo: Photo, changes: Partial<MediaItem> | null): Promise<boolean> {
    const key = `${photo.pet_id}:${photo.id}`
    if (pendingPhotoIds.value.has(key)) return false
    if (isDemoMode()) {
      if (changes) Object.assign(photo, changes)
      else cachedMockPhotos.value = cachedMockPhotos.value.filter(item => item.id !== photo.id)
      return true
    }
    if (!canPersist()) return false
    const isCurrent = captureSession()
    pendingPhotoIds.value.add(key)
    try {
      if (changes) {
        const tags = [...new Set(photo.tags.map(value => resolveTag(value).id))]
        const payload = JSON.stringify(tags) === JSON.stringify(photo.tags) ? changes : { tags, ...changes }
        const response = await mediaApi.update(photo.pet_id, photo.id, payload)
        if (!isCurrent()) return false
        const persisted = normalizeMedia(response)
        if (!persisted || persisted.id !== photo.id || persisted.pet_id !== photo.pet_id) {
          throw new Error('Invalid media update response')
        }
        photos.value = photos.value.map(item => item.pet_id === photo.pet_id && item.id === photo.id ? persisted : item)
      } else {
        await mediaApi.delete(photo.pet_id, photo.id)
        if (!isCurrent()) return false
        photos.value = photos.value.filter(item => item.pet_id !== photo.pet_id || item.id !== photo.id)
      }
      latestFetch.delete(photo.pet_id)
      return true
    } catch (cause) {
      if (isCurrent()) throw cause
      return false
    } finally {
      if (isCurrent()) pendingPhotoIds.value.delete(key)
    }
  }

  async function addTagToPhoto(id: string, tag: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    const resolved = resolveTag(tag)
    if (photo && resolved.id && resolved.enabled && !resolved.fixed) {
      const tags = [...new Set([...photo.tags.map(value => resolveTag(value).id), resolved.id])]
      if (JSON.stringify(tags) !== JSON.stringify(photo.tags)) await mutatePhoto(photo, { tags })
    }
  }

  async function removeTagFromPhoto(id: string, tag: string): Promise<void> {
    const photo = currentPhotos.value.find(p => p.id === id)
    const resolved = resolveTag(tag)
    if (photo && !resolved.fixed) {
      const tags = [...new Set(photo.tags.map(value => resolveTag(value).id))].filter(value => value !== resolved.id)
      if (JSON.stringify(tags) !== JSON.stringify(photo.tags)) await mutatePhoto(photo, { tags })
    }
  }

  function toggleTag(tag: string): void {
    const id = resolveTag(tag).id
    const index = filterTags.value.findIndex(value => resolveTag(value).id === id)
    if (index === -1) {
      filterTags.value.push(id)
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
    getPhotoDisplayName,
    getPhotoTags,
    resolveTag,
    isPhotoPending,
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
