<script setup lang="ts">
import dayjs, { type Dayjs } from 'dayjs'

interface Props {
  modelValue: string | null
  placeholder?: string
}

const props = withDefaults(defineProps<Props>(), {
  placeholder: '请选择日期',
})

const emit = defineEmits<{
  'update:modelValue': [value: string | null]
}>()

function handleChange(_date: Dayjs | null, dateString: string) {
  emit('update:modelValue', dateString || null)
}
</script>

<template>
  <a-date-picker
    :value="modelValue ? dayjs(modelValue) : null"
    :placeholder="placeholder"
    format="YYYY-MM-DD"
    value-format="YYYY-MM-DD"
    :allow-clear="true"
    class="sketch-date-picker"
    @change="handleChange"
  />
</template>

<style>
/* 共享日期组件样式（非 scoped，供两个组件共用） */
.sketch-date-picker {
  width: 100% !important;
}

.sketch-date-picker .ant-picker-input {
  height: 40px !important;
  border-radius: var(--sketch-radius-sm) !important;
  border: 1.5px solid var(--color-border) !important;
  background: var(--color-bg) !important;
  font-family: var(--font-handwrite) !important;
  font-size: 14px !important;
  color: var(--color-text) !important;
  transition: border-color 0.15s, box-shadow 0.15s !important;
  box-shadow: 0 1px 2px rgba(0, 0, 0, 0.04) !important;
}

.sketch-date-picker .ant-picker-input:hover {
  border-color: var(--color-primary-border) !important;
}

.sketch-date-picker.ant-picker-focused .ant-picker-input {
  border-color: var(--color-primary) !important;
  box-shadow: 0 0 0 3px var(--color-primary-bg) !important;
}

.sketch-date-picker .ant-picker-input input {
  font-family: var(--font-handwrite) !important;
  color: var(--color-text) !important;
}

.sketch-date-picker .ant-picker-input input::placeholder {
  color: var(--color-text-tertiary) !important;
}

.sketch-date-picker .ant-picker-suffix {
  color: var(--color-text-tertiary) !important;
}

.sketch-date-picker .ant-picker-clear {
  color: var(--color-text-tertiary) !important;
}

.sketch-date-picker .ant-picker-clear:hover {
  color: var(--color-text) !important;
}

/* 日历弹出面板 */
.ant-picker-dropdown .ant-picker-panel-container {
  border-radius: var(--sketch-radius-sm) !important;
  border: 1.5px solid var(--color-border) !important;
  box-shadow: var(--sketch-shadow-lg) !important;
  overflow: hidden !important;
}

.ant-picker-dropdown .ant-picker-header {
  border-bottom: 1px solid var(--color-border) !important;
  font-family: var(--font-handwrite) !important;
}

.ant-picker-dropdown .ant-picker-header button {
  color: var(--color-text-secondary) !important;
}

.ant-picker-dropdown .ant-picker-header button:hover {
  color: var(--color-primary) !important;
}

.ant-picker-dropdown .ant-picker-cell-selected .ant-picker-cell-inner {
  background: var(--color-primary) !important;
}

.ant-picker-dropdown .ant-picker-cell:hover:not(.ant-picker-cell-selected) .ant-picker-cell-inner {
  background: var(--color-primary-bg) !important;
}

.ant-picker-dropdown .ant-picker-time-panel {
  font-family: var(--font-handwrite) !important;
}
</style>
