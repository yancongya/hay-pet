<script setup lang="ts">
interface Props {
  icon?: string
  label: string
  value: string | number
  change?: string
  changeUp?: boolean
  color?: string
}

const props = withDefaults(defineProps<Props>(), {
  color: '#f59e0b',
})
</script>

<template>
  <div class="stats-card">
    <div class="stats-icon" :style="{ background: color + '15', color }">
      <slot name="icon">
        <span v-if="icon">{{ icon }}</span>
      </slot>
    </div>
    <div class="stats-content">
      <span class="stats-value">{{ value }}</span>
      <span class="stats-label">{{ label }}</span>
    </div>
    <div v-if="change" class="stats-change" :class="{ up: changeUp, down: !changeUp }">
      {{ change }}
    </div>
  </div>
</template>

<style scoped>
.stats-card {
  display: flex;
  align-items: center;
  gap: var(--space-md);
  padding: var(--space-md);
  background: var(--color-bg-elevated);
  border-radius: var(--radius-md);
  border: 1px solid var(--color-border);
}

.stats-icon {
  width: 44px;
  height: 44px;
  border-radius: var(--radius-md);
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 20px;
  flex-shrink: 0;
}

.stats-content {
  flex: 1;
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.stats-value {
  font-size: var(--font-size-lg);
  font-weight: 600;
  color: var(--color-text);
  line-height: 1.2;
}

.stats-label {
  font-size: var(--font-size-xs);
  color: var(--color-text-tertiary);
  margin-top: 2px;
}

.stats-change {
  font-size: var(--font-size-xs);
  font-weight: 500;
  padding: 2px 6px;
  border-radius: var(--radius-sm);
  flex-shrink: 0;
}

.stats-change.up {
  color: #ef4444;
  background: #fef2f2;
}

.stats-change.down {
  color: #10b981;
  background: #ecfdf5;
}
</style>
