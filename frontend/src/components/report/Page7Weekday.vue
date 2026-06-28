<script setup lang="ts">
import type { AnnualReportData } from '@/utils/report'
import { weekdayInsight } from '@/utils/report'
import BigNumber from './BigNumber.vue'
import InsightLine from './InsightLine.vue'
import { Calendar, PartyPopper } from 'lucide-vue-next'

const props = defineProps<{
  data: AnnualReportData
}>()

const insight = weekdayInsight(props.data)

function getBarWidth(value: number, max: number): string {
  return max > 0 ? `${(value / max) * 100}%` : '0%'
}

const maxAvg = Math.max(props.data.weekdayAvgExpense, props.data.weekendAvgExpense, 1)
</script>

<template>
  <div class="weekday-page">
    <h2 class="page-title">工作日 vs 周末</h2>
    <p class="page-subtitle">消费习惯对比</p>

    <div class="comparison-grid">
      <div class="comparison-card">
        <div class="card-icon">
          <Calendar :size="28" />
        </div>
        <div class="card-title">工作日</div>
        <BigNumber :value="data.weekdayAvgExpense" prefix="¥" :decimals="0" />
        <div class="card-subtitle">日均花费</div>
        <div class="bar-track">
          <div
            class="bar-fill weekday"
            :style="{ width: getBarWidth(data.weekdayAvgExpense, maxAvg) }"
          />
        </div>
      </div>

      <div class="comparison-card">
        <div class="card-icon">
          <PartyPopper :size="28" />
        </div>
        <div class="card-title">周末</div>
        <BigNumber :value="data.weekendAvgExpense" prefix="¥" :decimals="0" />
        <div class="card-subtitle">日均花费</div>
        <div class="bar-track">
          <div
            class="bar-fill weekend"
            :style="{ width: getBarWidth(data.weekendAvgExpense, maxAvg) }"
          />
        </div>
      </div>
    </div>

    <div class="boost-container" v-if="data.weekendBoost > 0">
      <div class="boost-badge">
        周末是工作日的 <strong>{{ data.weekendBoost.toFixed(1) }}</strong> 倍
      </div>
    </div>

    <div class="insight-container">
      <InsightLine :text-key="insight.textKey" :args="insight.args" />
    </div>
  </div>
</template>

<style scoped>
.weekday-page {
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

.comparison-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 1rem;
}

.comparison-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  padding: 1.5rem;
  text-align: center;
  transition: all var(--duration-normal) var(--ease-out);
}

.comparison-card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
}

.card-icon {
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

.card-title {
  font-size: 1rem;
  font-weight: 700;
  margin-bottom: 0.5rem;
}

.card-subtitle {
  font-size: 0.75rem;
  color: var(--color-text-secondary);
  margin-top: 0.25rem;
  margin-bottom: 1rem;
}

.bar-track {
  width: 100%;
  height: 8px;
  background: var(--color-bg-secondary);
  border-radius: 4px;
  overflow: hidden;
}

.bar-fill {
  height: 100%;
  border-radius: 4px;
  transition: width 1s cubic-bezier(0.16, 1, 0.3, 1);
}

.bar-fill.weekday {
  background: var(--color-primary);
}

.bar-fill.weekend {
  background: var(--color-secondary);
}

.boost-container {
  display: flex;
  justify-content: center;
  margin-top: 1.5rem;
}

.boost-badge {
  background: linear-gradient(135deg, var(--color-warning), var(--color-error));
  color: white;
  padding: 0.5rem 1.5rem;
  border-radius: var(--radius-full, 9999px);
  font-size: 0.875rem;
}

.insight-container {
  margin-top: 2rem;
  text-align: center;
  padding: 1rem;
  background: var(--color-bg-secondary);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
}

@media (max-width: 768px) {
  .weekday-page {
    padding: 1rem;
  }

  .comparison-grid {
    gap: 0.75rem;
  }

  .comparison-card {
    padding: 1rem;
  }
}
</style>
