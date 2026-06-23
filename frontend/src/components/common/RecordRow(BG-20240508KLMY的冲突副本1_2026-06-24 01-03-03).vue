<script setup lang="ts">
import { EditOutlined, DeleteOutlined } from '@ant-design/icons-vue'

interface Props {
  icon?: string
  iconColor?: string
  title: string
  subtitle?: string
  value?: string | number
  valueColor?: string
  editable?: boolean
  deletable?: boolean
}

withDefaults(defineProps<Props>(), {
  iconColor: '#f59e0b',
  editable: true,
  deletable: true,
})

const emit = defineEmits<{
  edit: []
  delete: []
}>()
</script>

<template>
  <div class="record-row">
    <div class="record-icon" :style="{ background: iconColor + '15', color: iconColor }">
      <slot name="icon">
        <span v-if="icon">{{ icon }}</span>
      </slot>
    </div>

    <div class="record-content">
      <div class="record-main">
        <span class="record-title">{{ title }}</span>
        <span v-if="subtitle" class="record-subtitle">{{ subtitle }}</span>
      </div>
      <slot name="extra" />
    </div>

    <div v-if="value !== undefined" class="record-value" :style="{ color: valueColor }">
      {{ value }}
    </div>

    <div class="record-actions">
      <a-button v-if="editable" type="text" size="small" @click.stop="emit('edit')">
        <EditOutlined />
      </a-button>
      <a-button v-if="deletable" type="text" size="small" danger @click.stop="emit('delete')">
        <DeleteOutlined />
      </a-button>
    </div>
  </div>
</template>

<style scoped>
.record-row {
  display: flex;
  align-items: center;
  gap: var(--space-md);
  padding: var(--space-md);
  border-bottom: 1px solid var(--color-border-secondary);
  transition: background var(--duration-fast);
}

.record-row:last-child {
  border-bottom: none;
}

.record-row:hover {
  background: var(--color-primary-bg);
}

.record-icon {
  width: 40px;
  height: 40px;
  border-radius: var(--radius-md);
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 18px;
  flex-shrink: 0;
}

.record-content {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.record-main {
  display: flex;
  align-items: center;
  gap: var(--space-sm);
}

.record-title {
  font-size: var(--font-size-sm);
  font-weight: 500;
  color: var(--color-text);
}

.record-subtitle {
  font-size: var(--font-size-xs);
  color: var(--color-text-tertiary);
}

.record-value {
  font-size: var(--font-size-md);
  font-weight: 600;
  color: var(--color-text);
  flex-shrink: 0;
}

.record-actions {
  display: flex;
  gap: var(--space-xs);
  opacity: 0;
  transition: opacity var(--duration-fast);
}

.record-row:hover .record-actions {
  opacity: 1;
}
</style>
