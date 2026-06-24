<script setup lang="ts">
import { type Component } from 'vue'
import { Pencil, Trash2 } from 'lucide-vue-next'

interface Props {
  icon?: Component
  iconColor?: string
  title: string
  subtitle?: string
  value?: string | number
  valueColor?: string
  editable?: boolean
  deletable?: boolean
}

withDefaults(defineProps<Props>(), {
  iconColor: '#ff8c42',
  editable: true,
  deletable: true,
})

const emit = defineEmits<{
  edit: []
  delete: []
}>()
</script>

<template>
  <div class="record-row al-icon-wrapper">
    <div class="record-icon" :style="{ background: iconColor + '20' }">
      <component v-if="icon" :is="icon" :size="22" :stroke-width="2" class="icon-component" :style="{ color: iconColor }" />
    </div>

    <div class="record-content">
      <div class="record-main">
        <span class="record-title">{{ title }}</span>
      </div>
      <span v-if="subtitle" class="record-subtitle">{{ subtitle }}</span>
      <slot name="extra" />
    </div>

    <div v-if="value !== undefined" class="record-value" :style="{ color: valueColor }">
      {{ value }}
    </div>

    <div class="record-actions">
      <a-button v-if="editable" type="text" size="small" class="action-btn edit-btn" @click.stop="emit('edit')">
        <Pencil :size="14" />
      </a-button>
      <a-button v-if="deletable" type="text" size="small" class="action-btn delete-btn" @click.stop="emit('delete')">
        <Trash2 :size="14" />
      </a-button>
    </div>
  </div>
</template>

<style scoped>
.record-row {
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 14px 16px;
  background: white;
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border, #f0ebe3);
  transition: all var(--duration-normal, 0.3s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  cursor: pointer;
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.record-row:hover {
  border-color: var(--color-primary, #ff8c42);
  transform: translateX(2px);
  box-shadow: var(--sketch-shadow-lg, 2px 3px 0 rgba(255, 140, 66, 0.18));
}

.record-row:active {
  transform: translateX(1px);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.record-icon {
  width: 48px;
  height: 48px;
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  transition: transform var(--duration-fast, 0.2s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  border: 2px solid currentColor;
}

.record-row:hover .record-icon {
  transform: scale(1.08) rotate(-5deg);
}

.record-content {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.record-main {
  display: flex;
  align-items: center;
  gap: var(--space-sm, 10px);
}

.record-title {
  font-size: 15px;
  font-weight: 600;
  color: var(--color-text, #2d3436);
}

.record-subtitle {
  font-size: 13px;
  color: var(--color-text-tertiary, #b2bec3);
}

.record-value {
  font-size: 18px;
  font-weight: 700;
  color: var(--color-text, #2d3436);
  flex-shrink: 0;
}

.record-actions {
  display: flex;
  gap: 4px;
  opacity: 0;
  transition: all var(--duration-fast, 0.2s);
  transform: translateX(10px);
}

.record-row:hover .record-actions {
  opacity: 1;
  transform: translateX(0);
}

.action-btn {
  width: 32px;
  height: 32px;
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all var(--duration-fast, 0.2s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  border: 1.5px solid currentColor;
}

.edit-btn:hover {
  background: var(--color-info-bg, #f0f9ff);
  color: var(--color-info, #74b9ff);
  transform: scale(1.08) rotate(-3deg);
}

.delete-btn:hover {
  background: var(--color-error-bg, #fff0f0);
  color: var(--color-error, #ff6b6b);
  transform: scale(1.08) rotate(3deg);
}
</style>
