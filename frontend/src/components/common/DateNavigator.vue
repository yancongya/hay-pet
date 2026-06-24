<script setup lang="ts">
import { computed } from 'vue'
import { LeftOutlined, RightOutlined } from '@ant-design/icons-vue'

interface Props {
  modelValue: string
  dimension: 'day' | 'week' | 'month' | 'year'
}

const props = defineProps<Props>()
const emit = defineEmits<{
  'update:modelValue': [value: string]
  'update:dimension': [value: 'day' | 'week' | 'month' | 'year']
}>()

const dimensionOptions = [
  { value: 'day', label: '日' },
  { value: 'week', label: '周' },
  { value: 'month', label: '月' },
  { value: 'year', label: '年' },
]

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
      return `${date.getFullYear()} 年`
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
    <a-button size="small" @click="prev">
      <LeftOutlined />
    </a-button>

    <a-select
      :value="dimension"
      size="small"
      style="width: 70px"
      @change="onDimensionChange"
    >
      <a-select-option v-for="opt in dimensionOptions" :key="opt.value" :value="opt.value">
        {{ opt.label }}
      </a-select-option>
    </a-select>

    <span class="current-period">{{ displayPeriod }}</span>

    <a-button size="small" @click="next">
      <RightOutlined />
    </a-button>

    <a-button size="small" @click="goToday">今天</a-button>
  </div>
</template>

<style scoped>
.date-navigator {
  display: flex;
  align-items: center;
  gap: var(--space-sm);
  padding: var(--space-sm) var(--space-md);
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border, #f0ebe3);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.current-period {
  font-size: var(--font-size-sm);
  font-weight: 600;
  color: var(--color-text);
  min-width: 120px;
  text-align: center;
}
</style>
