<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { ChevronLeft, ChevronRight } from 'lucide-vue-next'

const { t } = useI18n()

export type TimeScope = 'month' | 'year' | 'all'

const props = defineProps<{
  scope: TimeScope
  year: number
}>()

const emit = defineEmits<{
  'update:scope': [value: TimeScope]
  'update:year': [value: number]
  prev: []
  next: []
  today: []
}>()

const scopeOptions: { key: TimeScope; labelKey: string }[] = [
  { key: 'month', labelKey: 'insights.scope.month' },
  { key: 'year', labelKey: 'insights.scope.year' },
  { key: 'all', labelKey: 'insights.scope.all' },
]

const periodLabel = computed(() => {
  const now = new Date()
  if (props.scope === 'month') {
    return t('insights.period.yearMonth', { year: now.getFullYear(), month: now.getMonth() + 1 })
  }
  if (props.scope === 'year') {
    return t('insights.period.year', { year: props.year })
  }
  return t('insights.period.allTime')
})

function handlePrev() {
  if (props.scope === 'all') return
  emit('update:year', props.year - 1)
  emit('prev')
}

function handleNext() {
  if (props.scope === 'all') return
  emit('update:year', props.year + 1)
  emit('next')
}

function handleToday() {
  emit('update:year', new Date().getFullYear())
  emit('today')
}

function setScope(scope: TimeScope) {
  emit('update:scope', scope)
  if (scope === 'all') {
    handleToday()
  }
}
</script>

<template>
  <div class="time-scope-selector">
    <button class="scope-arrow" :disabled="scope === 'all'" @click="handlePrev">
      <ChevronLeft :size="14" />
    </button>
    <span class="scope-label">{{ periodLabel }}</span>
    <button class="scope-arrow" :disabled="scope === 'all'" @click="handleNext">
      <ChevronRight :size="14" />
    </button>
    <div class="scope-tabs">
      <button
        v-for="opt in scopeOptions"
        :key="opt.key"
        class="scope-tab"
        :class="{ active: scope === opt.key }"
        @click="setScope(opt.key)"
      >
        {{ t(opt.labelKey) }}
      </button>
    </div>
  </div>
</template>

<style scoped>
.time-scope-selector {
  display: flex;
  align-items: center;
  gap: 6px;
  flex-wrap: wrap;
}

.scope-arrow {
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 6px;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
  padding: 0;
}

.scope-arrow:hover:not(:disabled) {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

.scope-arrow:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

.scope-label {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
  min-width: 80px;
  text-align: center;
  white-space: nowrap;
}

.scope-tabs {
  display: flex;
  gap: 2px;
  padding: 2px;
  border-radius: 6px;
  border: 1px solid var(--color-border);
  background: var(--color-bg);
  margin-left: 4px;
}

.scope-tab {
  padding: 4px 10px;
  border-radius: 4px;
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: none;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
  white-space: nowrap;
}

.scope-tab:hover:not(.active) {
  color: var(--color-primary);
}

.scope-tab.active {
  background: var(--color-primary);
  color: var(--color-bg-elevated);
}

/* 响应式 */
@media (max-width: 576px) {
  .time-scope-selector {
    gap: 4px;
  }

  .scope-label {
    font-size: 12px;
    min-width: 60px;
  }

  .scope-tab {
    padding: 3px 8px;
    font-size: 10px;
  }
}
</style>
