<script setup lang="ts">
import { computed } from 'vue'

interface Props {
  data: Record<string, number>
  year?: number
}

const props = withDefaults(defineProps<Props>(), {
  year: () => new Date().getFullYear(),
})

const months = ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月', '9月', '10月', '11月', '12月']

const maxCount = computed(() => {
  const values = Object.values(props.data)
  return Math.max(...values, 1)
})

function getColor(count: number): string {
  if (count === 0) return 'var(--color-border)'
  const ratio = count / maxCount.value
  if (ratio < 0.25) return '#ff8c4230'
  if (ratio < 0.5) return '#ff8c4260'
  if (ratio < 0.75) return '#ff8c42a0'
  return '#ff8c42'
}

function getCount(month: number): number {
  const key = `${props.year}-${String(month + 1).padStart(2, '0')}`
  return props.data[key] || 0
}

const totalRecords = computed(() => Object.values(props.data).reduce((a, b) => a + b, 0))
</script>

<template>
  <div class="year-heatmap">
    <div class="heatmap-header">
      <span class="heatmap-title">{{ year }} 年</span>
      <span class="heatmap-total">共 {{ totalRecords }} 条记录</span>
    </div>
    <div class="heatmap-grid">
      <div
        v-for="(month, index) in months"
        :key="index"
        class="heatmap-cell"
        :style="{ background: getColor(getCount(index)) }"
      >
        <span class="cell-label">{{ month }}</span>
        <span class="cell-count">{{ getCount(index) }}</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.year-heatmap {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  padding: 14px;
}

.heatmap-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 12px;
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
}

@media (max-width: 768px) {
  .heatmap-grid {
    grid-template-columns: repeat(4, 1fr);
  }
}

.heatmap-cell {
  aspect-ratio: 1.4;
  border-radius: 8px;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 2px;
  transition: all var(--duration-fast) var(--ease-bounce);
  cursor: default;
  border: 1px solid transparent;
}

.heatmap-cell:hover {
  transform: scale(1.05);
  border-color: var(--color-primary);
}

.cell-label {
  font-size: 10px;
  font-weight: 600;
  color: var(--color-text-secondary);
}

.cell-count {
  font-size: 14px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
</style>
