<script setup lang="ts">
defineProps<{
  current: number
  total: number
}>()
</script>

<template>
  <div class="progress-dots">
    <div
      v-for="i in total"
      :key="i"
      class="dot"
      :class="{ active: i - 1 === current, visited: i - 1 < current }"
    />
  </div>
</template>

<style scoped>
.progress-dots {
  display: flex;
  gap: 6px;
  justify-content: center;
  align-items: center;
  padding: 12px 0;
}

.dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--color-border);
  transition: all 0.3s ease;
}

.dot.active {
  width: 24px;
  border-radius: 4px;
  background: var(--color-primary);
}

.dot.visited {
  background: var(--color-primary);
  opacity: 0.5;
}
</style>
