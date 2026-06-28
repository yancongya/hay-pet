<script setup lang="ts">
import { ref, onMounted } from 'vue'
import type { AnnualReportData } from '@/utils/report'

const props = defineProps<{
  data: AnnualReportData
}>()

const isVisible = ref(false)

onMounted(() => {
  setTimeout(() => {
    isVisible.value = true
  }, 100)
})

const maxExpense = Math.max(...props.data.monthlyData.map(m => m.expenses), 1)

function getBarHeight(expense: number): string {
  return `${(expense / maxExpense) * 100}%`
}

function isPeak(month: number): boolean {
  return month === props.data.peakMonth
}

function isTrough(month: number): boolean {
  return month === props.data.troughMonth
}
</script>

<template>
  <div class="page-monthly" :class="{ visible: isVisible }">
    <div class="bg-gradient" />

    <div class="content">
      <h2 class="section-title">月度趋势</h2>

      <div class="chart-container">
        <div class="bars-wrapper">
          <div
            v-for="month in data.monthlyData"
            :key="month.month"
            class="bar-column"
          >
            <div class="bar-amount" v-if="isPeak(month.month)">
              ¥{{ month.expenses.toLocaleString() }}
            </div>
            <div
              class="bar"
              :class="{ peak: isPeak(month.month), trough: isTrough(month.month) }"
              :style="{ height: isVisible ? getBarHeight(month.expenses) : '0%' }"
            />
            <div class="bar-label">{{ month.month }}</div>
          </div>
        </div>
      </div>

      <div class="legend">
        <span class="legend-item">
          <span class="legend-dot peak" />
          峰值月
        </span>
        <span class="legend-item">
          <span class="legend-dot trough" />
          低谷月
        </span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.page-monthly {
  position: relative;
  height: 100%;
  width: 100%;
  display: flex;
  align-items: center;
  overflow: hidden;
  background: #1a1510;
}

.bg-gradient {
  position: absolute;
  inset: 0;
  background: radial-gradient(ellipse at 50% 80%, rgba(255, 140, 66, 0.08) 0%, transparent 60%);
}

.content {
  position: relative;
  z-index: 2;
  padding: 0 8vw;
  width: 100%;
  max-width: 64rem;
}

.section-title {
  font-size: clamp(1.75rem, 4vw, 3rem);
  font-weight: 700;
  color: rgba(255, 255, 255, 0.9);
  margin: 0 0 2.5rem 0;
  font-family: var(--font-handwrite, sans-serif);
}

.chart-container {
  background: rgba(255, 255, 255, 0.03);
  border: 1px solid rgba(255, 255, 255, 0.06);
  border-radius: 12px;
  padding: 1.5rem;
}

.bars-wrapper {
  display: flex;
  align-items: flex-end;
  gap: 6px;
  height: 200px;
}

.bar-column {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  height: 100%;
  position: relative;
}

.bar-amount {
  font-size: 0.6rem;
  font-weight: 600;
  color: #ffa366;
  margin-bottom: 4px;
  white-space: nowrap;
  font-family: var(--font-handwrite, monospace);
}

.bar {
  width: 100%;
  max-width: 28px;
  background: rgba(255, 140, 66, 0.6);
  border-radius: 4px 4px 0 0;
  transition: height 1s cubic-bezier(0.16, 1, 0.3, 1);
  min-height: 4px;
}

.bar.peak {
  background: linear-gradient(to top, #ff8c42, #ffa366);
}

.bar.trough {
  background: rgba(147, 197, 253, 0.5);
}

.bar-label {
  font-size: 0.65rem;
  color: rgba(255, 255, 255, 0.35);
  margin-top: 8px;
}

.legend {
  display: flex;
  justify-content: center;
  gap: 1.5rem;
  margin-top: 1.5rem;
}

.legend-item {
  display: flex;
  align-items: center;
  gap: 0.5rem;
  font-size: 0.75rem;
  color: rgba(255, 255, 255, 0.4);
}

.legend-dot {
  width: 8px;
  height: 8px;
  border-radius: 2px;
}

.legend-dot.peak {
  background: #ff8c42;
}

.legend-dot.trough {
  background: #93c5fd;
}

@media (max-width: 640px) {
  .content {
    padding: 0 6vw;
  }

  .bars-wrapper {
    height: 160px;
    gap: 4px;
  }

  .bar-label {
    font-size: 0.55rem;
  }
}
</style>
