<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'

interface Props {
  data: Record<string, number>
  year: number
}

const props = defineProps<Props>()

const { t } = useI18n()

const monthCells = computed(() => {
  const cells = []
  const values = Object.values(props.data)
  const max = values.length > 0 ? Math.max(...values) : 1

  for (let m = 1; m <= 12; m++) {
    const key = `${props.year}-${String(m).padStart(2, '0')}`
    const amount = props.data[key] || 0
    const opacity = max > 0 ? 0.3 + (amount / max) * 0.7 : 0.15
    cells.push({
      key,
      label: t(`common.month.${m}`),
      amount,
      opacity,
    })
  }
  return cells
})
</script>

<template>
  <div class="heatmap-grid">
    <div
      v-for="cell in monthCells"
      :key="cell.key"
      class="hm-cell"
      :style="{ opacity: cell.amount > 0 ? cell.opacity : 0.15 }"
    >
      <span class="hm-label">{{ cell.label }}</span>
      <span class="hm-amount">¥{{ cell.amount.toLocaleString() }}</span>
    </div>
  </div>
</template>

<style scoped>
.heatmap-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 6px;
}
@media (min-width: 576px) {
  .heatmap-grid { grid-template-columns: repeat(6, 1fr); }
}
.hm-cell {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 2px;
  padding: 10px 4px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-primary);
  transition: all var(--duration-fast) var(--ease-bounce);
}
.hm-cell:hover { transform: scale(1.05); }
.hm-label {
  font-size: 10px;
  font-weight: 600;
  color: white;
}
.hm-amount {
  font-size: 12px;
  font-weight: 800;
  color: white;
  font-family: var(--font-handwrite);
}
</style>
