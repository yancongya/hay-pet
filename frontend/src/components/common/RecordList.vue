<script setup lang="ts">
import { useI18n } from 'vue-i18n'
import EmptyState from './EmptyState.vue'

const { t } = useI18n()

interface Props {
  loading?: boolean
  empty?: boolean
  emptyText?: string
}

withDefaults(defineProps<Props>(), {
  loading: false,
  empty: false,
  emptyText: '',
})
</script>

<template>
  <div class="record-list">
    <a-spin :spinning="loading">
      <EmptyState v-if="empty && !loading" :text="emptyText || t('common.empty.noData')" />
      <div v-else class="record-items">
        <slot />
      </div>
    </a-spin>
  </div>
</template>

<style scoped>
.record-list {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
  padding: 4px;
  overflow: hidden;
}

.record-items {
  display: flex;
  flex-direction: column;
  gap: 4px;
}
</style>
