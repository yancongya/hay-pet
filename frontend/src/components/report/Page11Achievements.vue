<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import type { AnnualReportData } from '@/utils/report'
import { achievementsInsight } from '@/utils/report'
import InsightLine from './InsightLine.vue'
import { FileText, Flame, Scale, Wallet, Calendar, Camera, Heart, Award } from 'lucide-vue-next'

const props = defineProps<{
  data: AnnualReportData
}>()

const { t } = useI18n()
const insight = achievementsInsight(props.data)
const isVisible = ref(false)

onMounted(() => {
  setTimeout(() => {
    isVisible.value = true
  }, 200)
})

const iconMap: Record<string, any> = {
  FileText,
  Flame,
  Scale,
  Wallet,
  Calendar,
  Camera,
  Heart,
  Award,
}

function getIcon(iconName: string) {
  return iconMap[iconName] || Award
}

function getAchievementName(nameKey: string): string {
  try {
    return t(nameKey)
  } catch {
    return nameKey
  }
}
</script>

<template>
  <div class="achievements-page">
    <h2 class="page-title">成就墙</h2>
    <p class="page-subtitle">
      已解锁 {{ data.achievements.filter(a => a.unlocked).length }} / {{ data.achievements.length }}
    </p>

    <div class="achievements-grid" :class="{ visible: isVisible }">
      <div
        v-for="(achievement, index) in data.achievements"
        :key="achievement.id"
        class="achievement-card"
        :class="{ unlocked: achievement.unlocked, rare: achievement.rare && achievement.unlocked }"
        :style="{ transitionDelay: `${index * 100}ms` }"
      >
        <div class="achievement-icon">
          <component :is="getIcon(achievement.icon)" :size="24" />
        </div>
        <div class="achievement-name">
          {{ getAchievementName(achievement.nameKey) }}
        </div>
        <div v-if="achievement.rare && achievement.unlocked" class="rare-badge">稀有</div>
      </div>
    </div>

    <div class="insight-container">
      <InsightLine :text-key="insight.textKey" :args="insight.args" />
    </div>
  </div>
</template>

<style scoped>
.achievements-page {
  padding: 2rem;
}

.page-title {
  text-align: center;
  font-size: 1.5rem;
  font-weight: 700;
  margin: 0;
  font-family: var(--font-handwrite, sans-serif);
}

.page-subtitle {
  text-align: center;
  font-size: 0.875rem;
  color: var(--color-text-secondary);
  margin: 0.5rem 0 2rem;
}

.achievements-grid {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 1rem;
}

.achievements-grid.visible .achievement-card {
  opacity: 1;
  transform: translateY(0);
}

.achievement-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  padding: 1.25rem;
  text-align: center;
  opacity: 0;
  transform: translateY(10px);
  transition: all var(--duration-normal) var(--ease-out);
  position: relative;
}

.achievement-card.unlocked {
  background: var(--color-bg-elevated);
}

.achievement-card:not(.unlocked) {
  opacity: 0.4;
  filter: grayscale(1);
}

.achievement-card.rare {
  border-color: var(--color-warning);
  box-shadow: 0 0 20px rgba(255, 179, 71, 0.3);
}

.achievement-icon {
  width: 48px;
  height: 48px;
  background: var(--color-primary-bg);
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  justify-content: center;
  margin: 0 auto 0.5rem;
  color: var(--color-primary);
}

.achievement-card.rare .achievement-icon {
  background: linear-gradient(135deg, var(--color-warning), var(--color-error));
  color: white;
}

.achievement-name {
  font-size: 0.75rem;
  font-weight: 600;
  color: var(--color-text);
}

.rare-badge {
  position: absolute;
  top: -6px;
  right: -6px;
  background: linear-gradient(135deg, var(--color-warning), var(--color-error));
  color: white;
  font-size: 0.5rem;
  font-weight: 700;
  padding: 2px 6px;
  border-radius: var(--radius-full, 9999px);
}

.insight-container {
  margin-top: 2rem;
  text-align: center;
  padding: 1rem;
  background: var(--color-bg-secondary);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
}

@media (max-width: 768px) {
  .achievements-page {
    padding: 1rem;
  }

  .achievements-grid {
    grid-template-columns: repeat(2, 1fr);
    gap: 0.75rem;
  }

  .achievement-card {
    padding: 1rem;
  }

  .achievement-icon {
    width: 40px;
    height: 40px;
  }
}
</style>
