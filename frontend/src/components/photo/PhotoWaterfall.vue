<script setup lang="ts">
import { Heart, Play } from 'lucide-vue-next'
import MediaDisplay from '@/components/common/MediaDisplay.vue'
import type { Photo } from '@/stores/photos'

defineProps<{
  photos: Photo[]
}>()

const emit = defineEmits<{
  photoClick: [index: number]
  toggleFavorite: [photo: Photo]
  tagClick: [tag: string]
}>()
</script>

<template>
  <div class="photo-waterfall">
    <div
      v-for="(photo, index) in photos"
      :key="photo.id"
      class="waterfall-item"
      @click="emit('photoClick', index)"
    >
      <MediaDisplay v-if="photo.type === 'image'" :src="photo.url" :alt="photo.name" loading="lazy" />
      <MediaDisplay v-else type="video" :src="photo.url" muted preload="metadata" />
      <div v-if="photo.type === 'video'" class="video-play">
        <Play :size="18" fill="currentColor" />
      </div>
      <div v-if="photo.is_favorite" class="fav-badge">
        <Heart :size="12" fill="currentColor" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.photo-waterfall {
  column-count: 4;
  column-gap: 12px;
}

@media (max-width: 992px) {
  .photo-waterfall { column-count: 3; }
}

@media (max-width: 576px) {
  .photo-waterfall { column-count: 2; }
}

.waterfall-item {
  break-inside: avoid;
  margin-bottom: 12px;
  position: relative;
  border-radius: var(--sketch-radius);
  overflow: hidden;
  border: 1.5px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-normal) var(--ease-bounce);
  box-shadow: var(--sketch-shadow);
}

.waterfall-item:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}

.waterfall-item:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}

.waterfall-item img,
.waterfall-item video {
  width: 100%;
  display: block;
}

.video-play {
  position: absolute;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.3);
  color: white;
  font-size: 18px;
  pointer-events: none;
}

.fav-badge {
  position: absolute;
  top: 6px;
  right: 6px;
  width: 22px;
  height: 22px;
  border-radius: var(--radius-full);
  background: var(--color-error);
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 11px;
  color: white;
}
</style>
