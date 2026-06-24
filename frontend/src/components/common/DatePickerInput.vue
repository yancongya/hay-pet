<script setup lang="ts">
import dayjs, { type Dayjs } from 'dayjs'

interface Props {
  modelValue: string | null
  type?: 'date' | 'datetime'
  placeholder?: string
}

const props = withDefaults(defineProps<Props>(), {
  type: 'date',
  placeholder: '请选择日期',
})

const emit = defineEmits<{
  'update:modelValue': [value: string | null]
}>()

function handleChange(_date: Dayjs | null, dateString: string) {
  emit('update:modelValue', dateString || null)
}

function formatForInput(): string {
  if (!props.modelValue) return ''
  const d = dayjs(props.modelValue)
  return d.isValid() ? d.format('YYYY-MM-DD') : ''
}
</script>

<template>
  <div class="sketch-date-wrapper">
    <a-date-picker
      :value="modelValue ? dayjs(modelValue) : null"
      :placeholder="placeholder"
      format="YYYY-MM-DD"
      value-format="YYYY-MM-DD"
      :allow-clear="true"
      class="sketch-date-picker"
      @change="handleChange"
    />
  </div>
</template>

<style scoped>
.sketch-date-wrapper {
  width: 100%;
}

:deep(.sketch-date-picker) {
  width: 100% !important;
}

:deep(.sketch-date-picker .ant-picker-input) {
  height: 40px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
  font-family: var(--font-handwrite);
  font-size: 14px;
  color: var(--color-text);
  transition: border-color 0.15s, box-shadow 0.15s;
  box-shadow: 0 1px 2px rgba(0, 0, 0, 0.04);
}

:deep(.sketch-date-picker .ant-picker-input:hover) {
  border-color: var(--color-primary-border);
}

:deep(.sketch-date-picker.ant-picker-focused .ant-picker-input) {
  border-color: var(--color-primary) !important;
  box-shadow: 0 0 0 3px var(--color-primary-bg) !important;
}

:deep(.sketch-date-picker .ant-picker-input input) {
  font-family: var(--font-handwrite);
  color: var(--color-text);
}

:deep(.sketch-date-picker .ant-picker-input input::placeholder) {
  color: var(--color-text-tertiary);
}

:deep(.sketch-date-picker .ant-picker-suffix) {
  color: var(--color-text-tertiary);
}

:deep(.sketch-date-picker .ant-picker-clear) {
  color: var(--color-text-tertiary);
}

:deep(.sketch-date-picker .ant-picker-clear:hover) {
  color: var(--color-text);
}

/* 日历弹出面板 */
:deep(.ant-picker-dropdown .ant-picker-panel-container) {
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  box-shadow: var(--sketch-shadow-lg);
  overflow: hidden;
}

:deep(.ant-picker-dropdown .ant-picker-header) {
  border-bottom: 1px solid var(--color-border);
  font-family: var(--font-handwrite);
}

:deep(.ant-picker-dropdown .ant-picker-header button) {
  color: var(--color-text-secondary);
}

:deep(.ant-picker-dropdown .ant-picker-header button:hover) {
  color: var(--color-primary);
}

:deep(.ant-picker-dropdown .ant-picker-cell-selected .ant-picker-cell-inner) {
  background: var(--color-primary);
}

:deep(.ant-picker-dropdown .ant-picker-cell:hover:not(.ant-picker-cell-selected) .ant-picker-cell-inner) {
  background: var(--color-primary-bg);
}
</style>
