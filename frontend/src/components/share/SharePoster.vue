<script setup lang="ts">
import { ref, computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { PawPrint } from 'lucide-vue-next'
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

const { t } = useI18n()

const posterRef = ref<HTMLElement>()

defineExpose({
  posterRef,
})

// 翻译宠物类型
function getTypeLabel(type: string): string {
  const key = `pet.type.${type}`
  return t(key) !== key ? t(key) : type
}

// 翻译品种
function getSpeciesLabel(type: string, species: string): string {
  if (!species) return ''
  if (type === 'parrot') {
    const key = `parrot.breed.${species}`
    return t(key) !== key ? t(key) : species
  }
  return species
}

// 翻译颜色
function getColorLabel(type: string, color: string): string {
  if (!color) return ''
  if (type === 'parrot') {
    const key = `parrot.color.${color}`
    return t(key) !== key ? t(key) : color
  }
  return color
}

// 获取完整的宠物描述
const petDescription = computed(() => {
  const parts = []
  if (props.petType) parts.push(getTypeLabel(props.petType))
  if (props.petSpecies) parts.push(getSpeciesLabel(props.petType, props.petSpecies))
  if (props.petColor) parts.push(getColorLabel(props.petType, props.petColor))
  return parts.join(' · ')
})
</script>

<template>
  <div ref="posterRef" class="share-poster">
    <!-- 背景装饰 -->
    <div class="poster-bg">
      <div class="glow glow-1" />
      <div class="glow glow-2" />
    </div>

    <!-- 内容 -->
    <div class="poster-content">
      <!-- Header -->
      <div class="poster-header">
        <div class="logo-icon">
          <PawPrint :size="20" />
        </div>
        <span class="logo-text">Hay!Pet</span>
      </div>

      <!-- 年份 -->
      <div class="poster-year">{{ year }}</div>

      <!-- 宠物信息 -->
      <div class="pet-info">
        <div class="pet-avatar">
          <img v-if="petAvatar" :src="petAvatar" :alt="petName" />
          <div v-else class="avatar-placeholder">
            <PawPrint :size="24" />
          </div>
        </div>
        <div class="pet-details">
          <div class="pet-name">{{ petName }}</div>
          <div v-if="petDescription" class="pet-meta">
            {{ petDescription }}
          </div>
        </div>
      </div>

      <!-- 数据统计 -->
      <div class="stats-grid">
        <div v-for="(stat, index) in stats.slice(0, 4)" :key="index" class="stat-item">
          <div class="stat-value">{{ stat.value }}</div>
          <div class="stat-label">{{ stat.label }}</div>
        </div>
      </div>

      <!-- 成就展示 -->
      <div v-if="achievements.length > 0" class="achievements-section">
        <div class="achievements-title">🏆 {{ t('share.achievements') }}</div>
        <div class="achievements-list">
          <span v-for="(achievement, index) in achievements.slice(0, 6)" :key="index" class="achievement-badge">
            {{ achievement }}
          </span>
        </div>
      </div>

      <!-- 底部 -->
      <div class="poster-footer">
        <div class="footer-info">
          <div class="footer-text">Hay!Pet · 宠物成长记录</div>
          <div class="footer-link">{{ shareLink }}</div>
        </div>
        <QRCode :text="shareLink" :size="64" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.share-poster {
  position: relative;
  width: 360px;
  aspect-ratio: 9 / 16;
  background: #1a1510;
  border-radius: 16px;
  overflow: hidden;
  font-family: var(--font-handwrite, sans-serif);
}

.poster-bg {
  position: absolute;
  inset: 0;
  overflow: hidden;
}

.glow {
  position: absolute;
  border-radius: 50%;
  filter: blur(80px);
}

.glow-1 {
  width: 200px;
  height: 200px;
  top: -60px;
  right: -60px;
  background: rgba(255, 140, 66, 0.3);
}

.glow-2 {
  width: 160px;
  height: 160px;
  bottom: -40px;
  left: -40px;
  background: rgba(255, 140, 66, 0.15);
}

.poster-content {
  position: relative;
  z-index: 1;
  height: 100%;
  display: flex;
  flex-direction: column;
  padding: 24px 20px;
}

.poster-header {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 16px;
}

.logo-icon {
  font-size: 1.25rem;
}

.logo-text {
  font-size: 0.875rem;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.6);
  letter-spacing: 0.5px;
}

.poster-year {
  font-size: 4rem;
  font-weight: 800;
  line-height: 1;
  background: linear-gradient(135deg, #ff8c42 0%, #ffd700 50%, #ff8c42 100%);
  background-clip: text;
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  margin-bottom: 24px;
}

.pet-info {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 24px;
}

.pet-avatar {
  width: 48px;
  height: 48px;
  border-radius: 50%;
  overflow: hidden;
  border: 2px solid rgba(255, 255, 255, 0.2);
}

.pet-avatar img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.avatar-placeholder {
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(255, 255, 255, 0.1);
  color: white;
  font-size: 1.25rem;
  font-weight: 700;
}

.pet-details {
  flex: 1;
}

.pet-name {
  font-size: 1.25rem;
  font-weight: 700;
  color: white;
}

.pet-meta {
  font-size: 0.75rem;
  color: rgba(255, 255, 255, 0.5);
}

.stats-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 12px;
  margin-bottom: 24px;
}

.stat-item {
  background: rgba(255, 255, 255, 0.06);
  border-radius: 12px;
  padding: 16px;
  text-align: center;
}

.stat-value {
  font-size: 1.5rem;
  font-weight: 700;
  color: white;
  margin-bottom: 4px;
}

.stat-label {
  font-size: 0.625rem;
  color: rgba(255, 255, 255, 0.4);
  text-transform: uppercase;
  letter-spacing: 0.5px;
}

.achievements-section {
  margin-bottom: 24px;
}

.achievements-title {
  font-size: 0.75rem;
  color: rgba(255, 255, 255, 0.5);
  margin-bottom: 8px;
}

.achievements-list {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.achievement-badge {
  font-size: 0.625rem;
  color: rgba(255, 255, 255, 0.7);
  background: rgba(255, 255, 255, 0.08);
  padding: 4px 10px;
  border-radius: 12px;
}

.poster-footer {
  margin-top: auto;
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
}

.footer-info {
  flex: 1;
}

.footer-text {
  font-size: 0.625rem;
  color: rgba(255, 255, 255, 0.4);
  margin-bottom: 4px;
}

.footer-link {
  font-size: 0.5rem;
  color: rgba(255, 255, 255, 0.3);
  word-break: break-all;
}

@media (max-width: 400px) {
  .share-poster {
    width: 100%;
  }
}
</style>
