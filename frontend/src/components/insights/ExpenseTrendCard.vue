<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { TrendingUp, TrendingDown, Minus, Star } from 'lucide-vue-next'
import { linearRegression, coefficientOfVariation } from '@/utils/stats'

interface Props {
  records: Array<{ date: string; amount: number }>
}

const props = defineProps<Props>()
const { t } = useI18n()

const analysis = computed(() => {
  if (props.records.length < 2) {
    return {
      total: props.records.reduce((s, r) => s + r.amount, 0),
      direction: 'steady' as const,
      rate: 0,
      cv: 0,
      stars: 3,
      label: t('insights.expenseAnalysis.steady'),
      color: 'var(--color-success)',
    }
  }

  const total = props.records.reduce((s, r) => s + r.amount, 0)
  const regData = props.records.map((r, i) => ({ x: i, y: r.amount }))
  const { slope } = linearRegression(regData)
  const amounts = props.records.map(r => r.amount)
  const cv = coefficientOfVariation(amounts)

  const ratePerMonth = slope * 30
  let direction: 'growing' | 'declining' | 'steady' = 'steady'
  let label = t('insights.expenseAnalysis.steady')
  let color = 'var(--color-success)'

  if (Math.abs(ratePerMonth) > 10) {
    if (ratePerMonth > 0) {
      direction = 'growing'
      label = t('insights.expenseAnalysis.growing')
      color = 'var(--color-warning)'
    } else {
      direction = 'declining'
      label = t('insights.expenseAnalysis.declining')
      color = 'var(--color-info)'
    }
  }

  let stars: number
  let stabilityLabel: string
  if (cv < 20) {
    stars = 5
    stabilityLabel = t('insights.expenseAnalysis.stable')
    if (direction === 'steady') color = 'var(--color-success)'
  } else if (cv < 40) {
    stars = 3
    stabilityLabel = t('insights.expenseAnalysis.moderate')
    if (direction === 'steady') color = 'var(--color-warning)'
  } else {
    stars = 1
    stabilityLabel = t('insights.expenseAnalysis.volatile')
    color = 'var(--color-error)'
  }

  return { total, direction, rate: ratePerMonth, cv, stars, label, stabilityLabel, color }
})
</script>

<template>
  <div class="card">
    <div class="card-head">
      <span class="card-title">{{ t('insights.expenseAnalysis.trendAnalysis') }}</span>
    </div>
    <div class="card-body">
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.expense.total') }}</span>
        <span class="trend-value">¥{{ analysis.total.toLocaleString() }}</span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.expenseAnalysis.trend') }}</span>
        <span class="trend-value trend-direction" :style="{ color: analysis.color }">
          <component :is="analysis.direction === 'growing' ? TrendingUp : analysis.direction === 'declining' ? TrendingDown : Minus" :size="14" />
          {{ analysis.label }}
        </span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.expenseAnalysis.changeRate') }}</span>
        <span class="trend-value" :style="{ color: analysis.color }">
          {{ analysis.rate > 0 ? '+' : '' }}¥{{ Math.abs(analysis.rate).toFixed(0) }}/月
        </span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.expenseAnalysis.stability') }}</span>
        <span class="trend-value" :style="{ color: analysis.color }">
          <span class="stars">
            <Star v-for="i in 5" :key="i" :size="14" :fill="i <= analysis.stars ? analysis.color : 'transparent'" :stroke="i <= analysis.stars ? analysis.color : 'var(--color-text-tertiary)'" />
          </span>
          {{ analysis.stabilityLabel }}
        </span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.card {
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  transition: all var(--duration-normal) var(--ease-bounce);
}
.card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}
.card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}
.card-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px 0;
}
.card-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
.card-body {
  padding: 12px 16px 16px;
}
.trend-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 8px 0;
  border-bottom: 1px solid var(--color-border);
}
.trend-row:last-child {
  border-bottom: none;
}
.trend-label {
  font-size: 12px;
  color: var(--color-text-secondary);
}
.trend-value {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
.trend-direction {
  display: flex;
  align-items: center;
  gap: 4px;
}
.stars {
  display: inline-flex;
  gap: 2px;
  margin-right: 6px;
}
</style>
