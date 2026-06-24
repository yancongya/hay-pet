<script setup lang="ts">
import EmptyState from './EmptyState.vue'

interface Props {
  loading?: boolean
  empty?: boolean
  emptyText?: string
}

withDefaults(defineProps<Props>(), {
  loading: false,
  empty: false,
  emptyText: '暂无数据',
})
</script>

<template>
  <div class="record-list">
    <a-spin :spinning="loading">
      <EmptyState v-if="empty && !loading" :text="emptyText" />
      <div v-else class="record-items">
        <slot />
      </div>
    </a-spin>
  </div>
</template>

<style scoped>
.record-list {
  background: var(--color-bg-elevated);
  border-radius: var(--radius-lg);
  border: 2px dashed var(--color-border);
  padding: 6px;
  overflow: hidden;
}

.record-items {
  display: flex;
  flex-direction: column;
  gap: 4px;
}
</style>
