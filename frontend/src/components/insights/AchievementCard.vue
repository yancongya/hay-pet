<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import {
  Award,
  Calendar,
  Camera,
  FileText,
  Flame,
  Heart,
  Lock,
  Scale,
  Star,
  Wallet,
} from 'lucide-vue-next'
import type { Achievement } from '@/utils/achievements'

const { t } = useI18n()

const props = defineProps<{
  achievement: Achievement
  unlocked: boolean
  progress: number  // 0-1
}>()

const progressPercent = computed(() => Math.round(props.progress * 100))

const iconMap = {
  Award,
  Calendar,
  Camera,
  FileText,
  Flame,
  Heart,
  Scale,
  Wallet,
} as const

function getAchievementIcon(iconName: string) {
  return iconMap[iconName as keyof typeof iconMap] || Award
}
</script>

<template>
  <div class="achievement-card" :class="{ unlocked, rare: achievement.rare }">
    <div class="achievement-icon">
      <component :is="getAchievementIcon(achievement.icon)" :size="24" />
      <div v-if="unlocked" class="unlock-badge">
        <Star :size="10" fill="currentColor" />
      </div>
      <div v-else class="lock-badge">
        <Lock :size="10" />
      </div>
    </div>
    <div class="achievement-info">
      <span class="achievement-name">{{ t(achievement.nameKey) }}</span>
      <span class="achievement-desc">{{ t(achievement.descKey) }}</span>
      <div v-if="!unlocked" class="achievement-progress">
        <div class="progress-bar">
          <div class="progress-fill" :style="{ width: progressPercent + '%' }"></div>
        </div>
        <span class="progress-text">{{ progressPercent }}%</span>
      </div>
    </div>
    <div v-if="achievement.rare" class="rare-badge">
      <Award :size="12" />
    </div>
  </div>
</template>

<style scoped>
.achievement-card {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  transition: all var(--duration-fast) var(--ease-out);
  position: relative;
  overflow: hidden;
}

.achievement-card.unlocked {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.achievement-card.rare.unlocked {
  border-color: var(--color-warning);
  background: var(--color-warning-bg);
}

.achievement-icon {
  position: relative;
  width: 40px;
  height: 40px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: var(--radius-full);
  background: var(--color-bg);
  color: var(--color-text-tertiary);
  flex-shrink: 0;
}

.achievement-card.unlocked .achievement-icon {
  background: var(--color-primary);
  color: white;
}

.achievement-card.rare.unlocked .achievement-icon {
  background: var(--color-warning);
  color: white;
}

.unlock-badge {
  position: absolute;
  bottom: -2px;
  right: -2px;
  width: 16px;
  height: 16px;
  border-radius: var(--radius-full);
  background: var(--color-success);
  color: white;
  display: flex;
  align-items: center;
  justify-content: center;
}

.lock-badge {
  position: absolute;
  bottom: -2px;
  right: -2px;
  width: 16px;
  height: 16px;
  border-radius: var(--radius-full);
  background: var(--color-text-tertiary);
  color: white;
  display: flex;
  align-items: center;
  justify-content: center;
}

.achievement-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
  flex: 1;
  min-width: 0;
}

.achievement-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.achievement-desc {
  font-size: 12px;
  color: var(--color-text-tertiary);
}

.achievement-progress {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-top: 4px;
}

.progress-bar {
  flex: 1;
  height: 4px;
  border-radius: 2px;
  background: var(--color-border);
  overflow: hidden;
}

.progress-fill {
  height: 100%;
  border-radius: 2px;
  background: var(--color-primary);
  transition: width var(--duration-normal) var(--ease-out);
}

.progress-text {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  min-width: 30px;
  text-align: right;
}

.rare-badge {
  position: absolute;
  top: 8px;
  right: 8px;
  color: var(--color-warning);
}
</style>
