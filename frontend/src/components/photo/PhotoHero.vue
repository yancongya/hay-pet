<script setup lang="ts">
import { Camera, Calendar, Video, Heart } from 'lucide-vue-next'
import { useI18n } from 'vue-i18n'

const { t } = useI18n()

defineProps<{
  total: number
  thisMonth: number
  videoCount: number
  favoriteCount: number
}>()
</script>

<template>
  <div class="photo-hero">
    <div class="hero-content">
      <div class="hero-badge">
        <Camera :size="14" />
        <span>{{ t('photos.hero.badge') }}</span>
      </div>
      <div class="hero-big">{{ total }} <small>{{ t('photos.hero.photosUnit') }}</small></div>
      <div class="hero-tiles">
        <div class="tile">
          <span class="tile-label">{{ t('photos.hero.total') }}</span>
          <span class="tile-val">{{ total }}</span>
        </div>
        <div class="tile">
          <span class="tile-label">{{ t('photos.hero.thisMonth') }}</span>
          <span class="tile-val">{{ thisMonth }}</span>
        </div>
        <div class="tile">
          <span class="tile-label">{{ t('photos.hero.videos') }}</span>
          <span class="tile-val">{{ videoCount }}</span>
        </div>
        <div class="tile">
          <span class="tile-label">{{ t('photos.hero.favorites') }}</span>
          <span class="tile-val">{{ favoriteCount }}</span>
        </div>
      </div>
    </div>
    <div class="hero-icons">
      <div class="icon-item">
        <Camera :size="20" />
        <span>{{ total }}</span>
      </div>
      <div class="icon-item">
        <Calendar :size="20" />
        <span>{{ thisMonth }}</span>
      </div>
      <div class="icon-item">
        <Video :size="20" />
        <span>{{ videoCount }}</span>
      </div>
      <div class="icon-item">
        <Heart :size="20" />
        <span>{{ favoriteCount }}</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.photo-hero {
  display: flex;
  gap: 16px;
  padding: 20px;
  border-radius: 16px;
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

.hero-content {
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
  grid-template-columns: repeat(4, 1fr);
  gap: 6px;
  margin-top: 4px;
}

@media (max-width: 768px) {
  .hero-tiles { grid-template-columns: repeat(2, 1fr); }
}

.tile {
  padding: 8px 10px;
  border-radius: 10px;
  border: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
  backdrop-filter: blur(4px);
  display: flex;
  flex-direction: column;
  gap: 2px;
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

.hero-icons {
  flex: 0 0 40%;
  min-width: 200px;
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  padding: 12px;
  border-radius: 12px;
  border: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
  backdrop-filter: blur(4px);
  align-items: center;
  justify-content: center;
}

@media (max-width: 768px) {
  .hero-icons { flex: none; min-width: 0; }
}

.icon-item {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
  color: var(--color-primary);
  font-size: 12px;
  font-weight: 600;
  font-family: var(--font-handwrite);
}
</style>
