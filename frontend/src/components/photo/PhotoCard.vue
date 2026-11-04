<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { Heart, Play } from 'lucide-vue-next'
import { usePhotosStore, type Photo } from '@/stores/photos'
import { resolveMediaUrl } from '@/api/media'
import LazyImage from './LazyImage.vue'

const { t } = useI18n()
const photosStore = usePhotosStore()

const props = defineProps<{
  photo: Photo
}>()

const emit = defineEmits<{
  click: [photo: Photo]
  toggleFavorite: [photo: Photo]
  delete: [photo: Photo]
  tagClick: [tag: string]
}>()

const sourceLabel = computed(() => {
  return props.photo.source === 'manual'
    ? t('photos.card.sourceManual')
    : t('photos.card.sourceRecord')
})

const formattedDate = computed(() => {
  const d = new Date(props.photo.taken_at || props.photo.created_at)
  return d.toLocaleDateString()
})

const thumbnailUrl = computed(() => {
  const metadata = typeof props.photo.metadata === 'string'
    ? (() => { try { return JSON.parse(props.photo.metadata) } catch { return {} } })()
    : (props.photo.metadata || {})
  return resolveMediaUrl(props.photo.thumbnail_url || (typeof metadata?.thumbnail_url === 'string' ? metadata.thumbnail_url : props.photo.url))
})
const displayUrl = computed(() => props.photo.type === 'video' ? props.photo.url : thumbnailUrl.value)
const displayTags = computed(() => photosStore.getPhotoTags(props.photo))

function handleClick() {
  emit('click', props.photo)
}

function handleToggleFavorite(e: Event) {
  e.stopPropagation()
  emit('toggleFavorite', props.photo)
}

function handleTagClick(e: Event, tag: string) {
  e.stopPropagation()
  emit('tagClick', tag)
}
</script>

<template>
  <div class="photo-card" @click="handleClick">
    <!-- Image / Video Thumbnail -->
    <div class="card-media">
      <LazyImage
        :src="displayUrl"
        :alt="photosStore.getPhotoDisplayName(photo)"
        :type="photo.type === 'video' ? 'video' : 'image'"
        :poster="photo.type === 'video' ? thumbnailUrl : undefined"
        class="media-lazy"
      />
      <!-- Video Play Overlay -->
      <div v-if="photo.type === 'video'" class="video-overlay">
        <Play :size="24" fill="currentColor" />
      </div>
      <!-- Source Badge (top-left) -->
      <span class="source-badge" :class="photo.source">
        {{ sourceLabel }}
      </span>
      <!-- Favorite Heart (top-right) -->
      <button class="fav-btn" :class="{ active: photo.is_favorite }" :disabled="photosStore.isPhotoPending(photo.id)" :title="t(photo.is_favorite ? 'photos.action.unfavorite' : 'photos.action.favorite')" @click="handleToggleFavorite">
        <Heart :size="16" :fill="photo.is_favorite ? 'currentColor' : 'none'" />
      </button>
      <!-- Tags Overlay (bottom) - clickable -->
      <div v-if="displayTags.length > 0" class="tags-overlay">
        <span v-for="tag in displayTags.slice(0, 3)" :key="tag.id" class="tag-chip" @click="handleTagClick($event, tag.id)">{{ tag.label }}</span>
        <span v-if="displayTags.length > 3" class="tag-chip">+{{ displayTags.length - 3 }}</span>
      </div>
    </div>
    <!-- Info Below Image -->
    <div class="card-info">
      <span class="card-name">{{ photosStore.getPhotoDisplayName(photo) }}</span>
      <span class="card-date">{{ formattedDate }}</span>
    </div>
  </div>
</template>

<style scoped>
.photo-card {
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  overflow: hidden;
  cursor: pointer;
  transition: all var(--duration-normal) var(--ease-bounce);
  box-shadow: var(--sketch-shadow);
}

.photo-card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}

.photo-card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}

.card-media {
  position: relative;
  width: 100%;
  aspect-ratio: 4 / 3;
  overflow: hidden;
  background: var(--color-bg);
}

.media-img {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
  transition: transform var(--duration-normal) var(--ease-out);
}

.photo-card:hover .media-lazy {
  transform: scale(1.03);
}

.media-lazy {
  width: 100%;
  height: 100%;
  transition: transform var(--duration-normal) var(--ease-out);
}

.video-overlay {
  position: absolute;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.3);
  color: white;
  pointer-events: none;
}

.source-badge {
  position: absolute;
  top: 8px;
  left: 8px;
  padding: 2px 8px;
  border-radius: var(--radius-full);
  font-size: 10px;
  font-weight: 700;
  font-family: var(--font-handwrite);
  backdrop-filter: blur(8px);
  pointer-events: none;
}

.source-badge.manual {
  background: rgba(126, 200, 160, 0.85);
  color: white;
}

.source-badge.record {
  background: rgba(116, 185, 255, 0.85);
  color: white;
}

.fav-btn {
  position: absolute;
  top: 8px;
  right: 8px;
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 50%;
  border: none;
  background: rgba(255, 255, 255, 0.8);
  backdrop-filter: blur(8px);
  color: var(--color-text-tertiary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  min-height: auto !important;
}

.fav-btn:hover {
  transform: scale(1.1);
}

.fav-btn.active {
  color: var(--color-error);
  background: rgba(255, 255, 255, 0.9);
}

.tags-overlay {
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  padding: 6px 8px;
  display: flex;
  gap: 4px;
  flex-wrap: wrap;
  background: linear-gradient(transparent, rgba(0, 0, 0, 0.45));
}

.tag-chip {
  max-width: 100%;
  overflow: hidden;
  text-overflow: ellipsis;
  padding: 1px 7px;
  border-radius: var(--radius-full);
  font-size: 10px;
  font-weight: 600;
  color: white;
  background: rgba(255, 255, 255, 0.25);
  backdrop-filter: blur(4px);
  white-space: nowrap;
  cursor: pointer;
  transition: background var(--duration-fast);
}

.tag-chip:hover {
  background: rgba(255, 255, 255, 0.45);
}

.card-info {
  padding: 8px 10px;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.card-name {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.card-date {
  font-size: 11px;
  color: var(--color-text-tertiary);
  font-family: var(--font-handwrite);
}
</style>
