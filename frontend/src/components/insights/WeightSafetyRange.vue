<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { CheckCircle, AlertTriangle, XCircle } from 'lucide-vue-next'
import { mean, standardDeviation } from '@/utils/stats'
import { useSettingsStore } from '@/stores/settings'
import { getAgeStage, isWeightInBreedRange } from '@/utils/breedLookup'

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

const safety = computed(() => {
  if (props.records.length < 2) {
    return {
      mean: props.records[0]?.weight ?? 0,
      std: 0,
      margin: 0,
      lower: props.records[0]?.weight ?? 0,
      upper: props.records[0]?.weight ?? 0,
      current: props.records[0]?.weight ?? 0,
      status: 'normal' as const,
      statusLabel: t('insights.weightAnalysis.normal'),
      statusIcon: CheckCircle,
      statusColor: 'var(--color-success)',
    }
  }

  const weights = props.records.map(r => r.weight)
  const avg = mean(weights)
  const std = standardDeviation(weights)
  const margin = 1.5 * std
  const lower = avg - margin
  const upper = avg + margin
  const current = props.records[props.records.length - 1].weight

  let status: 'normal' | 'warning' | 'outside' = 'normal'
  let statusLabel = t('insights.weightAnalysis.normal')
  let statusIcon = CheckCircle
  let statusColor = 'var(--color-success)'

  const warnThreshold = 0.8 * margin
  const distFromMean = Math.abs(current - avg)

  if (current < lower || current > upper) {
    status = 'outside'
    statusLabel = t('insights.weightAnalysis.outsideRange')
    statusIcon = XCircle
    statusColor = 'var(--color-error)'
  } else if (distFromMean > warnThreshold) {
    status = 'warning'
    statusLabel = t('insights.weightAnalysis.warning')
    statusIcon = AlertTriangle
    statusColor = 'var(--color-warning)'
  }

  return { mean: avg, std, margin, lower, upper, current, status, statusLabel, statusIcon, statusColor }
})

const breedBaseline = computed(() => {
  if (!props.breed || !props.birthDate || !props.records.length) return null
  const current = props.records[props.records.length - 1].weight
  const ageStage = getAgeStage(props.birthDate)
  const range = isWeightInBreedRange(current, props.breed, ageStage)
  if (!range || (!range.min && !range.max)) return null

  return {
    ageStage,
    ...range,
    statusLabel: range.inRange ? '符合品种基准' : '超出品种基准',
    statusIcon: range.inRange ? CheckCircle : AlertTriangle,
    statusColor: range.inRange ? 'var(--color-success)' : 'var(--color-warning)',
  }
})
</script>

<template>
  <div class="card">
    <div class="card-head">
      <span class="card-title">{{ t('insights.weightAnalysis.safetyRange') }}</span>
    </div>
    <div v-if="records.length < 2" class="card-body">{{ t('insights.weightAnalysis.needMoreRecords') }}</div>
    <div v-else class="card-body">
      <div class="sr-row">
        <span class="sr-label">{{ t('insights.weightAnalysis.mean30d') }}</span>
        <span class="sr-value">{{ formatWeight(safety.mean) }}</span>
      </div>
      <div class="sr-row">
        <span class="sr-label">{{ t('insights.weightAnalysis.range') }}</span>
        <span class="sr-value">±{{ formatWeight(safety.margin) }}</span>
      </div>
      <div class="sr-row">
        <span class="sr-label">{{ t('insights.weightAnalysis.safeZone') }}</span>
        <span class="sr-value">{{ formatWeight(safety.lower) }} - {{ formatWeight(safety.upper) }}</span>
      </div>
      <template v-if="breedBaseline">
        <div class="sr-row">
          <span class="sr-label">品种基准</span>
          <span class="sr-value">{{ formatWeight(breedBaseline.min) }} - {{ formatWeight(breedBaseline.max) }}</span>
        </div>
        <div class="sr-row">
          <span class="sr-label">基准判断</span>
          <span class="sr-status" :style="{ color: breedBaseline.statusColor }">
            <component :is="breedBaseline.statusIcon" :size="14" />
            {{ breedBaseline.statusLabel }}
          </span>
        </div>
      </template>
      <div class="sr-divider" />
      <div class="sr-row">
        <span class="sr-label">{{ t('insights.weightAnalysis.currentStatus') }}</span>
        <span class="sr-status" :style="{ color: safety.statusColor }">
          <component :is="safety.statusIcon" :size="14" />
          {{ safety.statusLabel }}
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
.sr-row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 8px 0;
}
.sr-label {
  font-size: 12px;
  color: var(--color-text-secondary);
}
.sr-value {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
.sr-status {
  font-size: 14px;
  font-weight: 700;
  font-family: var(--font-handwrite);
  display: flex;
  align-items: center;
  gap: 4px;
}
.sr-divider {
  height: 1px;
  background: var(--color-border);
  margin: 4px 0;
}
</style>
