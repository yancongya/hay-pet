<script setup lang="ts">
import { ref, computed, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { message, Modal } from 'ant-design-vue'
import { usePhotosStore } from '@/stores/photos'
import type { Photo } from '@/stores/photos'
import { Camera, RefreshCw } from 'lucide-vue-next'
import PhotoHero from '@/components/photo/PhotoHero.vue'
import PhotoGrid from '@/components/photo/PhotoGrid.vue'
import PhotoTimeline from '@/components/photo/PhotoTimeline.vue'
import PhotoWaterfall from '@/components/photo/PhotoWaterfall.vue'
import PhotoLightbox from '@/components/photo/PhotoLightbox.vue'
import TagManager from '@/components/tags/TagManager.vue'
import { useUserTags } from '@/composables/useUserTags'
import { usePetStore } from '@/stores/pet'
import { useAuthStore } from '@/stores/auth'
import { useSettingsStore } from '@/stores/settings'
import { useAccountSync } from '@/composables/useAccountSync'
import TimeScopeSelector from '@/components/common/TimeScopeSelector.vue'

const { t } = useI18n()
const photosStore = usePhotosStore()
const petStore = usePetStore()
const auth = useAuthStore()
const settingsStore = useSettingsStore()
const accountSync = useAccountSync()
const userTags = useUserTags('photo')
const managedTags = computed(() => userTags.allTags.value.filter(tag => tag.user_id === auth.user?.id && !tag.deleted_at))

type ViewMode = 'grid' | 'timeline' | 'waterfall'

const viewMode = ref<ViewMode>('grid')
const lightboxVisible = ref(false)
const lightboxPhotoId = ref<string | null>(null)
const lightboxIndex = computed(() => Math.max(0,
  photosStore.filteredPhotos.findIndex(photo => photo.id === lightboxPhotoId.value),
))
const tagManagerVisible = ref(false)
const fileInputRef = ref<HTMLInputElement | null>(null)
const uploading = ref(false)
const tagSaving = ref(false)
const loadFailed = ref(false)
let viewGeneration = 0

const videoCount = computed(() => photosStore.currentPhotos.filter(p => p.type === 'video').length)
const favoriteCount = computed(() => photosStore.favoritePhotos.length)
async function refresh() {
  const generation = viewGeneration
  loadFailed.value = false
  try {
    if (accountSync && auth.isReal) {
      const success = await accountSync.refresh(['photo', 'user_tag'])
      if (generation === viewGeneration && !success) loadFailed.value = true
    } else {
      await Promise.all([photosStore.fetchPhotos(), userTags.load(true)])
    }
  } catch {
    if (generation === viewGeneration) loadFailed.value = true
  }
}

watch([() => petStore.activePetId, () => auth.token, () => auth.user?.id], () => {
  viewGeneration++
  lightboxVisible.value = false
  tagManagerVisible.value = false
  uploading.value = false
  tagSaving.value = false
  void refresh()
}, { immediate: true })

function openLightbox(index: number) {
  selectLightboxPhoto(index)
  lightboxVisible.value = lightboxPhotoId.value !== null
}

function selectLightboxPhoto(index: number) {
  lightboxPhotoId.value = photosStore.filteredPhotos[index]?.id ?? null
}

watch(() => photosStore.filteredPhotos.some(photo => photo.id === lightboxPhotoId.value), exists => {
  if (!exists) lightboxVisible.value = false
})

function handleTagToggle(tag: string) {
  photosStore.toggleTag(tag)
}

function handleClearTagFilter() {
  photosStore.clearTagFilter()
}

function handleUpload() {
  if (!uploading.value) fileInputRef.value?.click()
}

function handleViewModeChange(mode: ViewMode) {
  viewMode.value = mode
}

async function handleFileChange(e: Event) {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  input.value = ''
  if (!file || uploading.value) return
  const video = file.type.startsWith('video/')
  if (video && !settingsStore.mediaSettings.allowVideo) {
    message.warning(t('imageUpload.warning.videoNotAllowed'))
    return
  }
  if (!video && !file.type.startsWith('image/')) {
    message.warning(t('imageUpload.warning.unsupportedFileType'))
    return
  }
  const max = settingsStore.getMaxFileSize(video ? 'video' : 'album')
  if (file.size > max * 1024 * 1024) {
    message.warning(t(video ? 'imageUpload.warning.videoTooLarge' : 'imageUpload.warning.imageTooLarge', { max }))
    return
  }
  const generation = viewGeneration
  uploading.value = true
  try {
    await photosStore.uploadPhoto(file)
  } catch {
    if (generation === viewGeneration) message.error(t('common.error.operationFailed'))
  } finally {
    if (generation === viewGeneration) uploading.value = false
    input.value = ''
  }
}

async function handleLightboxAddTag(photoId: string, tag: string) {
  if (tagSaving.value) return
  const generation = viewGeneration
  tagSaving.value = true
  try {
    const resolved = photosStore.resolveTag(tag)
    const id = resolved.source === 'legacy'
      ? (await userTags.create({ scope: 'photo', name: tag.trim() })).id
      : resolved.id
    if (generation === viewGeneration) await photosStore.addTagToPhoto(photoId, id)
  } catch {
    if (generation === viewGeneration) message.error(t('common.error.operationFailed'))
  } finally {
    if (generation === viewGeneration) tagSaving.value = false
  }
}

async function handleLightboxRemoveTag(photoId: string, tag: string) {
  await runPhotoAction(() => photosStore.removeTagFromPhoto(photoId, tag))
}

async function handleToggleFavorite(photo: Photo) {
  await runPhotoAction(() => photosStore.toggleFavorite(photo.id))
}

async function runPhotoAction(action: () => Promise<unknown>) {
  const generation = viewGeneration
  try { await action() } catch {
    if (generation === viewGeneration) message.error(t('common.error.operationFailed'))
  }
}

function handleDelete(photo: Photo) {
  if (photo.source !== 'manual') return
  const generation = viewGeneration
  Modal.confirm({
    title: t('imageUpload.modal.deleteConfirm'),
    okText: t('common.action.delete'),
    cancelText: t('common.action.cancel'),
    okType: 'danger',
    async onOk() {
      if (generation !== viewGeneration) return
      try {
        const deleted = await photosStore.deletePhoto(photo.id)
        if (deleted && generation === viewGeneration) lightboxVisible.value = false
      } catch (cause) {
        if (generation === viewGeneration) message.error(t('common.error.operationFailed'))
        throw cause
      }
    },
  })
}
</script>

<template>
  <div class="photos-page">
    <PhotoHero
      :total="photosStore.totalCount"
      :this-month="photosStore.thisMonthCount"
      :video-count="videoCount"
      :favorite-count="favoriteCount"
      :tags="photosStore.tagsWithInfo"
      :active-tags="photosStore.filterTags"
      :view-mode="viewMode"
      :uploading="uploading"
      @tag-toggle="handleTagToggle"
      @clear-tag-filter="handleClearTagFilter"
      @manage-tags="tagManagerVisible = true"
      @upload="handleUpload"
      @view-mode-change="handleViewModeChange"
    />

    <div class="album-filters">
      <input v-model="photosStore.searchQuery" type="search" :placeholder="t('photos.filter.search')" :aria-label="t('photos.filter.search')" />
      <select v-model="photosStore.filterSource" :aria-label="t('photos.filter.all')">
        <option value="all">{{ t('photos.filter.all') }}</option>
        <option value="manual">{{ t('photos.filter.manual') }}</option>
        <option value="record">{{ t('photos.filter.record') }}</option>
      </select>
      <button :title="t('common.refresh')" :disabled="photosStore.loading" @click="refresh"><RefreshCw :size="16" /></button>
    </div>

    <div v-if="loadFailed" class="album-status" role="alert">
      {{ t('common.error.operationFailed') }}
      <button :title="t('common.refresh')" :disabled="photosStore.loading" @click="refresh"><RefreshCw :size="16" /></button>
    </div>
    <p v-else-if="photosStore.loading" class="album-status" role="status">{{ t('common.status.loading') }}</p>

    <TimeScopeSelector
      :scope="photosStore.timeScope"
      :year="photosStore.currentYear"
      :month="photosStore.currentMonth"
      @update:scope="photosStore.setTimeScope"
      @update:year="photosStore.setFilterYear"
      @update:month="photosStore.setCurrentMonth"
      @go-to-latest="photosStore.goToLatest"
    />

    <input
      ref="fileInputRef"
      type="file"
      :accept="settingsStore.mediaSettings.allowVideo ? 'image/*,video/*' : 'image/*'"
      :disabled="uploading"
      style="display: none"
      @change="handleFileChange"
    />

    <PhotoGrid
      v-if="viewMode === 'grid'"
      :photos="photosStore.displayedPhotos"
      @photo-click="openLightbox"
      @toggle-favorite="handleToggleFavorite"
      @tag-click="handleTagToggle"
    />

    <PhotoTimeline
      v-if="viewMode === 'timeline'"
      :photos="photosStore.displayedPhotos"
      @photo-click="openLightbox"
      @toggle-favorite="handleToggleFavorite"
      @tag-click="handleTagToggle"
    />

    <PhotoWaterfall
      v-if="viewMode === 'waterfall'"
      :photos="photosStore.displayedPhotos"
      @photo-click="openLightbox"
      @toggle-favorite="handleToggleFavorite"
      @tag-click="handleTagToggle"
    />

    <!-- Load More -->
    <div v-if="photosStore.hasMore" class="load-more">
      <button class="load-more-btn" @click="photosStore.loadMore()">
        {{ t('photos.loading.loadMore') }}
      </button>
    </div>

    <div v-if="!photosStore.loading && !loadFailed && photosStore.displayedPhotos.length === 0" class="empty-state">
      <Camera :size="48" class="empty-icon" />
      <p class="empty-title">{{ t('photos.empty.noPhotos') }}</p>
      <p class="empty-desc">{{ t('photos.empty.uploadFirst') }}</p>
      <button class="upload-btn" @click="handleUpload">
        <Camera :size="14" />
        <span>{{ t('photos.action.upload') }}</span>
      </button>
    </div>

    <PhotoLightbox
      :photos="photosStore.filteredPhotos"
      :current-index="lightboxIndex"
      :visible="lightboxVisible"
      :all-tags="photosStore.tagsWithInfo"
      :tag-saving="tagSaving"
      @update:visible="lightboxVisible = $event"
      @update:current-index="selectLightboxPhoto"
      @toggle-favorite="handleToggleFavorite"
      @add-tag="handleLightboxAddTag"
      @remove-tag="handleLightboxRemoveTag"
      @delete="handleDelete"
    />

    <TagManager
      :visible="tagManagerVisible"
      scope="photo"
      :tags="managedTags"
      title="管理相册标签"
      @update:visible="tagManagerVisible = $event"
      @create="userTags.create"
      @update="userTags.update"
      @remove="userTags.remove"
      @reorder="userTags.store.reorder('photo', $event)"
    />
  </div>
</template>

<style scoped>
.photos-page {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.album-filters,
.album-status {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.album-filters input,
.album-filters select {
  min-width: 0;
  padding: 8px 10px;
  color: var(--color-text);
  background: var(--color-bg-elevated);
  border: 1px solid var(--color-border);
  border-radius: 6px;
}

.album-filters input { flex: 1 1 180px; }
.album-status { color: var(--color-text-secondary); font-size: 13px; }

.load-more {
  display: flex;
  justify-content: center;
  padding: 16px 0;
}

.load-more-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 8px 20px;
  border-radius: var(--sketch-radius-sm);
  font-size: 13px;
  font-weight: 600;
  color: var(--color-primary);
  background: var(--color-primary-bg);
  border: 1.5px solid var(--color-primary-border);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.load-more-btn:hover {
  background: var(--color-primary);
  color: white;
  border-color: var(--color-primary);
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}

.empty-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 48px 20px;
  text-align: center;
}

.empty-icon {
  color: var(--color-text-tertiary);
  opacity: 0.4;
  animation: float 3s ease-in-out infinite;
}

.empty-title {
  font-size: 16px;
  font-weight: 700;
  color: var(--color-text);
  margin: 0;
  font-family: var(--font-handwrite);
}

.empty-desc {
  font-size: 14px;
  color: var(--color-text-tertiary);
  margin: 0;
}

.upload-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 8px 14px;
  border-radius: var(--sketch-radius-sm);
  font-size: 13px;
  font-weight: 600;
  font-family: var(--font-handwrite);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow);
  min-height: auto;
  background: linear-gradient(135deg, var(--color-primary) 0%, var(--color-primary-hover) 100%);
  border-color: var(--color-primary-hover);
  color: white;
}

.upload-btn:hover {
  background: linear-gradient(135deg, var(--color-primary-hover) 0%, var(--color-primary) 100%);
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow-lg);
}

.upload-btn:active {
  transform: scale(0.97);
}

@keyframes float {
  0%, 100% { transform: translateY(0) rotate(0deg); }
  50% { transform: translateY(-6px) rotate(-2deg); }
}

@media (max-width: 576px) {
}
</style>
