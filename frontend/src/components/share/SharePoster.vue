<script setup lang="ts">
import { computed, ref } from 'vue'
import { Award, PawPrint } from 'lucide-vue-next'
import QRCode from './QRCode.vue'

interface Props {
  year: number
  petName: string
  petAvatar?: string
  petType?: string
  petSpecies?: string
  petColor?: string
  stats: {
    label: string
    value: string
    icon?: string
  }[]
  achievements?: string[]
  shareLink?: string
}

const props = withDefaults(defineProps<Props>(), {
  petAvatar: '',
  petType: 'parrot',
  petSpecies: '',
  petColor: '',
  achievements: () => [],
  shareLink: 'https://github.com/haypet/haypet-2.0',
})

const posterRef = ref<HTMLElement>()

const title = computed(() => props.achievements[0] || '年度陪伴家')

defineExpose({
  posterRef,
})
</script>

<template>
  <div ref="posterRef" class="share-poster">
    <div class="poster-grid" />
    <div class="poster-sticker sticker-a"><PawPrint :size="24" /></div>
    <div class="poster-sticker sticker-b"><Award :size="22" /></div>

    <div class="poster-header">
      <span>Hay!Pet</span>
      <strong>{{ year }} 年度成长卡</strong>
    </div>

    <div class="pet-hero">
      <div class="pet-avatar">
        <img v-if="petAvatar" :src="petAvatar" :alt="petName" />
        <PawPrint v-else :size="42" />
      </div>
      <div>
        <p>{{ petName }}</p>
        <h1>{{ title }}</h1>
      </div>
    </div>

    <div class="stats-grid">
      <div v-for="stat in stats.slice(0, 4)" :key="stat.label" class="stat-card">
        <strong>{{ stat.value }}</strong>
        <span>{{ stat.label }}</span>
      </div>
    </div>

    <div class="poster-note">
      这一年，普通日子也被认真保存了下来。
    </div>

    <div class="poster-footer">
      <div>
        <span>宠物成长记录</span>
        <strong>haypet annual story</strong>
      </div>
      <QRCode :text="shareLink" :size="64" />
    </div>
  </div>
</template>

<style scoped>
.share-poster {
  --poster-panel-bg: color-mix(in srgb, var(--color-bg-elevated) 84%, transparent);
  --poster-soft-bg: color-mix(in srgb, var(--color-bg-elevated) 74%, transparent);
  --poster-grid-line: rgba(255, 140, 66, 0.08);

  position: relative;
  width: 360px;
  aspect-ratio: 9 / 16;
  overflow: hidden;
  border-radius: var(--sketch-radius-lg, 18px 14px 20px 16px);
  border: 2px solid var(--color-border);
  background:
    radial-gradient(circle at 16% 12%, rgba(255, 140, 66, 0.22), transparent 32%),
    radial-gradient(circle at 84% 18%, rgba(126, 200, 160, 0.2), transparent 30%),
    linear-gradient(135deg, var(--color-bg), var(--color-primary-bg));
  color: var(--color-text);
  font-family: var(--font-handwrite, var(--font-family, sans-serif));
}

:global(.dark) .share-poster {
  --poster-panel-bg: color-mix(in srgb, var(--color-bg-elevated) 88%, transparent);
  --poster-soft-bg: color-mix(in srgb, var(--color-bg-secondary) 76%, transparent);
  --poster-grid-line: rgba(255, 163, 102, 0.08);

  background:
    radial-gradient(circle at 16% 12%, rgba(255, 140, 66, 0.18), transparent 32%),
    radial-gradient(circle at 84% 18%, rgba(126, 200, 160, 0.12), transparent 30%),
    linear-gradient(135deg, var(--color-bg), var(--color-bg-warm));
}

.poster-grid {
  position: absolute;
  inset: 0;
  opacity: 0.28;
  background-image:
    linear-gradient(var(--poster-grid-line) 1px, transparent 1px),
    linear-gradient(90deg, var(--poster-grid-line) 1px, transparent 1px);
  background-size: 22px 22px;
}

.poster-sticker {
  position: absolute;
  display: grid;
  place-items: center;
  width: 46px;
  height: 46px;
  border-radius: 50%;
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-primary);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.sticker-a {
  right: 24px;
  top: 96px;
  transform: rotate(9deg);
}

.sticker-b {
  left: 24px;
  bottom: 150px;
  transform: rotate(-8deg);
}

.poster-header,
.pet-hero,
.stats-grid,
.poster-note,
.poster-footer {
  position: relative;
  z-index: 1;
}

.poster-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 24px 22px 0;
  font-size: 0.72rem;
  color: var(--color-text-secondary);
}

.poster-header strong {
  color: var(--color-primary, #ff8c42);
}

.pet-hero {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 16px;
  padding: 34px 24px 22px;
  text-align: center;
}

.pet-avatar {
  width: 132px;
  aspect-ratio: 1;
  display: grid;
  place-items: center;
  overflow: hidden;
  border-radius: 44% 56% 50% 50%;
  border: 3px solid var(--color-primary);
  background: var(--color-bg-elevated);
  color: var(--color-primary);
  box-shadow: 0 18px 42px rgba(255, 140, 66, 0.22);
}

.pet-avatar img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.pet-hero p {
  margin: 0 0 6px;
  color: var(--color-text-secondary);
  font-weight: 700;
}

.pet-hero h1 {
  margin: 0;
  color: var(--color-text);
  font-size: 2.2rem;
  line-height: 1.05;
  letter-spacing: 0;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
  padding: 0 22px;
}

.stat-card {
  min-height: 92px;
  display: flex;
  flex-direction: column;
  justify-content: center;
  padding: 14px;
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  background: var(--poster-soft-bg);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.stat-card strong {
  color: var(--color-primary);
  font-size: 1.8rem;
  line-height: 1;
}

.stat-card span {
  margin-top: 8px;
  color: var(--color-text-secondary);
  font-size: 0.78rem;
  font-weight: 700;
}

.poster-note {
  margin: 18px 22px 0;
  padding: 14px;
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text);
  font-size: 0.92rem;
  line-height: 1.6;
}

.poster-footer {
  position: absolute;
  left: 22px;
  right: 22px;
  bottom: 22px;
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: 16px;
}

.poster-footer div {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.poster-footer span {
  color: var(--color-text-secondary);
  font-size: 0.72rem;
}

.poster-footer strong {
  color: var(--color-text);
  font-size: 0.78rem;
}

@media (max-width: 400px) {
  .share-poster {
    width: 100%;
  }
}
</style>
