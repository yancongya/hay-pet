<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { TrendingUp, TrendingDown, Minus, Star } from 'lucide-vue-next'
import { linearRegression, coefficientOfVariation } from '@/utils/stats'
import { useSettingsStore } from '@/stores/settings'
import { getAgeStage, getWeightDeviation } from '@/utils/breedLookup'

interface Props {
  records: Array<{ date: string; weight: number }>
  breed?: string
  birthDate?: string
}

const props = defineProps<Props>()
const { t } = useI18n()
const settingsStore = useSettingsStore()

// 体重单位转换
function convertWeight(weightInGrams: number, targetUnit: string): { value: number; unit: string } {
  switch (targetUnit) {
    case 'kg':
      return { value: weightInGrams / 1000, unit: 'kg' }
    case 'lb':
      return { value: weightInGrams / 453.592, unit: 'lb' }
    case 'g':
    default:
      return { value: weightInGrams, unit: 'g' }
  }
}

// 格式化体重显示
function formatWeight(weightInGrams: number): string {
  const converted = convertWeight(weightInGrams, settingsStore.weightUnit)
  if (converted.value < 1 && converted.unit === 'kg') {
    return `${(converted.value * 1000).toFixed(1)}g`
  }
  return `${converted.value.toFixed(1)}${converted.unit}`
}

// 获取体重单位
function getWeightUnit(): string {
  return settingsStore.weightUnit
}

const analysis = computed(() => {
  if (props.records.length < 2) {
    return {
      current: props.records[0]?.weight ?? 0,
      direction: 'steady' as const,
      rate: 0,
      cv: 0,
      stars: 3,
      label: t('insights.weightAnalysis.steady'),
      color: 'var(--color-success)',
    }
  }

  const current = props.records[props.records.length - 1].weight
  const regData = props.records.map((r, i) => ({ x: i, y: r.weight }))
  const { slope } = linearRegression(regData)
  const weights = props.records.map(r => r.weight)
  const cv = coefficientOfVariation(weights)

  const ratePerMonth = slope * 30
  let direction: 'growing' | 'declining' | 'steady' = 'steady'
  let label = t('insights.weightAnalysis.steady')
  let color = 'var(--color-success)'

  if (Math.abs(ratePerMonth) > 0.1) {
    if (ratePerMonth > 0) {
      direction = 'growing'
      label = t('insights.weightAnalysis.growing')
      color = 'var(--color-warning)'
    } else {
      direction = 'declining'
      label = t('insights.weightAnalysis.declining')
      color = 'var(--color-info)'
    }
  }

  let stars: number
  let stabilityLabel: string
  if (cv < 5) {
    stars = 5
    stabilityLabel = t('insights.weightAnalysis.stable')
    if (direction === 'steady') color = 'var(--color-success)'
  } else if (cv < 10) {
    stars = 3
    stabilityLabel = t('insights.weightAnalysis.moderate')
    if (direction === 'steady') color = 'var(--color-warning)'
  } else {
    stars = 1
    stabilityLabel = t('insights.weightAnalysis.volatile')
    color = 'var(--color-error)'
  }

  return { current, direction, rate: ratePerMonth, cv, stars, label, stabilityLabel, color }
})

const breedDeviation = computed(() => {
  if (!props.breed || !props.birthDate || !props.records.length) return null
  const current = props.records[props.records.length - 1].weight
  const ageStage = getAgeStage(props.birthDate)
  const result = getWeightDeviation(current, props.breed, ageStage)
  if (!result) return null

  const labelMap = {
    underweight: '低于品种均值',
    normal: '接近品种均值',
    overweight: '高于品种均值',
  }
  const colorMap = {
    underweight: 'var(--color-info)',
    normal: 'var(--color-success)',
    overweight: 'var(--color-warning)',
  }

  return {
    label: labelMap[result.status],
    color: colorMap[result.status],
    value: `${result.deviation > 0 ? '+' : ''}${result.deviation.toFixed(1)}%`,
  }
})
</script>

<template>
  <div class="card">
    <div class="card-head">
      <span class="card-title">{{ t('insights.weightAnalysis.trendAnalysis') }}</span>
    </div>
    <div v-if="records.length < 2" class="card-body">{{ t('insights.weightAnalysis.needMoreRecords') }}</div>
    <div v-else class="card-body">
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.weight.latest') }}</span>
        <span class="trend-value">{{ formatWeight(analysis.current) }}</span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.weightAnalysis.trendAnalysis') }}</span>
        <span class="trend-value trend-direction" :style="{ color: analysis.color }">
          <component :is="analysis.direction === 'growing' ? TrendingUp : analysis.direction === 'declining' ? TrendingDown : Minus" :size="14" />
          {{ analysis.label }}
        </span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.weightAnalysis.changeRate') }}</span>
        <span class="trend-value" :style="{ color: analysis.color }">
          {{ analysis.rate > 0 ? '+' : '' }}{{ formatWeight(Math.abs(analysis.rate)) }}/月
        </span>
      </div>
      <div v-if="breedDeviation" class="trend-row">
        <span class="trend-label">品种偏差</span>
        <span class="trend-value" :style="{ color: breedDeviation.color }">
          {{ breedDeviation.label }}
          <span class="breed-pct">({{ breedDeviation.value }})</span>
        </span>
      </div>
      <div class="trend-row">
        <span class="trend-label">{{ t('insights.weightAnalysis.stability') }}</span>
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
  overflow: hidden;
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
  justify-content: space-between;
  align-items: center;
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
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  display: flex;
  align-items: center;
  gap: 4px;
}
.trend-direction {
  gap: 4px;
}
.stars {
  display: flex;
  gap: 2px;
}
.breed-pct {
  font-size: 11px;
  color: var(--color-text-tertiary);
}
</style>
