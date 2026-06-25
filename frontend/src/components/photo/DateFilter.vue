<script setup lang="ts">
import dayjs from 'dayjs'
import { useI18n } from 'vue-i18n'

const { t, locale } = useI18n()

defineProps<{
  months: string[]
  monthCounts: Record<string, number>
  activeMonth: string | null
}>()

defineEmits<{
  select: [month: string | null]
}>()

function formatMonth(month: string): string {
  const d = dayjs(month + '-01')
  if (locale.value === 'zh-CN') {
    return d.format('YYYY年MM月')
  }
  return d.format('YYYY-MM')
}
</script>

<template>
  <div class="date-filter">
    <div class="date-scroll">
      <button
        class="date-chip"
        :class="{ active: activeMonth === null }"
        @click="$emit('select', null)"
      >
        {{ t('photos.filter.all') }}
      </button>
      <button
        v-for="month in months"
        :key="month"
        class="date-chip"
        :class="{ active: activeMonth === month }"
        @click="$emit('select', activeMonth === month ? null : month)"
      >
        <span class="month-label">{{ formatMonth(month) }}</span>
        <span class="month-count">{{ monthCounts[month] || 0 }}</span>
      </button>
    </div>
  </div>
</template>

<style scoped>
.date-filter {
  width: 100%;
}

.date-scroll {
  display: flex;
  gap: 6px;
  overflow-x: auto;
  padding: 2px 0;
  scrollbar-width: none;
  -ms-overflow-style: none;
}

.date-scroll::-webkit-scrollbar {
  display: none;
}

.date-chip {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  padding: 5px 10px;
  border-radius: var(--radius-full);
  font-size: 11px;
  font-weight: 500;
  color: var(--color-text-secondary);
  background: var(--color-bg);
  border: 1.5px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
  white-space: nowrap;
  flex-shrink: 0;
}

.date-chip:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

.date-chip.active {
  background: var(--color-primary);
  border-color: var(--color-primary);
  color: var(--color-bg-elevated);
}

.month-label {
  line-height: 1;
}

.month-count {
  font-size: 10px;
  opacity: 0.6;
  line-height: 1;
  font-weight: 600;
}
</style>
