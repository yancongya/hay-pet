<script setup lang="ts">
import { ref, computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { usePhotosStore } from '@/stores/photos'
import type { Photo } from '@/stores/photos'
import { usePetStore } from '@/stores/pet'
import { Camera } from 'lucide-vue-next'
import PhotoHero from '@/components/photo/PhotoHero.vue'
import PhotoGrid from '@/components/photo/PhotoGrid.vue'
import PhotoTimeline from '@/components/photo/PhotoTimeline.vue'
import PhotoWaterfall from '@/components/photo/PhotoWaterfall.vue'
import PhotoLightbox from '@/components/photo/PhotoLightbox.vue'
import PhotoTagManager from '@/components/photo/PhotoTagManager.vue'
import DateFilter from '@/components/photo/DateFilter.vue'

const { t } = useI18n()
const photosStore = usePhotosStore()
const petStore = usePetStore()

type ViewMode = 'grid' | 'timeline' | 'waterfall'

const viewMode = ref<ViewMode>('grid')
const lightboxVisible = ref(false)
const lightboxIndex = ref(0)
const tagManagerVisible = ref(false)
const fileInputRef = ref<HTMLInputElement | null>(null)

const videoCount = computed(() => photosStore.currentPhotos.filter(p => p.type === 'video').length)
const favoriteCount = computed(() => photosStore.favoritePhotos.length)
const monthCounts = computed(() => {
  const counts: Record<string, number> = {}
  for (const [month, photos] of Object.entries(photosStore.byMonth)) {
    counts[month] = photos.length
  }
  return counts
})

function openLightbox(index: number) {
  lightboxIndex.value = index
  lightboxVisible.value = true
}

function handleTagToggle(tag: string) {
  photosStore.toggleTag(tag)
}

function handleClearTagFilter() {
  photosStore.clearTagFilter()
}

function handleUpload() {
  fileInputRef.value?.click()
}

function handleViewModeChange(mode: ViewMode) {
  viewMode.value = mode
}

function handleFileChange(e: Event) {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return

  photosStore.addPhoto({
    name: file.name,
    url: `https://picsum.photos/seed/upload-${Date.now()}/400/300`,
    type: 'image',
    source: 'manual',
    tags: [],
    is_favorite: false,
  })

  input.value = ''
}

function handleLightboxAddTag(photoId: string, tag: string) {
  photosStore.addTagToPhoto(photoId, tag)
}

function handleLightboxRemoveTag(photoId: string, tag: string) {
  photosStore.removeTagFromPhoto(photoId, tag)
}

function handleToggleFavorite(photo: Photo) {
  photosStore.toggleFavorite(photo.id)
}
</script>

<template>
  <div class="photos-page">
    <PhotoHero
      :pet-name="petStore.currentPet?.name || t('common.pet.default')"
      :pet-avatar="petStore.currentPet?.avatar_url"
      :total="photosStore.totalCount"
      :this-month="photosStore.thisMonthCount"
      :video-count="videoCount"
      :favorite-count="favoriteCount"
      :tags="photosStore.tagsWithInfo"
      :active-tags="photosStore.filterTags"
      :view-mode="viewMode"
      @tag-toggle="handleTagToggle"
      @clear-tag-filter="handleClearTagFilter"
      @manage-tags="tagManagerVisible = true"
      @upload="handleUpload"
      @view-mode-change="handleViewModeChange"
    />

    <DateFilter
      :months="photosStore.months"
      :month-counts="monthCounts"
      :active-month="photosStore.filterMonth"
      @select="photosStore.setMonth"
    />

    <input
      ref="fileInputRef"
      type="file"
      accept="image/*"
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

    <div v-if="photosStore.displayedPhotos.length === 0" class="empty-state">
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
      :photo-index-map="photosStore.photoIndexMap"
      @update:visible="lightboxVisible = $event"
      @update:current-index="lightboxIndex = $event"
      @toggle-favorite="handleToggleFavorite"
      @add-tag="handleLightboxAddTag"
      @remove-tag="handleLightboxRemoveTag"
    />

    <PhotoTagManager
      :visible="tagManagerVisible"
      :tags="photosStore.tagsWithInfo"
      :custom-tags="photosStore.customTags"
      @update:visible="tagManagerVisible = $event"
      @add-tag="photosStore.addCustomTag"
      @remove-tag="photosStore.removeCustomTag"
      @rename-tag="photosStore.renameTag"
      @set-tag-color="photosStore.setTagColor"
    />
  </div>
</template>

<style scoped>
.photos-page {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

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
