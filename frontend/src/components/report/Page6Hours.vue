<script setup lang="ts">
import type { AnnualReportData } from '@/utils/report'
import { hoursInsight } from '@/utils/report'
import InsightLine from './InsightLine.vue'
import { Moon, Sunrise, Sun, Sunset } from 'lucide-vue-next'

const props = defineProps<{
  data: AnnualReportData
}>()

const insight = hoursInsight(props.data)

const maxCount = Math.max(...props.data.hourBuckets.map(h => h.count), 1)

function getBarWidth(count: number): string {
  return `${(count / maxCount) * 100}%`
}

const iconMap: Record<string, any> = {
  night: Moon,
  morning: Sunrise,
  afternoon: Sun,
  evening: Sunset,
}

function getHourIcon(bucket: string) {
  return iconMap[bucket] || Sun
}

const peakBucket = props.data.hourBuckets.reduce((max, h) => h.count > max.count ? h : max, props.data.hourBuckets[0])
</script>

<template>
  <div class="hours-page">
    <h2 class="page-title">时段分布</h2>
    <p class="page-subtitle">一天中哪个时段记录最多</p>

    <div class="hours-grid">
      <div
        v-for="hour in data.hourBuckets"
        :key="hour.bucket"
        class="hour-card"
        :class="{ peak: hour.bucket === peakBucket.bucket }"
      >
        <div class="hour-icon">
          <component :is="getHourIcon(hour.bucket)" :size="28" />
        </div>
        <div class="hour-label">{{ hour.label }}</div>
        <div class="hour-range">{{ hour.range }}</div>
        <div class="hour-bar-track">
          <div class="hour-bar-fill" :style="{ width: getBarWidth(hour.count) }" />
        </div>
        <div class="hour-count">{{ hour.count }} 笔</div>
        <div v-if="hour.bucket === peakBucket.bucket" class="peak-badge">PEAK</div>
      </div>
    </div>

    <div class="insight-container">
      <InsightLine :text-key="insight.textKey" :args="insight.args" />
    </div>
  </div>
</template>

<style scoped>
.hours-page {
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

.hours-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 1rem;
}

.hour-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  padding: 1rem;
  text-align: center;
  position: relative;
  transition: all var(--duration-normal) var(--ease-out);
}

.hour-card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
}

.hour-card.peak {
  border-color: var(--color-warning);
}

.hour-icon {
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

.hour-label {
  font-size: 1rem;
  font-weight: 700;
}

.hour-range {
  font-size: 0.75rem;
  color: var(--color-text-secondary);
  margin-bottom: 0.75rem;
}

.hour-bar-track {
  width: 100%;
  height: 8px;
  background: var(--color-bg-secondary);
  border-radius: 4px;
  overflow: hidden;
  margin-bottom: 0.5rem;
}

.hour-bar-fill {
  height: 100%;
  background: var(--color-primary);
  border-radius: 4px;
  transition: width 1s cubic-bezier(0.16, 1, 0.3, 1);
}

.hour-card.peak .hour-bar-fill {
  background: var(--color-warning);
}

.hour-count {
  font-size: 0.875rem;
  font-weight: 600;
}

.peak-badge {
  position: absolute;
  top: -8px;
  right: -8px;
  background: var(--color-warning);
  color: white;
  font-size: 0.625rem;
  font-weight: 700;
  padding: 2px 8px;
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
  .hours-page {
    padding: 1rem;
  }

  .hours-grid {
    gap: 0.75rem;
  }

  .hour-card {
    padding: 0.75rem;
  }

  .hour-icon {
    width: 40px;
    height: 40px;
  }
}
</style>
