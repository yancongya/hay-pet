<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { TrendingUp, TrendingDown } from 'lucide-vue-next'

interface Props {
  current: number
  previous: number
}

const props = defineProps<Props>()

const { t } = useI18n()

const changeAmount = computed(() => props.current - props.previous)
const changePercent = computed(() => {
  if (props.previous === 0) return props.current > 0 ? 100 : 0
  return +((changeAmount.value / props.previous) * 100).toFixed(1)
})
const isUp = computed(() => changeAmount.value > 0)
const isFlat = computed(() => changeAmount.value === 0)
</script>

<template>
  <div class="comparison">
    <div class="cmp-row">
      <span class="cmp-label">{{ t('insights.expense.thisMonth') }}</span>
      <span class="cmp-val">¥{{ current.toLocaleString() }}</span>
    </div>
    <div class="cmp-row">
      <span class="cmp-label">{{ t('insights.expense.lastMonth') }}</span>
      <span class="cmp-val secondary">¥{{ previous.toLocaleString() }}</span>
    </div>
    <div class="cmp-divider" />
    <div class="cmp-row">
      <span class="cmp-label">{{ t('insights.expense.change') }}</span>
      <span class="cmp-change" :class="{ up: isUp, down: !isUp && !isFlat, flat: isFlat }">
        <component :is="isUp ? TrendingUp : TrendingDown" v-if="!isFlat" :size="14" />
        <span>{{ isUp ? '+' : '' }}¥{{ changeAmount.toLocaleString() }}</span>
        <span class="cmp-pct">({{ isUp ? '+' : '' }}{{ changePercent }}%)</span>
      </span>
    </div>
  </div>
</template>

<style scoped>
.comparison {
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.cmp-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
}
.cmp-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-tertiary);
}
.cmp-val {
  font-size: 18px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
.cmp-val.secondary {
  font-size: 15px;
  color: var(--color-text-secondary);
}
.cmp-divider {
  height: 1px;
  background: var(--color-border);
}
.cmp-change {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 14px;
  font-weight: 700;
  font-family: var(--font-handwrite);
}
.cmp-change.up { color: var(--color-error); }
.cmp-change.down { color: var(--color-success); }
.cmp-change.flat { color: var(--color-text-tertiary); }
.cmp-pct {
  font-size: 12px;
  font-weight: 600;
  opacity: 0.8;
}
</style>
