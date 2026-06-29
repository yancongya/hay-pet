<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { ChevronLeft, ChevronRight, CalendarClock } from 'lucide-vue-next'

const { t } = useI18n()

export type TimeScope = 'month' | 'quarter' | 'year' | 'all'

const props = defineProps<{
  scope: TimeScope
  year: number
  month: number // 1-12
}>()

const emit = defineEmits<{
  'update:scope': [value: TimeScope]
  'update:year': [value: number]
  'update:month': [value: number]
  goToLatest: []
}>()

const scopeOptions: { key: TimeScope; labelKey: string }[] = [
  { key: 'month', labelKey: 'insights.scope.month' },
  { key: 'quarter', labelKey: 'insights.scope.quarter' },
  { key: 'year', labelKey: 'insights.scope.year' },
  { key: 'all', labelKey: 'insights.scope.all' },
]

const periodLabel = computed(() => {
  if (props.scope === 'month') {
    return t('insights.period.yearMonth', { year: props.year, month: props.month })
  }
  if (props.scope === 'quarter') {
    const q = Math.ceil(props.month / 3)
    return t('insights.period.quarter', { year: props.year, quarter: q })
  }
  if (props.scope === 'year') {
    return t('insights.period.year', { year: props.year })
  }
  return t('insights.period.allTime')
})

function handlePrev() {
  if (props.scope === 'all') return
  if (props.scope === 'month') {
    if (props.month === 1) {
      emit('update:year', props.year - 1)
      emit('update:month', 12)
    } else {
      emit('update:month', props.month - 1)
    }
  } else if (props.scope === 'quarter') {
    const q = Math.ceil(props.month / 3)
    if (q === 1) {
      emit('update:year', props.year - 1)
      emit('update:month', 10)
    } else {
      emit('update:month', (q - 2) * 3 + 1)
    }
  } else {
    emit('update:year', props.year - 1)
  }
}

function handleNext() {
  if (props.scope === 'all') return
  if (props.scope === 'month') {
    if (props.month === 12) {
      emit('update:year', props.year + 1)
      emit('update:month', 1)
    } else {
      emit('update:month', props.month + 1)
    }
  } else if (props.scope === 'quarter') {
    const q = Math.ceil(props.month / 3)
    if (q === 4) {
      emit('update:year', props.year + 1)
      emit('update:month', 1)
    } else {
      emit('update:month', q * 3 + 1)
    }
  } else {
    emit('update:year', props.year + 1)
  }
}

function handleGoToLatest() {
  emit('goToLatest')
}

function setScope(scope: TimeScope) {
  emit('update:scope', scope)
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
    <button class="scope-latest" :title="t('photos.filter.goToLatest')" @click="handleGoToLatest">
      <CalendarClock :size="14" />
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
  min-width: 100px;
  text-align: center;
  white-space: nowrap;
}

.scope-latest {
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

.scope-latest:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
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
    min-width: 80px;
  }

  .scope-tab {
    padding: 3px 8px;
    font-size: 10px;
  }
}
</style>
