<script setup lang="ts">
import { computed } from 'vue'
import MediaDisplay from '@/components/common/MediaDisplay.vue'
import { useI18n } from 'vue-i18n'
import { Calendar, Heart, Play } from 'lucide-vue-next'
import type { Photo } from '@/stores/photos'

const { t } = useI18n()

const props = defineProps<{
  photos: Photo[]
}>()

const emit = defineEmits<{
  photoClick: [index: number]
  toggleFavorite: [photo: Photo]
  tagClick: [tag: string]
}>()

interface MonthGroup {
  key: string
  label: string
  photos: Photo[]
}

const monthGroups = computed<MonthGroup[]>(() => {
  const map = new Map<string, Photo[]>()
  for (const photo of props.photos) {
    const key = photo.created_at.slice(0, 7)
    if (!map.has(key)) map.set(key, [])
    map.get(key)!.push(photo)
  }
  return Array.from(map.entries())
    .sort(([a], [b]) => b.localeCompare(a))
    .map(([key, photos]) => {
      const [year, month] = key.split('-')
      return {
        key,
        label: t('photos.timeline.monthFormat', { year, month: String(Number(month)) }),
        photos,
      }
    })
})

function getGlobalIndex(photo: Photo): number {
  return props.photos.findIndex(p => p.id === photo.id)
}
</script>

<template>
  <div class="photo-timeline">
    <div v-for="group in monthGroups" :key="group.key" class="month-section">
      <div class="month-header">
        <div class="month-dot" />
        <div class="month-label">
          <Calendar :size="14" />
          <span>{{ group.label }}</span>
        </div>
        <span class="month-count">{{ group.photos.length }} {{ t('photos.timeline.photosUnit') }}</span>
      </div>
      <div class="month-grid">
        <div
          v-for="photo in group.photos"
          :key="photo.id"
          class="timeline-photo"
          @click="emit('photoClick', getGlobalIndex(photo))"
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
    </div>
  </div>
</template>

<style scoped>
.photo-timeline {
  display: flex;
  flex-direction: column;
  gap: 0;
  position: relative;
  padding-left: 24px;
}

.photo-timeline::before {
  content: '';
  position: absolute;
  left: 7px;
  top: 0;
  bottom: 0;
  width: 2px;
  background: var(--color-border);
}

.month-section {
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding: 12px 0;
}

.month-header {
  display: flex;
  align-items: center;
  gap: 10px;
  position: relative;
}

.month-dot {
  position: absolute;
  left: -21px;
  width: 10px;
  height: 10px;
  border-radius: var(--radius-full);
  background: var(--color-primary);
  border: 2px solid var(--color-bg);
  box-shadow: var(--sketch-shadow);
}

.month-label {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 15px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.month-label::after {
  content: '';
  flex: 1;
  height: 1px;
  background: var(--color-border);
  margin-left: 8px;
}

.month-count {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  white-space: nowrap;
  font-family: var(--font-handwrite);
}

.month-grid {
  display: grid;
  grid-template-columns: repeat(6, 1fr);
  gap: 8px;
}

@media (max-width: 992px) {
  .month-grid { grid-template-columns: repeat(4, 1fr); }
}

@media (max-width: 576px) {
  .month-grid { grid-template-columns: repeat(3, 1fr); }
}

.timeline-photo {
  position: relative;
  aspect-ratio: 1;
  border-radius: var(--sketch-radius-sm);
  overflow: hidden;
  border: 1.5px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-normal) var(--ease-bounce);
  box-shadow: var(--sketch-shadow);
}

.timeline-photo:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}

.timeline-photo:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}

.timeline-photo img,
.timeline-photo video {
  width: 100%;
  height: 100%;
  object-fit: cover;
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
  top: 4px;
  right: 4px;
  width: 20px;
  height: 20px;
  border-radius: var(--radius-full);
  background: var(--color-error);
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 10px;
  color: white;
}
</style>
