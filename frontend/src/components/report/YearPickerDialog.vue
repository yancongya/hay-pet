<script setup lang="ts">
import { ref, computed, onMounted, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { X, Sparkles } from 'lucide-vue-next'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'

const props = defineProps<{
  visible: boolean
}>()

const emit = defineEmits<{
  close: []
  select: [year: number]
}>()

const { t } = useI18n()
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()

const selectedYear = ref<number | null>(null)
const isLoading = ref(false)

const currentYear = new Date().getFullYear()

const firstRecordYear = computed(() => {
  const allDates: string[] = []

  const weights = weightStore.currentRecords?.value || []
  const expenses = expensesStore.currentRecords?.value || []
  const events = eventsStore.currentRecords?.value || []

  weights.forEach(r => { if (r.date) allDates.push(r.date) })
  expenses.forEach(r => { if (r.date) allDates.push(r.date) })
  events.forEach(r => { if (r.date) allDates.push(r.date) })

  if (allDates.length === 0) return currentYear

  const sorted = allDates.sort()
  return new Date(sorted[0]).getFullYear()
})

const yearOptions = computed(() => {
  const years: number[] = []
  for (let y = currentYear; y >= firstRecordYear.value; y--) {
    years.push(y)
  }
  return years.length > 0 ? years : [currentYear]
})

function recordsForYear(year: number): number {
  const weights = weightStore.currentRecords?.value || []
  const expenses = expensesStore.currentRecords?.value || []
  const events = eventsStore.currentRecords?.value || []
  return [...weights, ...expenses, ...events].filter((record) => {
    if (!record.date) return false
    return new Date(record.date).getFullYear() === year
  }).length
}

function yearBadge(year: number): string {
  const count = recordsForYear(year)
  if (count >= 24) return '完整年鉴'
  if (count > 0) return '轻量年鉴'
  return '空白年鉴'
}

function yearHint(year: number): string {
  const count = recordsForYear(year)
  if (count === 0) return '可先生成封面，再补记录'
  return `${count} 条记录可用于生成`
}

function handleSelectYear(year: number) {
  selectedYear.value = year
  isLoading.value = true
  setTimeout(() => {
    emit('select', year)
    isLoading.value = false
  }, 500)
}

function handleClose() {
  selectedYear.value = null
  emit('close')
}
</script>

<template>
  <Teleport to="body">
    <Transition name="fade">
      <div v-if="visible" class="year-picker-overlay" @click.self="handleClose">
        <div class="year-picker-dialog">
          <div class="dialog-header">
            <div class="header-icon">
              <Sparkles :size="20" />
            </div>
            <div class="header-text">
              <h3 class="dialog-title">{{ t('report.entry.title') }}</h3>
              <p class="dialog-subtitle">{{ t('report.entry.subtitle') }}</p>
            </div>
            <button class="close-btn" @click="handleClose">
              <X :size="18" />
            </button>
          </div>

          <div class="year-grid">
            <button
              v-for="(year, index) in yearOptions"
              :key="year"
              class="year-btn"
              :class="{ current: index === 0, selected: selectedYear === year }"
              :disabled="isLoading"
              @click="handleSelectYear(year)"
            >
              <span v-if="isLoading && selectedYear === year" class="loading-spinner" />
              <span v-else class="year-content">
                <span class="year-number">{{ year }}</span>
                <span class="year-badge">{{ yearBadge(year) }}</span>
                <span class="year-hint">{{ yearHint(year) }}</span>
              </span>
            </button>
          </div>

          <div class="dialog-footer">
            <button class="cancel-btn" @click="handleClose" :disabled="isLoading">
              {{ t('common.action.cancel') }}
            </button>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.year-picker-overlay {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(18, 14, 11, 0.64);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 1000;
  backdrop-filter: blur(8px);
  padding: 1rem;
}

.year-picker-dialog {
  position: relative;
  overflow: hidden;
  background:
    linear-gradient(var(--color-bg-elevated), var(--color-bg-elevated)),
    repeating-linear-gradient(0deg, transparent 0 22px, color-mix(in srgb, var(--color-primary) 10%, transparent) 22px 23px);
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius);
  width: 100%;
  max-width: 390px;
  padding: 1.5rem;
  box-shadow: var(--sketch-shadow-lg);
  transform: rotate(-0.8deg);
}

.dialog-header {
  display: flex;
  align-items: flex-start;
  gap: 12px;
  margin-bottom: 1.5rem;
}

.header-icon {
  width: 40px;
  height: 40px;
  background: var(--color-primary-bg);
  border: 2px solid var(--color-primary);
  border-radius: 44% 56% 50% 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-primary);
  flex-shrink: 0;
}

.header-text {
  flex: 1;
}

.dialog-title {
  font-size: 1rem;
  font-weight: 700;
  margin: 0 0 4px 0;
  color: var(--color-text);
}

.dialog-subtitle {
  font-size: 0.75rem;
  color: var(--color-text-secondary);
  margin: 0;
}

.close-btn {
  background: var(--color-bg-secondary);
  border: 1px solid var(--color-border);
  padding: 4px;
  cursor: pointer;
  color: var(--color-text-secondary);
  border-radius: 8px;
  transition: background 0.2s;
}

.close-btn:hover {
  background: var(--color-bg-secondary);
}

.year-grid {
  display: grid;
  grid-template-columns: 1fr;
  gap: 10px;
  max-height: 310px;
  overflow-y: auto;
  padding-right: 4px;
}

.year-btn {
  padding: 12px 14px;
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: color-mix(in srgb, var(--color-bg) 86%, transparent);
  cursor: pointer;
  transition: all 0.2s ease;
  display: flex;
  align-items: center;
  justify-content: flex-start;
  min-height: 76px;
  text-align: left;
}

.year-btn:hover:not(:disabled) {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.year-btn.current {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.year-btn.selected {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.year-btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.year-content {
  display: grid;
  gap: 3px;
}

.year-number {
  font-size: 1.125rem;
  font-weight: 700;
  color: var(--color-text);
  font-variant-numeric: tabular-nums;
}

.year-btn.current .year-number {
  color: var(--color-primary);
}

.year-badge {
  font-size: 0.78rem;
  font-weight: 900;
  color: var(--color-primary);
}

.year-hint {
  font-size: 0.74rem;
  color: var(--color-text-secondary);
}

.loading-spinner {
  width: 20px;
  height: 20px;
  border: 2px solid rgba(255, 255, 255, 0.3);
  border-top-color: white;
  border-radius: 50%;
  animation: spin 0.8s linear infinite;
}

@keyframes spin {
  to { transform: rotate(360deg); }
}

.dialog-footer {
  margin-top: 1.5rem;
  display: flex;
  justify-content: flex-end;
}

.cancel-btn {
  padding: 8px 20px;
  background: none;
  border: 1px solid var(--color-border);
  border-radius: 8px;
  font-size: 0.875rem;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all 0.2s;
}

.cancel-btn:hover:not(:disabled) {
  background: var(--color-bg-secondary);
}

.cancel-btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.3s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}

@media (max-width: 768px) {
  .year-picker-dialog {
    max-width: 100%;
    border-radius: 16px;
  }

  .year-grid {
    gap: 8px;
  }

  .year-btn {
    padding: 12px 8px;
    min-height: 48px;
  }
}
</style>
