<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { ChevronLeft, ChevronRight, Calendar } from 'lucide-vue-next'

const { t } = useI18n()

interface Props {
  modelValue: string
  dimension: 'day' | 'week' | 'month' | 'year'
}

const props = defineProps<Props>()
const emit = defineEmits<{
  'update:modelValue': [value: string]
  'update:dimension': [value: 'day' | 'week' | 'month' | 'year']
}>()

const dimensionOptions = computed(() => [
  { value: 'day', label: t('common.dimension.day') },
  { value: 'week', label: t('common.dimension.week') },
  { value: 'month', label: t('common.dimension.month') },
  { value: 'year', label: t('common.dimension.year') },
])

const displayPeriod = computed(() => {
  const date = new Date(props.modelValue)
  if (isNaN(date.getTime())) return props.modelValue

  switch (props.dimension) {
    case 'day':
      return date.toLocaleDateString('zh-CN', { year: 'numeric', month: 'long', day: 'numeric' })
    case 'week':
      const weekStart = new Date(date)
      weekStart.setDate(date.getDate() - date.getDay())
      const weekEnd = new Date(weekStart)
      weekEnd.setDate(weekStart.getDate() + 6)
      return `${weekStart.toLocaleDateString('zh-CN', { month: 'short', day: 'numeric' })} - ${weekEnd.toLocaleDateString('zh-CN', { month: 'short', day: 'numeric' })}`
    case 'month':
      return date.toLocaleDateString('zh-CN', { year: 'numeric', month: 'long' })
    case 'year':
      return `${date.getFullYear()}${t('common.unit.year')}`
    default:
      return props.modelValue
  }
})

function prev() {
  const date = new Date(props.modelValue)
  switch (props.dimension) {
    case 'day':
      date.setDate(date.getDate() - 1)
      break
    case 'week':
      date.setDate(date.getDate() - 7)
      break
    case 'month':
      date.setMonth(date.getMonth() - 1)
      break
    case 'year':
      date.setFullYear(date.getFullYear() - 1)
      break
  }
  emit('update:modelValue', date.toISOString().split('T')[0])
}

function next() {
  const date = new Date(props.modelValue)
  switch (props.dimension) {
    case 'day':
      date.setDate(date.getDate() + 1)
      break
    case 'week':
      date.setDate(date.getDate() + 7)
      break
    case 'month':
      date.setMonth(date.getMonth() + 1)
      break
    case 'year':
      date.setFullYear(date.getFullYear() + 1)
      break
  }
  emit('update:modelValue', date.toISOString().split('T')[0])
}

function goToday() {
  emit('update:modelValue', new Date().toISOString().split('T')[0])
}

function onDimensionChange(value: string) {
  emit('update:dimension', value as any)
}
</script>

<template>
  <div class="date-navigator">
    <button type="button" class="nav-btn" @click="prev">
      <ChevronLeft :size="16" />
    </button>

    <a-select
      :value="dimension"
      size="small"
      class="dimension-select"
      @change="onDimensionChange"
    >
      <a-select-option v-for="opt in dimensionOptions" :key="opt.value" :value="opt.value">
        {{ opt.label }}
      </a-select-option>
    </a-select>

    <span class="current-period">{{ displayPeriod }}</span>

    <button type="button" class="nav-btn" @click="next">
      <ChevronRight :size="16" />
    </button>

    <button type="button" class="today-btn" @click="goToday">
      <Calendar :size="14" />
      <span>{{ t('common.action.today') }}</span>
    </button>
  </div>
</template>

<style scoped>
.date-navigator {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 12px;
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow);
  font-family: var(--font-handwrite);
}

.nav-btn {
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-warm);
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
}

.nav-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
  transform: scale(1.05);
}

.nav-btn:active {
  transform: scale(0.95);
}

.dimension-select {
  width: 64px !important;
}

.current-period {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
  min-width: 100px;
  text-align: center;
}

.today-btn {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 4px 10px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-warm);
  color: var(--color-text-secondary);
  font-size: 12px;
  font-weight: 500;
  font-family: var(--font-handwrite);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
}

.today-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

.today-btn:active {
  transform: scale(0.95);
}
</style>
