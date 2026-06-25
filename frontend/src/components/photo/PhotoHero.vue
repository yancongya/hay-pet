<script setup lang="ts">
import { Camera, Calendar, Video, Heart, Tag } from 'lucide-vue-next'
import { useI18n } from 'vue-i18n'

const { t } = useI18n()

defineProps<{
  total: number
  thisMonth: number
  videoCount: number
  favoriteCount: number
  tags: string[]
  activeTag: string
}>()

const emit = defineEmits<{
  tagClick: [tag: string]
}>()
</script>

<template>
  <div class="photo-hero">
    <div class="hero-left">
      <div class="hero-badge">
        <Camera :size="14" />
        <span>{{ t('photos.hero.badge') }}</span>
      </div>
      <div class="hero-big">{{ total }} <small>{{ t('photos.hero.photosUnit') }}</small></div>
      <div class="hero-tiles">
        <div class="tile">
          <Calendar :size="14" class="tile-icon" />
          <span class="tile-label">{{ t('photos.hero.thisMonth') }}</span>
          <span class="tile-val">{{ thisMonth }}</span>
        </div>
        <div class="tile">
          <Video :size="14" class="tile-icon" />
          <span class="tile-label">{{ t('photos.hero.videos') }}</span>
          <span class="tile-val">{{ videoCount }}</span>
        </div>
        <div class="tile">
          <Heart :size="14" class="tile-icon" />
          <span class="tile-label">{{ t('photos.hero.favorites') }}</span>
          <span class="tile-val">{{ favoriteCount }}</span>
        </div>
      </div>
    </div>
    <div v-if="tags.length > 0" class="hero-tags">
      <div class="tags-header">
        <Tag :size="12" />
        <span>{{ t('photos.tag.all') }}</span>
      </div>
      <div class="tags-list">
        <button
          class="tag-chip"
          :class="{ active: activeTag === '' }"
          @click="emit('tagClick', '')"
        >{{ t('photos.filter.all') }}</button>
        <button
          v-for="tag in tags"
          :key="tag"
          class="tag-chip"
          :class="{ active: activeTag === tag }"
          @click="emit('tagClick', tag)"
        >{{ tag }}</button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.photo-hero {
  display: flex;
  gap: 16px;
  padding: 20px;
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-primary-border);
  background: var(--color-bg-warm);
  position: relative;
  overflow: hidden;
}

.photo-hero::before {
  content: '';
  position: absolute;
  right: -60px;
  top: -60px;
  width: 200px;
  height: 200px;
  border-radius: 50%;
  background: var(--color-primary-bg);
  filter: blur(40px);
  pointer-events: none;
}

@media (max-width: 768px) {
  .photo-hero {
    flex-direction: column;
    padding: 16px;
  }
}

.hero-left {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.hero-badge {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 11px;
  font-weight: 600;
  color: var(--color-primary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.hero-big {
  font-size: 32px;
  font-weight: 800;
  color: var(--color-text);
  line-height: 1.1;
  font-family: var(--font-handwrite);
}

.hero-big small {
  font-size: 16px;
  font-weight: 600;
  color: var(--color-text-secondary);
}

@media (max-width: 768px) {
  .hero-big { font-size: 26px; }
}

.hero-tiles {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 6px;
  margin-top: 4px;
}

@media (max-width: 768px) {
  .hero-tiles { grid-template-columns: repeat(3, 1fr); }
}

.tile {
  padding: 8px 10px;
  border-radius: var(--sketch-radius-sm);
  border: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
  backdrop-filter: blur(4px);
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.tile-icon {
  color: var(--color-text-tertiary);
  margin-bottom: 2px;
}

.tile-label {
  font-size: 10px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.tile-val {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

/* Tags Section */
.hero-tags {
  flex: 0 0 auto;
  min-width: 180px;
  max-width: 240px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  padding: 12px;
  border-radius: var(--sketch-radius-sm);
  border: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
  backdrop-filter: blur(4px);
}

@media (max-width: 768px) {
  .hero-tags {
    max-width: none;
    min-width: auto;
  }
}

.tags-header {
  display: flex;
  align-items: center;
  gap: 5px;
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.tags-list {
  display: flex;
  flex-wrap: wrap;
  gap: 4px;
}

.tag-chip {
  padding: 3px 10px;
  border-radius: var(--radius-full);
  font-size: 11px;
  font-weight: 600;
  font-family: var(--font-handwrite);
  color: var(--color-text-secondary);
  background: var(--color-bg);
  border: 1px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  min-height: auto;
}

.tag-chip:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.tag-chip.active {
  background: var(--color-primary);
  border-color: var(--color-primary);
  color: white;
}
</style>
