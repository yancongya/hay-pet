<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { TrendingUp, TrendingDown, Scale, DollarSign, ClipboardList } from 'lucide-vue-next'
import LineChart from '@/components/charts/LineChart.vue'

interface Props {
  weight: { current: number; previous: number; trend: Array<{ date: string; value: number }> }
  expense: { current: number; previous: number; total: number; dailyAvg: number; trend: Array<{ date: string; value: number }> }
  eventCount: number
  monthlyEventCount?: number
  viewMode?: 'all' | 'weight' | 'expense' | 'event'
}

const props = withDefaults(defineProps<Props>(), {
  viewMode: 'all',
  monthlyEventCount: 0,
})

const { t } = useI18n()

const allMetrics = computed(() => [
  {
    icon: Scale,
    label: t('insights.tab.weight'),
    value: `${props.weight.current} kg`,
    change: +(props.weight.current - props.weight.previous).toFixed(1),
    unit: 'kg',
    color: '#10b981',
    trend: props.weight.trend,
    type: 'weight' as const,
  },
  {
    icon: DollarSign,
    label: t('insights.tab.expense'),
    value: `¥${props.expense.total}`,
    change: +(props.expense.total - props.expense.previous).toFixed(0),
    unit: t('common.unit.yuan'),
    color: '#8b5cf6',
    trend: props.expense.trend,
    type: 'expense' as const,
  },
  {
    icon: ClipboardList,
    label: t('insights.tab.event'),
    value: `${props.eventCount}`,
    change: 0,
    unit: t('common.unit.times'),
    color: '#3b82f6',
    trend: [],
    type: 'event' as const,
  },
])

const visibleMetrics = computed(() => {
  if (props.viewMode === 'all') return allMetrics.value
  return allMetrics.value.filter(m => m.type === props.viewMode)
})
</script>

<template>
  <div class="insights-hero" :class="`view-${viewMode}`">
    <div
      v-for="m in visibleMetrics"
      :key="m.label"
      class="hero-card"
      :style="{ '--accent': m.color }"
    >
      <div class="hero-header">
        <div class="hero-icon">
          <component :is="m.icon" :size="16" :stroke-width="2" />
        </div>
        <span class="hero-label">{{ m.label }}</span>
      </div>
      <div class="hero-value">{{ m.value }}</div>
      <div class="hero-change" v-if="m.change !== 0">
        <TrendingUp v-if="m.change > 0" :size="12" />
        <TrendingDown v-else :size="12" />
        <span :class="m.change > 0 ? 'up' : 'down'">
          {{ m.change > 0 ? '+' : '' }}{{ m.change }} {{ m.unit }}
        </span>
      </div>
      <div v-if="m.trend.length > 1" class="hero-sparkline">
        <LineChart :data="m.trend" :color="m.color" :height="60" sparkline />
      </div>
    </div>
  </div>
</template>

<style scoped>
.insights-hero {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 10px;
}

.insights-hero.view-weight,
.insights-hero.view-expense,
.insights-hero.view-event {
  grid-template-columns: 1fr;
}

@media (max-width: 768px) {
  .insights-hero {
    grid-template-columns: repeat(3, 1fr);
    gap: 8px;
  }
  .insights-hero.view-weight,
  .insights-hero.view-expense,
  .insights-hero.view-event {
    grid-template-columns: 1fr;
  }
}

.hero-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  padding: 12px;
  display: flex;
  flex-direction: column;
  gap: 6px;
  transition: all var(--duration-normal) var(--ease-bounce);
}

.hero-card:hover {
  border-color: var(--accent);
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.hero-header {
  display: flex;
  align-items: center;
  gap: 6px;
}

.hero-icon {
  width: 24px;
  height: 24px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: color-mix(in srgb, var(--accent) 12%, transparent);
  color: var(--accent);
}

.hero-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

.hero-value {
  font-size: 20px;
  font-weight: 800;
  color: var(--color-text);
  line-height: 1.1;
  font-family: var(--font-handwrite);
}

@media (max-width: 768px) {
  .hero-value {
    font-size: 17px;
  }
}

.hero-change {
  display: flex;
  align-items: center;
  gap: 3px;
  font-size: 11px;
  font-weight: 600;
}

.hero-change .up {
  color: var(--color-success, #10b981);
}

.hero-change .down {
  color: var(--color-error, #ef4444);
}

.hero-sparkline {
  margin-top: 2px;
  height: 60px;
}
</style>
