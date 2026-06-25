<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { AlertTriangle, TrendingUp, TrendingDown } from 'lucide-vue-next'
import type { AnomalyResult } from '@/utils/anomalyDetection'

const { t } = useI18n()

const props = defineProps<{
  month: string  // YYYY-MM
  result: AnomalyResult
}>()

const monthLabel = computed(() => {
  const [year, month] = props.month.split('-')
  return `${year}年${parseInt(month)}月`
})

const deviationPercent = computed(() => {
  if (props.result.baseline === 0) return 0
  return Math.round((props.result.deviation / props.result.baseline) * 100)
})
</script>

<template>
  <div class="anomaly-card" :class="{ anomaly: result.isAnomaly }">
    <div class="anomaly-header">
      <div class="anomaly-month">
        <AlertTriangle v-if="result.isAnomaly" :size="16" class="warning-icon" />
        <span>{{ monthLabel }}</span>
      </div>
      <div v-if="result.isAnomaly" class="anomaly-badge">
        <TrendingUp :size="12" />
        <span>+{{ deviationPercent }}%</span>
      </div>
    </div>
    
    <div class="anomaly-details">
      <div class="detail-row">
        <span class="detail-label">{{ t('insights.anomaly.baseline') }}</span>
        <span class="detail-value">¥{{ result.baseline.toFixed(0) }}</span>
      </div>
      <div class="detail-row">
        <span class="detail-label">{{ t('insights.anomaly.actual') }}</span>
        <span class="detail-value" :class="{ warning: result.isAnomaly }">
          ¥{{ (result.baseline + result.deviation).toFixed(0) }}
        </span>
      </div>
      <div v-if="result.isAnomaly" class="detail-row">
        <span class="detail-label">{{ t('insights.anomaly.deviation') }}</span>
        <span class="detail-value warning">+¥{{ result.deviation.toFixed(0) }}</span>
      </div>
    </div>

    <div v-if="result.attribution.length > 0" class="anomaly-attribution">
      <span class="attribution-label">{{ t('insights.anomaly.attribution') }}</span>
      <div v-for="attr in result.attribution" :key="attr.category" class="attribution-item">
        <span class="attr-category">{{ attr.category }}</span>
        <span class="attr-diff">+¥{{ attr.diff.toFixed(0) }}</span>
        <span class="attr-percent">({{ attr.percent.toFixed(0) }}%)</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.anomaly-card {
  padding: 16px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  transition: all var(--duration-fast) var(--ease-out);
}

.anomaly-card.anomaly {
  border-color: var(--color-warning);
  background: var(--color-warning-bg);
}

.anomaly-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 12px;
}

.anomaly-month {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.warning-icon {
  color: var(--color-warning);
}

.anomaly-badge {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 2px 8px;
  border-radius: var(--radius-full);
  font-size: 11px;
  font-weight: 600;
  color: var(--color-warning);
  background: var(--color-warning-bg);
  border: 1px solid var(--color-warning-border);
}

.anomaly-details {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-bottom: 12px;
}

.detail-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.detail-label {
  font-size: 12px;
  color: var(--color-text-tertiary);
}

.detail-value {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
}

.detail-value.warning {
  color: var(--color-warning);
}

.anomaly-attribution {
  padding-top: 12px;
  border-top: 1px solid var(--color-border);
}

.attribution-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  margin-bottom: 6px;
  display: block;
}

.attribution-item {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 12px;
  padding: 4px 0;
}

.attr-category {
  color: var(--color-text);
  font-weight: 500;
}

.attr-diff {
  color: var(--color-warning);
  font-weight: 600;
}

.attr-percent {
  color: var(--color-text-tertiary);
  font-size: 11px;
}
</style>
