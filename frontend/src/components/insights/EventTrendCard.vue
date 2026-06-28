<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { TrendingUp, TrendingDown, Minus, Calendar } from 'lucide-vue-next'

interface Props {
  records: Array<{ date: string; record_type: string }>
}

const props = defineProps<Props>()
const { t } = useI18n()

const analysis = computed(() => {
  if (props.records.length === 0) {
    return {
      total: 0,
      frequency: 0,
      topType: '',
      topTypeCount: 0,
      direction: 'steady' as const,
      label: t('insights.eventAnalysis.steady'),
      color: 'var(--color-success)',
    }
  }

  const total = props.records.length

  // 计算月均频率
  const dates = props.records.map(r => new Date(r.date))
  const minDate = new Date(Math.min(...dates.map(d => d.getTime())))
  const maxDate = new Date(Math.max(...dates.map(d => d.getTime())))
  const months = Math.max(1, (maxDate.getFullYear() - minDate.getFullYear()) * 12 + maxDate.getMonth() - minDate.getMonth() + 1)
  const frequency = total / months

  // 计算类型分布
  const typeMap: Record<string, number> = {}
  props.records.forEach(r => {
    typeMap[r.record_type] = (typeMap[r.record_type] || 0) + 1
  })
  const topType = Object.entries(typeMap).sort((a, b) => b[1] - a[1])[0]

  // 计算趋势
  const recentMonth = props.records.filter(r => {
    const d = new Date(r.date)
    const now = new Date()
    return d.getMonth() === now.getMonth() && d.getFullYear() === now.getFullYear()
  }).length

  const prevMonth = props.records.filter(r => {
    const d = new Date(r.date)
    const now = new Date()
    const prev = new Date(now.getFullYear(), now.getMonth() - 1, 1)
    return d.getMonth() === prev.getMonth() && d.getFullYear() === prev.getFullYear()
  }).length

  let direction: 'growing' | 'declining' | 'steady' = 'steady'
  let label = t('insights.eventAnalysis.steady')
  let color = 'var(--color-success)'

  if (prevMonth > 0) {
    const change = ((recentMonth - prevMonth) / prevMonth) * 100
    if (change > 20) {
      direction = 'growing'
      label = t('insights.eventAnalysis.growing')
      color = 'var(--color-warning)'
    } else if (change < -20) {
      direction = 'declining'
      label = t('insights.eventAnalysis.declining')
      color = 'var(--color-info)'
    }
  }

  return {
    total,
    frequency: Math.round(frequency * 10) / 10,
    topType: topType ? topType[0] : '',
    topTypeCount: topType ? topType[1] : 0,
    direction,
    label,
    color,
  }
})
</script>

<template>
  <div class="card">
    <div class="card-head">
      <span class="card-title">{{ t('insights.eventAnalysis.trendAnalysis') }}</span>
    </div>
    <div class="card-body">
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.event.total') }}</span>
        <span class="trend-value">{{ analysis.total }} {{ t('common.unit.times') }}</span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.eventAnalysis.frequency') }}</span>
        <span class="trend-value">
          <Calendar :size="14" style="margin-right: 4px;" />
          {{ analysis.frequency }} {{ t('common.unit.times') }}/月
        </span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.eventAnalysis.topType') }}</span>
        <span class="trend-value">{{ analysis.topType }} ({{ analysis.topTypeCount }})</span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.eventAnalysis.trend') }}</span>
        <span class="trend-value trend-direction" :style="{ color: analysis.color }">
          <component :is="analysis.direction === 'growing' ? TrendingUp : analysis.direction === 'declining' ? TrendingDown : Minus" :size="14" />
          {{ analysis.label }}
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
  display: flex;
  align-items: center;
}
.trend-direction {
  display: flex;
  align-items: center;
  gap: 4px;
}
</style>
