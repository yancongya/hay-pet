<script setup lang="ts">
import type { AnnualReportData } from '@/utils/report'
import { DollarSign, CalendarDays, Sparkles } from 'lucide-vue-next'

defineProps<{
  data: AnnualReportData
}>()

function formatDate(date: string): string {
  if (!date) return ''
  const d = new Date(date)
  return `${d.getMonth() + 1}月${d.getDate()}日`
}
</script>

<template>
  <div class="extremes-page">
    <h2 class="page-title">极端时刻</h2>
    <p class="page-subtitle">那些特别的日子</p>

    <div class="timeline">
      <div class="timeline-line" />

      <div class="timeline-item" v-if="data.largestExpense">
        <div class="timeline-dot" />
        <div class="timeline-card">
          <div class="card-icon">
            <DollarSign :size="24" />
          </div>
          <div class="card-title">最大单笔花费</div>
          <div class="card-amount">¥{{ data.largestExpense.amount?.toLocaleString() }}</div>
          <div class="card-desc">{{ data.largestExpense.description }}</div>
          <div class="card-date">{{ formatDate(data.largestExpense.date) }}</div>
        </div>
      </div>

      <div class="timeline-item" v-if="data.mostExpensiveDay">
        <div class="timeline-dot" />
        <div class="timeline-card">
          <div class="card-icon">
            <CalendarDays :size="24" />
          </div>
          <div class="card-title">最贵的一天</div>
          <div class="card-amount">¥{{ data.mostExpensiveDay.totalExpense?.toLocaleString() }}</div>
          <div class="card-desc">{{ data.mostExpensiveDay.count }} 笔记录</div>
          <div class="card-date">{{ formatDate(data.mostExpensiveDay.date) }}</div>
        </div>
      </div>

      <div class="timeline-item" v-if="data.firstRecord">
        <div class="timeline-dot" />
        <div class="timeline-card">
          <div class="card-icon">
            <Sparkles :size="24" />
          </div>
          <div class="card-title">第一笔记录</div>
          <div class="card-desc">开始记录的那一天</div>
          <div class="card-date">{{ formatDate(data.firstRecord.date) }}</div>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.extremes-page {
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

.timeline {
  position: relative;
  padding-left: 2rem;
}

.timeline-line {
  position: absolute;
  left: 8px;
  top: 0;
  bottom: 0;
  width: 2px;
  background: linear-gradient(to bottom, var(--color-primary), transparent);
}

.timeline-item {
  position: relative;
  margin-bottom: 1.5rem;
}

.timeline-dot {
  position: absolute;
  left: -2rem;
  top: 1rem;
  width: 16px;
  height: 16px;
  border-radius: 50%;
  background: var(--color-primary);
  border: 3px solid var(--color-bg);
  box-shadow: 0 0 0 2px var(--color-primary);
}

.timeline-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  padding: 1.25rem;
  transition: all var(--duration-normal) var(--ease-out);
}

.timeline-card:hover {
  transform: translateX(2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}

.card-icon {
  width: 40px;
  height: 40px;
  background: var(--color-primary-bg);
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  justify-content: center;
  margin-bottom: 0.5rem;
  color: var(--color-primary);
}

.card-title {
  font-size: 0.875rem;
  font-weight: 700;
  margin-bottom: 0.5rem;
}

.card-amount {
  font-size: 1.5rem;
  font-weight: 800;
  color: var(--color-primary);
  font-family: var(--font-handwrite, monospace);
}

.card-desc {
  font-size: 0.75rem;
  color: var(--color-text-secondary);
  margin-top: 0.25rem;
}

.card-date {
  font-size: 0.75rem;
  color: var(--color-text-secondary);
  margin-top: 0.5rem;
}

@media (max-width: 768px) {
  .extremes-page {
    padding: 1rem;
  }

  .timeline {
    padding-left: 1.5rem;
  }
}
</style>
