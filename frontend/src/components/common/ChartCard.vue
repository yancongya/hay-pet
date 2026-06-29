<script setup lang="ts">
interface Props {
  title: string
}

defineProps<Props>()
</script>

<template>
  <a-card class="chart-card" :bordered="false">
    <template #title>
      <div class="chart-title">
        <span>{{ title }}</span>
        <slot name="actions" />
      </div>
    </template>
    <div class="chart-content">
      <slot />
    </div>
  </a-card>
</template>

<style scoped>
.chart-card {
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
}

.chart-title {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
}

.chart-content {
  min-height: 200px;
}
</style>
