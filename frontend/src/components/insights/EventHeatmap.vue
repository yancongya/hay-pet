<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'

interface Props {
  data: Record<string, number>
  year?: number
}

const props = withDefaults(defineProps<Props>(), {
  year: () => new Date().getFullYear(),
})

const { t } = useI18n()

const maxCount = computed(() => {
  const values = Object.values(props.data)
  return Math.max(...values, 1)
})

function getColor(count: number): string {
  if (count === 0) return 'var(--color-border)'
  const ratio = count / maxCount.value
  if (ratio < 0.25) return '#74b9ff30'
  if (ratio < 0.5) return '#74b9ff60'
  if (ratio < 0.75) return '#74b9ffa0'
  return '#74b9ff'
}

function getCount(month: number): number {
  const key = `${props.year}-${String(month).padStart(2, '0')}`
  return props.data[key] || 0
}

const totalRecords = computed(() => Object.values(props.data).reduce((a, b) => a + b, 0))
</script>

<template>
  <div class="event-heatmap">
    <div class="heatmap-header">
      <span class="heatmap-title">{{ t('insights.event.heatmap') }}</span>
      <span class="heatmap-total">{{ totalRecords }} {{ t('common.unit.times') }}</span>
    </div>
    <div class="heatmap-grid">
      <div
        v-for="m in 12"
        :key="m"
        class="heatmap-cell"
        :style="{ background: getColor(getCount(m)) }"
      >
        <span class="cell-label" :style="{ color: getCount(m) > 0 ? 'white' : 'var(--color-text-secondary)' }">{{ t(`common.month.${m}`) }}</span>
        <span class="cell-count" :style="{ color: getCount(m) > 0 ? 'white' : 'var(--color-text)' }">{{ getCount(m) }}</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.event-heatmap {
  display: flex;
  flex-direction: column;
}

.heatmap-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px 12px;
}

.heatmap-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.heatmap-total {
  font-size: 12px;
  color: var(--color-text-tertiary);
  font-family: var(--font-handwrite);
}

.heatmap-grid {
  display: grid;
  grid-template-columns: repeat(6, 1fr);
  gap: 6px;
  padding: 0 16px 16px;
}

@media (max-width: 768px) {
  .heatmap-grid {
    grid-template-columns: repeat(4, 1fr);
  }
}

.heatmap-cell {
  aspect-ratio: 1.4;
  border-radius: var(--sketch-radius-sm);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 2px;
  transition: all var(--duration-fast) var(--ease-bounce);
  cursor: default;
  border: 1.5px solid transparent;
}

.heatmap-cell:hover {
  transform: scale(1.05);
  border-color: var(--color-info);
}

.cell-label {
  font-size: 10px;
  font-weight: 600;
}

.cell-count {
  font-size: 14px;
  font-weight: 800;
  font-family: var(--font-handwrite);
}
</style>
