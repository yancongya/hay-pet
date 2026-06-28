<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { TrendingUp, TrendingDown, Minus } from 'lucide-vue-next'
import { useSettingsStore } from '@/stores/settings'

interface Props {
  currentRecords: Array<{ weight: number }>
  previousRecords: Array<{ weight: number }>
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
    return `${(converted.value * 1000).toFixed(0)}g`
  }
  return converted.value < 10
    ? `${converted.value.toFixed(1)}${converted.unit}`
    : `${converted.value.toFixed(0)}${converted.unit}`
}

const comparison = computed(() => {
  const currentAvg = props.currentRecords.length > 0
    ? props.currentRecords.reduce((s, r) => s + r.weight, 0) / props.currentRecords.length
    : 0
  const previousAvg = props.previousRecords.length > 0
    ? props.previousRecords.reduce((s, r) => s + r.weight, 0) / props.previousRecords.length
    : 0
  const change = currentAvg - previousAvg
  const changePct = previousAvg !== 0 ? (change / previousAvg) * 100 : 0

  return {
    currentAvg: currentAvg.toFixed(1),
    previousAvg: previousAvg.toFixed(1),
    change: change.toFixed(2),
    changePct: changePct.toFixed(1),
    isUp: change > 0,
    isFlat: Math.abs(change) < 0.01,
    hasData: props.currentRecords.length > 0 && props.previousRecords.length > 0,
  }
})
</script>

<template>
  <div class="card">
    <div class="card-head">
      <span class="card-title">{{ t('insights.weightAnalysis.monthComparison') }}</span>
    </div>
    <div class="card-body">
      <div v-if="!comparison.hasData" class="no-data">{{ t('common.empty.noData') }}</div>
      <template v-else>
        <div class="cmp-row">
          <span class="cmp-label">{{ t('insights.weightAnalysis.thisMonth') }}</span>
          <span class="cmp-value">{{ formatWeight(Number(comparison.currentAvg)) }}</span>
        </div>
        <div class="cmp-row">
          <span class="cmp-label">{{ t('insights.weightAnalysis.lastMonth') }}</span>
          <span class="cmp-value">{{ formatWeight(Number(comparison.previousAvg)) }}</span>
        </div>
        <div class="cmp-divider" />
        <div class="cmp-row">
          <span class="cmp-label">{{ t('insights.weightAnalysis.change') }}</span>
          <span class="cmp-value" :class="{ up: comparison.isUp && !comparison.isFlat, down: !comparison.isUp && !comparison.isFlat }">
            <component :is="comparison.isUp ? TrendingUp : comparison.isFlat ? Minus : TrendingDown" :size="14" />
            {{ comparison.isUp ? '+' : '' }}{{ formatWeight(Number(comparison.change)) }}
            <span class="cmp-pct">({{ comparison.isUp ? '+' : '' }}{{ comparison.changePct }}%)</span>
          </span>
        </div>
      </template>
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
.cmp-row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 8px 0;
}
.cmp-label {
  font-size: 12px;
  color: var(--color-text-secondary);
}
.cmp-value {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  display: flex;
  align-items: center;
  gap: 4px;
}
.cmp-value.up { color: var(--color-error); }
.cmp-value.down { color: var(--color-success); }
.cmp-pct {
  font-size: 11px;
  color: var(--color-text-tertiary);
}
.cmp-divider {
  height: 1px;
  background: var(--color-border);
  margin: 4px 0;
}
.no-data {
  text-align: center;
  padding: 16px;
  color: var(--color-text-tertiary);
  font-size: 12px;
}
</style>
