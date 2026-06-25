<script setup lang="ts">
import { ref, computed, onMounted, onUnmounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { usePhotosStore } from '@/stores/photos'
import { usePetStore } from '@/stores/pet'
import { Upload, Grid3x3, Clock, LayoutGrid, Tag } from 'lucide-vue-next'
import PhotoHero from '@/components/photo/PhotoHero.vue'
import PhotoGrid from '@/components/photo/PhotoGrid.vue'
import PhotoTimeline from '@/components/photo/PhotoTimeline.vue'
import PhotoWaterfall from '@/components/photo/PhotoWaterfall.vue'
import PhotoLightbox from '@/components/photo/PhotoLightbox.vue'
import PhotoTagManager from '@/components/photo/PhotoTagManager.vue'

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

const viewModes = computed(() => [
  { key: 'grid' as const, label: t('photos.view.grid'), icon: Grid3x3 },
  { key: 'timeline' as const, label: t('photos.view.timeline'), icon: Clock },
  { key: 'waterfall' as const, label: t('photos.view.waterfall'), icon: LayoutGrid },
])

function openLightbox(index: number) {
  lightboxIndex.value = index
  lightboxVisible.value = true
}

function handleTagClick(tag: string) {
  photosStore.filterTag = tag
}

function handleUpload() {
  fileInputRef.value?.click()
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

function handleKeydown(e: KeyboardEvent) {
  if (!lightboxVisible.value) return
  if (e.key === 'Escape') lightboxVisible.value = false
  if (e.key === 'ArrowLeft' && lightboxIndex.value > 0) lightboxIndex.value--
  if (e.key === 'ArrowRight' && lightboxIndex.value < photosStore.filteredPhotos.length - 1) lightboxIndex.value++
}

onMounted(() => {
  document.addEventListener('keydown', handleKeydown)
})

onUnmounted(() => {
  document.removeEventListener('keydown', handleKeydown)
})
</script>

<template>
  <div class="photos-page">
    <div class="page-header">
      <div>
        <h1>{{ t('photos.title') }}</h1>
        <p>{{ petStore.currentPet?.name || t('common.pet.default') }}{{ t('photos.subtitle') }}</p>
      </div>
      <div class="header-actions">
        <button class="tag-btn" @click="tagManagerVisible = true">
          <Tag :size="14" />
          <span>{{ t('photos.action.manageTags') }}</span>
        </button>
        <button class="upload-btn" @click="handleUpload">
          <Upload :size="14" />
          <span>{{ t('photos.action.upload') }}</span>
        </button>
        <input
          ref="fileInputRef"
          type="file"
          accept="image/*"
          style="display: none"
          @change="handleFileChange"
        />
      </div>
    </div>

    <PhotoHero
      :total="photosStore.totalCount"
      :this-month="photosStore.thisMonthCount"
      :video-count="videoCount"
      :favorite-count="favoriteCount"
      :tags="photosStore.allTags"
      :active-tag="photosStore.filterTag"
      @tag-click="handleTagClick"
    />

    <div class="filter-bar">
      <div class="filter-left">
        <input
          v-model="photosStore.searchQuery"
          type="text"
          :placeholder="t('photos.filter.searchPlaceholder')"
          class="search-input"
        />
        <select v-model="photosStore.filterSource" class="filter-select">
          <option value="all">{{ t('photos.filter.all') }}</option>
          <option value="manual">{{ t('photos.filter.manual') }}</option>
          <option value="record">{{ t('photos.filter.record') }}</option>
        </select>
        <select v-model="photosStore.filterTag" class="filter-select">
          <option value="">{{ t('photos.filter.allTags') }}</option>
          <option v-for="tag in photosStore.allTags" :key="tag" :value="tag">{{ tag }}</option>
        </select>
      </div>
      <div class="view-tabs">
        <button
          v-for="mode in viewModes"
          :key="mode.key"
          class="view-tab"
          :class="{ active: viewMode === mode.key }"
          @click="viewMode = mode.key"
        >
          <component :is="mode.icon" :size="14" />
          <span>{{ mode.label }}</span>
        </button>
      </div>
    </div>

    <PhotoGrid
      v-if="viewMode === 'grid'"
      :photos="photosStore.filteredPhotos"
      @photo-click="openLightbox"
      @toggle-favorite="photosStore.toggleFavorite"
      @tag-click="handleTagClick"
    />

    <PhotoTimeline
      v-if="viewMode === 'timeline'"
      :photos="photosStore.filteredPhotos"
      @photo-click="openLightbox"
    />

    <PhotoWaterfall
      v-if="viewMode === 'waterfall'"
      :photos="photosStore.filteredPhotos"
      @photo-click="openLightbox"
    />

    <div v-if="photosStore.filteredPhotos.length === 0" class="empty-state">
      <div class="empty-icon">📷</div>
      <p class="empty-title">{{ t('photos.empty.noPhotos') }}</p>
      <p class="empty-desc">{{ t('photos.empty.uploadFirst') }}</p>
      <button class="upload-btn" @click="handleUpload">
        <Upload :size="14" />
        <span>{{ t('photos.action.upload') }}</span>
      </button>
    </div>

    <PhotoLightbox
      :photos="photosStore.filteredPhotos"
      :current-index="lightboxIndex"
      :visible="lightboxVisible"
      @update:visible="lightboxVisible = $event"
      @toggle-favorite="photosStore.toggleFavorite"
    />

    <PhotoTagManager
      :visible="tagManagerVisible"
      :all-tags="photosStore.allTags"
      :custom-tags="photosStore.customTags"
      @update:visible="tagManagerVisible = $event"
      @add-tag="photosStore.addCustomTag"
      @remove-tag="photosStore.removeCustomTag"
    />
  </div>
</template>

<style scoped>
.photos-page {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.page-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
}

.page-header h1 {
  font-size: 24px;
  font-weight: 700;
  color: var(--color-text);
  margin: 0 0 4px 0;
  font-family: var(--font-handwrite);
}

.page-header p {
  font-size: 14px;
  color: var(--color-text-secondary);
  margin: 0;
}

.header-actions {
  display: flex;
  gap: 8px;
}

.tag-btn,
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
}

.tag-btn {
  background: var(--color-bg);
  color: var(--color-text-secondary);
}

.tag-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.upload-btn {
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

.filter-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
}

.filter-left {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

.search-input {
  height: 36px;
  padding: 0 12px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  font-size: 13px;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  outline: none;
  min-width: 180px;
  transition: border-color var(--duration-fast);
}

.search-input:focus {
  border-color: var(--color-primary);
}

.search-input::placeholder {
  color: var(--color-text-tertiary);
}

.filter-select {
  height: 36px;
  padding: 0 10px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  font-size: 13px;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  outline: none;
  cursor: pointer;
  transition: border-color var(--duration-fast);
}

.filter-select:focus {
  border-color: var(--color-primary);
}

.view-tabs {
  display: flex;
  gap: 2px;
  padding: 3px;
  background: var(--color-bg);
  border-radius: 12px;
  border: 1.5px solid var(--color-border);
}

.view-tab {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 6px 14px;
  border-radius: 10px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: none;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  font-family: var(--font-handwrite);
  min-height: auto;
}

.view-tab.active {
  background: var(--color-primary);
  color: white;
}

.view-tab:hover:not(.active) {
  color: var(--color-primary);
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
  font-size: 48px;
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

@keyframes float {
  0%, 100% { transform: translateY(0) rotate(0deg); }
  50% { transform: translateY(-6px) rotate(-2deg); }
}

@media (max-width: 576px) {
  .page-header {
    flex-direction: column;
    align-items: flex-start;
  }

  .header-actions {
    width: 100%;
  }

  .tag-btn, .upload-btn {
    flex: 1;
    justify-content: center;
  }

  .filter-bar {
    flex-direction: column;
    align-items: stretch;
  }

  .filter-left {
    flex-direction: column;
  }

  .search-input {
    min-width: auto;
    width: 100%;
  }

  .view-tabs {
    justify-content: center;
  }
}
</style>
