<script setup lang="ts">
interface Props {
  columns?: 2 | 3 | 4
}

withDefaults(defineProps<Props>(), {
  columns: 4,
})
</script>

<template>
  <div class="stats-grid" :class="`columns-${columns}`">
    <slot />
  </div>
</template>

<style scoped>
.stats-grid {
  display: grid;
  gap: var(--space-md);
}

.stats-grid.columns-2 {
  grid-template-columns: repeat(2, 1fr);
}

.stats-grid.columns-3 {
  grid-template-columns: repeat(3, 1fr);
}

.stats-grid.columns-4 {
  grid-template-columns: repeat(4, 1fr);
}

@media (max-width: 768px) {
  .stats-grid.columns-4 {
    grid-template-columns: repeat(2, 1fr);
  }

  .stats-grid.columns-3 {
    grid-template-columns: repeat(2, 1fr);
  }
}

@media (max-width: 480px) {
  .stats-grid.columns-2,
  .stats-grid.columns-3,
  .stats-grid.columns-4 {
    grid-template-columns: 1fr;
  }
}
</style>
