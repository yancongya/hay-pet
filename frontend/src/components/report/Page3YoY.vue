<script setup lang="ts">
import type { AnnualReportData } from '@/utils/report'
import { yoyInsight } from '@/utils/report'
import InsightLine from './InsightLine.vue'

const props = defineProps<{
  data: AnnualReportData
}>()

const insight = yoyInsight(props.data)

function formatChange(change: number): string {
  const sign = change >= 0 ? '+' : ''
  return `${sign}${change.toFixed(1)}%`
}

function getChangeColor(change: number): string {
  if (change > 0) return '#f87171'
  if (change < 0) return '#6ee7b7'
  return 'rgba(255, 255, 255, 0.5)'
}
</script>

<template>
  <div class="page-yoy">
    <div class="bg-gradient" />

    <div class="content">
      <h2 class="section-title">同比对比</h2>
      <p class="section-subtitle">今年 vs 去年</p>

      <div class="comparison-list">
        <div class="comparison-item">
          <div class="item-header">
            <span class="item-label">总记录</span>
            <span class="item-change" :style="{ color: getChangeColor(data.yoyRecordChange) }">
              {{ formatChange(data.yoyRecordChange) }}
            </span>
          </div>
          <div class="bars">
            <div class="bar-row">
              <span class="bar-year">今年</span>
              <div class="bar-track">
                <div class="bar-fill current" :style="{ width: '100%' }" />
              </div>
              <span class="bar-value">{{ data.totalRecords }}</span>
            </div>
            <div class="bar-row">
              <span class="bar-year">去年</span>
              <div class="bar-track">
                <div
                  class="bar-fill prev"
                  :style="{ width: data.prevYear.totalRecords > 0 ? `${Math.min((data.prevYear.totalRecords / data.totalRecords) * 100, 100)}%` : '5%' }"
                />
              </div>
              <span class="bar-value">{{ data.prevYear.totalRecords }}</span>
            </div>
          </div>
        </div>

        <div class="comparison-item">
          <div class="item-header">
            <span class="item-label">花费金额</span>
            <span class="item-change" :style="{ color: getChangeColor(data.yoyExpenseChange) }">
              {{ formatChange(data.yoyExpenseChange) }}
            </span>
          </div>
          <div class="bars">
            <div class="bar-row">
              <span class="bar-year">今年</span>
              <div class="bar-track">
                <div class="bar-fill current" :style="{ width: '100%' }" />
              </div>
              <span class="bar-value">¥{{ data.totalExpenses }}</span>
            </div>
            <div class="bar-row">
              <span class="bar-year">去年</span>
              <div class="bar-track">
                <div
                  class="bar-fill prev"
                  :style="{ width: data.prevYear.totalExpenses > 0 ? `${Math.min((data.prevYear.totalExpenses / (data.totalExpenses || 1)) * 100, 100)}%` : '5%' }"
                />
              </div>
              <span class="bar-value">¥{{ data.prevYear.totalExpenses }}</span>
            </div>
          </div>
        </div>
      </div>

      <div class="insight">
        <InsightLine :text-key="insight.textKey" :args="insight.args" :delay="0.5" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.page-yoy {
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
  background: radial-gradient(ellipse at 70% 40%, rgba(255, 140, 66, 0.08) 0%, transparent 60%);
}

.content {
  position: relative;
  z-index: 2;
  padding: 0 8vw;
  max-width: 48rem;
}

.section-title {
  font-size: clamp(1.75rem, 4vw, 3rem);
  font-weight: 700;
  color: rgba(255, 255, 255, 0.9);
  margin: 0;
  font-family: var(--font-handwrite, sans-serif);
}

.section-subtitle {
  font-size: 0.875rem;
  color: rgba(255, 255, 255, 0.4);
  margin: 0.5rem 0 2.5rem 0;
}

.comparison-list {
  display: flex;
  flex-direction: column;
  gap: 2.5rem;
}

.comparison-item {
  display: flex;
  flex-direction: column;
  gap: 1rem;
}

.item-header {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
}

.item-label {
  font-size: 0.65rem;
  letter-spacing: 0.2em;
  text-transform: uppercase;
  color: rgba(255, 255, 255, 0.4);
}

.item-change {
  font-size: 1.5rem;
  font-weight: 700;
  font-family: var(--font-handwrite, monospace);
}

.bars {
  display: flex;
  flex-direction: column;
  gap: 0.5rem;
}

.bar-row {
  display: flex;
  align-items: center;
  gap: 0.75rem;
}

.bar-year {
  font-size: 0.75rem;
  color: rgba(255, 255, 255, 0.4);
  width: 2rem;
  flex-shrink: 0;
}

.bar-track {
  flex: 1;
  height: 10px;
  background: rgba(255, 255, 255, 0.06);
  border-radius: 5px;
  overflow: hidden;
}

.bar-fill {
  height: 100%;
  border-radius: 5px;
  transition: width 1s cubic-bezier(0.16, 1, 0.3, 1);
}

.bar-fill.current {
  background: linear-gradient(90deg, #ff8c42, #ffa366);
}

.bar-fill.prev {
  background: rgba(255, 255, 255, 0.15);
}

.bar-value {
  font-size: 0.875rem;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.7);
  width: 4rem;
  text-align: right;
  font-family: var(--font-handwrite, monospace);
}

.insight {
  margin-top: 3rem;
  font-size: 1rem;
  line-height: 1.7;
  color: rgba(255, 255, 255, 0.55);
}

@media (max-width: 640px) {
  .content {
    padding: 0 6vw;
  }

  .section-subtitle {
    margin-bottom: 2rem;
  }

  .comparison-list {
    gap: 2rem;
  }

  .item-change {
    font-size: 1.25rem;
  }
}
</style>
