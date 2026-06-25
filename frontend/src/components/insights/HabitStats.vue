<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { TrendingDown, CalendarCheck, Activity } from 'lucide-vue-next'

interface Props {
  weightChangeRate: number
  dailyAvgExpense: number
  recordsPerDay: number
  totalDays: number
}

const props = defineProps<Props>()

const { t } = useI18n()

const stats = computed(() => [
  {
    icon: TrendingDown,
    label: t('insights.habit.weightChange'),
    value: `${props.weightChangeRate > 0 ? '+' : ''}${props.weightChangeRate.toFixed(1)}`,
    unit: t('common.unit.kgPerMonth'),
    color: props.weightChangeRate > 0 ? '#ef4444' : '#10b981',
    progress: Math.min(Math.abs(props.weightChangeRate) / 2 * 100, 100),
  },
  {
    icon: CalendarCheck,
    label: t('insights.habit.dailyExpense'),
    value: `¥${props.dailyAvgExpense.toFixed(0)}`,
    unit: t('common.unit.perDay'),
    color: '#8b5cf6',
    progress: Math.min(props.dailyAvgExpense / 200 * 100, 100),
  },
  {
    icon: Activity,
    label: t('insights.habit.recordFrequency'),
    value: props.recordsPerDay.toFixed(1),
    unit: t('common.unit.recordsPerDay'),
    color: '#3b82f6',
    progress: Math.min(props.recordsPerDay / 3 * 100, 100),
  },
])
</script>

<template>
  <div class="habit-stats">
    <div
      v-for="stat in stats"
      :key="stat.label"
      class="habit-card"
    >
      <div class="habit-icon" :style="{ background: stat.color + '15', color: stat.color }">
        <component :is="stat.icon" :size="18" :stroke-width="2" />
      </div>
      <div class="habit-info">
        <span class="habit-label">{{ stat.label }}</span>
        <div class="habit-value-row">
          <span class="habit-value">{{ stat.value }}</span>
          <span class="habit-unit">{{ stat.unit }}</span>
        </div>
        <div class="habit-bar">
          <div
            class="habit-bar-fill"
            :style="{ width: stat.progress + '%', background: stat.color }"
          />
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.habit-stats {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 10px;
}

@media (max-width: 768px) {
  .habit-stats {
    grid-template-columns: 1fr;
    gap: 8px;
  }
}

.habit-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  padding: 12px;
  display: flex;
  align-items: center;
  gap: 10px;
  transition: all var(--duration-normal) var(--ease-bounce);
}

.habit-card:hover {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

@media (max-width: 768px) {
  .habit-card {
    padding: 10px 12px;
  }
}

.habit-icon {
  width: 36px;
  height: 36px;
  border-radius: 10px;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.habit-info {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 3px;
}

.habit-label {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

.habit-value-row {
  display: flex;
  align-items: baseline;
  gap: 3px;
}

.habit-value {
  font-size: 18px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  line-height: 1.1;
}

@media (max-width: 768px) {
  .habit-value {
    font-size: 16px;
  }
}

.habit-unit {
  font-size: 11px;
  color: var(--color-text-tertiary);
}

.habit-bar {
  height: 3px;
  background: var(--color-border);
  border-radius: 2px;
  overflow: hidden;
}

.habit-bar-fill {
  height: 100%;
  border-radius: 2px;
  transition: width 0.6s var(--ease-bounce);
}
</style>
