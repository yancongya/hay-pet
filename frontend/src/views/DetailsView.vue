<script setup lang="ts">
import { ref, computed, watch, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRoute } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { EXPENSE_CATEGORIES, EVENT_TYPES } from '@/mock/data'
import { type Component } from 'vue'
import {
  Scale,
  DollarSign,
  ClipboardList,
  Calendar,
  PawPrint,
  ChevronLeft,
  ChevronRight,
  Search,
  X,
  CalendarCheck,
  Clock,
  Eye,
  EyeOff,
} from 'lucide-vue-next'
import { useSettingsStore } from '@/stores/settings'
import RecordList from '@/components/common/RecordList.vue'
import RecordRow from '@/components/common/RecordRow.vue'
import TimeScopeSelector from '@/components/common/TimeScopeSelector.vue'
import { useRecordForm } from '@/composables/useRecordForm'
import { useInfiniteScroll } from '@/composables/useInfiniteScroll'
import { Modal, message } from 'ant-design-vue'

const { t, locale } = useI18n()
const settingsStore = useSettingsStore()
const route = useRoute()
const petStore = usePetStore()
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()

// RecordForm 全局状态
const { isOpen: formOpen, editRecord, editType, defaultType: formDefaultType, openEdit, closeForm } = useRecordForm()

// 类型筛选 - 从路由 query 初始化
const selectedType = ref<string | null>((route.query.type as string) || null)

// 日期格式化
function formatDate(dateStr: string): string {
  const d = new Date(dateStr + 'T00:00:00')
  return d.toLocaleDateString(locale.value === 'en' ? 'en-US' : 'zh-CN', {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
    weekday: 'long',
  })
}

// 搜索
const searchQuery = ref('')
const showSearch = ref(false)
let searchTimer: ReturnType<typeof setTimeout> | null = null

// 系统日志开关
const showSystemLogs = ref(false)

// 时间范围选择器
const timeScope = ref<'month' | 'year' | 'all'>('month')
const currentYear = ref(new Date().getFullYear())

function onSearchInput(value: string) {
  if (searchTimer) clearTimeout(searchTimer)
  searchTimer = setTimeout(() => {
    searchQuery.value = value
  }, 300)
}

function clearSearch() {
  searchQuery.value = ''
  showSearch.value = false
}

// 月份筛选（参考 BeeCount 的 selectedMonthProvider）
const selectedMonth = ref(new Date()) // 初始值先设当前月，后面会被修正
const monthInitialized = ref(false) // 是否已根据数据修正过月份

// 搜集所有记录中的最早/最晚日期，找到最近有数据的月份
function findLatestMonthWithData(): Date {
  const allDates: string[] = []
  weightStore.sortedRecords.value.forEach(r => allDates.push(r.date))
  expensesStore.sortedRecords.value.forEach(r => allDates.push(r.date))
  eventsStore.sortedRecords.value.forEach(r => allDates.push(r.date))

  if (allDates.length === 0) return new Date() // 没有任何数据就返回当前月

  // 找到最新日期
  allDates.sort((a, b) => b.localeCompare(a))
  const latest = new Date(allDates[0])
  return new Date(latest.getFullYear(), latest.getMonth(), 1)
}

// 初次加载时，如果当月没数据就跳到最近有数据的月份
function initMonthIfNeeded() {
  if (monthInitialized.value) return
  monthInitialized.value = true

  const { start, end } = currentMonthRange.value
  const hasDataInCurrentMonth = [
    ...weightStore.sortedRecords.value,
    ...expensesStore.sortedRecords.value,
    ...eventsStore.sortedRecords.value,
  ].some(r => {
    const d = new Date(r.date)
    return d >= start && d < end
  })

  if (!hasDataInCurrentMonth) {
    selectedMonth.value = findLatestMonthWithData()
  }
}

function toggleType(type: string) {
  selectedType.value = selectedType.value === type ? null : type
}

// 月份导航
function prevMonth() {
  const d = new Date(selectedMonth.value)
  d.setMonth(d.getMonth() - 1)
  selectedMonth.value = d
}

function nextMonth() {
  const d = new Date(selectedMonth.value)
  d.setMonth(d.getMonth() + 1)
  selectedMonth.value = d
}

function goToCurrentMonth() {
  selectedMonth.value = new Date()
}

// 计算当前月份显示文本
const currentMonthLabel = computed(() => {
  const d = selectedMonth.value
  return d.toLocaleDateString(locale.value === 'en' ? 'en-US' : 'zh-CN', { year: 'numeric', month: 'long' })
})

// 计算当前月份的日期范围
const currentMonthRange = computed(() => {
  const d = selectedMonth.value
  const start = new Date(d.getFullYear(), d.getMonth(), 1)
  const end = new Date(d.getFullYear(), d.getMonth() + 1, 1)
  return { start, end }
})

// 初始化：当月没数据就跳到最近有数据的月份
onMounted(() => {
  initMonthIfNeeded()
})

// 删除记录
function handleDelete(record: any, type: 'weight' | 'expense' | 'event') {
  Modal.confirm({
    title: t('common.modal.confirmDelete'),
    content: t('details.modal.deleteRecordConfirm'),
    okText: t('common.action.delete'),
    okType: 'danger',
    cancelText: t('common.action.cancel'),
    async onOk() {
      let success = false
      if (type === 'weight') {
        success = await weightStore.deleteRecord(record.id)
      } else if (type === 'expense') {
        success = await expensesStore.deleteRecord(record.id)
      } else if (type === 'event') {
        success = await eventsStore.deleteRecord(record.id)
      }
      if (success) {
        message.success(t('common.success.deleted'))
      }
    },
  })
}

// 打卡确认
function confirmCheckin(task: any) {
  const countdown = eventsStore.getCountdown(task)
  const countdownText = countdown < 0
    ? t('record.task.overdue', { days: Math.abs(countdown) })
    : countdown === 0
      ? t('record.task.today')
      : t('record.task.upcoming', { days: countdown })

  Modal.confirm({
    title: task.description,
    content: countdownText,
    okText: countdown < 0 ? t('details.task.makeCheckin') : t('details.task.checkin'),
    cancelText: t('common.action.cancel'),
    async onOk() {
      const success = await eventsStore.completeCheckin(task.id)
      if (success) {
        message.success(t('details.task.checkinSuccess'))
      }
    },
  })
}

// 统一记录列表
interface UnifiedRecord {
  id: string
  type: 'weight' | 'expense' | 'event'
  date: string
  title: string
  subtitle: string
  value: string
  icon: Component
  iconColor: string
  raw: any
  images?: string[]
}

// 获取分类/类型标签
function getCategoryLabel(category: string): string {
  return EXPENSE_CATEGORIES.find(c => c.value === category)?.label || category
}

function getEventLabel(type: string): string {
  return EVENT_TYPES.find(t => t.value === type)?.label || type
}

// 计算日期范围
function getDateRange(date: string, dimension: string): { start: Date; end: Date } {
  const d = new Date(date)
  let start: Date, end: Date

  switch (dimension) {
    case 'day':
      start = new Date(d.getFullYear(), d.getMonth(), d.getDate())
      end = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1)
      break
    case 'week':
      start = new Date(d)
      start.setDate(d.getDate() - d.getDay())
      start.setHours(0, 0, 0, 0)
      end = new Date(start)
      end.setDate(start.getDate() + 7)
      break
    case 'month':
      start = new Date(d.getFullYear(), d.getMonth(), 1)
      end = new Date(d.getFullYear(), d.getMonth() + 1, 1)
      break
    case 'year':
      start = new Date(d.getFullYear(), 0, 1)
      end = new Date(d.getFullYear() + 1, 0, 1)
      break
    default:
      start = new Date(d.getFullYear(), d.getMonth(), 1)
      end = new Date(d.getFullYear(), d.getMonth() + 1, 1)
  }

  return { start, end }
}

const allRecords = computed<UnifiedRecord[]>(() => {
  const records: UnifiedRecord[] = []

  // 体重记录
  weightStore.sortedRecords.value.forEach(w => {
    records.push({
      id: w.id,
      type: 'weight',
      date: w.date,
      title: `${t('details.record.weightPrefix')} ${w.weight} ${settingsStore.weightUnit}`,
      subtitle: w.notes || '',
      value: `${w.weight} ${settingsStore.weightUnit}`,
      icon: Scale,
      iconColor: 'var(--color-category-weight)',
      raw: w,
      images: w.images || [],
    })
  })

  // 花费记录
  expensesStore.sortedRecords.value.forEach(e => {
    records.push({
      id: e.id,
      type: 'expense',
      date: e.date,
      title: e.description || getCategoryLabel(e.category),
      subtitle: getCategoryLabel(e.category),
      value: `${locale.value === 'en' ? '$' : '¥'}${e.amount}`,
      icon: DollarSign,
      iconColor: 'var(--color-category-expense)',
      raw: e,
      images: e.images || [],
    })
  })

  // 事件记录（排除打卡任务，根据开关决定是否显示系统日志）
  eventsStore.sortedRecords.value.forEach(e => {
    if (e.event_category === 'checkin_task') return
    if (e.event_category === 'system' && !showSystemLogs.value) return
    records.push({
      id: e.id,
      type: 'event',
      date: e.date,
      title: e.description,
      subtitle: getEventLabel(e.record_type),
      value: '',
      icon: ClipboardList,
      iconColor: e.event_category === 'system' ? 'var(--color-text-secondary)' : 'var(--color-category-event)',
      raw: e,
      images: e.images || [],
    })
  })

  // 按日期排序
  records.sort((a, b) => b.date.localeCompare(a.date))
  return records
})

// 筛选后的记录（按月份筛选 + 搜索）
const filteredRecords = computed(() => {
  let records = allRecords.value

  // 按类型筛选
  if (selectedType.value) {
    records = records.filter(r => r.type === selectedType.value)
  }

  // 按月份筛选
  const { start, end } = currentMonthRange.value
  records = records.filter(r => {
    const recordDate = new Date(r.date)
    return recordDate >= start && recordDate < end
  })

  // 按关键词搜索
  if (searchQuery.value.trim()) {
    const q = searchQuery.value.trim().toLowerCase()
    records = records.filter(r =>
      r.title.toLowerCase().includes(q) ||
      r.subtitle.toLowerCase().includes(q) ||
      r.value.toString().toLowerCase().includes(q) ||
      (r.raw.notes && r.raw.notes.toLowerCase().includes(q)) ||
      (r.raw.description && r.raw.description.toLowerCase().includes(q))
    )
  }

  return records
})

// 无限滚动
const {
  displayedItems: displayedRecords,
  hasMore,
  loading: infiniteLoading,
  sentinelRef,
} = useInfiniteScroll(() => filteredRecords.value, { pageSize: 30 })

// 重置分页（当筛选条件变化时）
watch(selectedType, () => {
  // 无限滚动会在筛选变化时自动重置
})

// 按日期分组
const groupedRecords = computed(() => {
  const groups: Record<string, UnifiedRecord[]> = {}
  displayedRecords.value.forEach(record => {
    const dateKey = record.date.split('T')[0]
    if (!groups[dateKey]) {
      groups[dateKey] = []
    }
    groups[dateKey].push(record)
  })
  return Object.entries(groups).map(([date, records]) => ({ date, records }))
})

// 统计卡片（按当前月份筛选后计算）
const stats = computed(() => {
  const { start, end } = currentMonthRange.value

  const weightCount = weightStore.sortedRecords.value.filter(r => {
    const d = new Date(r.date)
    return d >= start && d < end
  }).length

  const expenseCount = expensesStore.sortedRecords.value.filter(r => {
    const d = new Date(r.date)
    return d >= start && d < end
  }).length

  const eventCount = eventsStore.sortedRecords.value.filter(r => {
    const d = new Date(r.date)
    return d >= start && d < end
  }).length

  return [
    {
      type: 'weight',
      icon: Scale,
      label: t('details.stats.weight'),
      value: weightCount,
      color: 'var(--color-category-weight)',
    },
    {
      type: 'expense',
      icon: DollarSign,
      label: t('details.stats.expenses'),
      value: expenseCount,
      color: 'var(--color-category-expense)',
    },
    {
      type: 'event',
      icon: ClipboardList,
      label: t('details.stats.events'),
      value: eventCount,
      color: 'var(--color-category-event)',
    },
  ]
})
</script>

<template>
  <div class="details-page">
    <!-- 顶部筛选栏（对齐洞察页） -->
    <div class="filter-bar">
      <div class="type-filter">
        <button
          v-for="stat in stats"
          :key="stat.type"
          class="tf-tab"
          :class="{ active: selectedType === stat.type }"
          @click="toggleType(stat.type)"
        >
          <component :is="stat.icon" :size="14" :stroke-width="2" />
          <span>{{ stat.label }}</span>
        </button>
      </div>
      <div class="scope-nav">
        <TimeScopeSelector
          :scope="timeScope"
          :year="currentYear"
          @update:scope="timeScope = $event"
          @update:year="currentYear = $event"
        />
        <button type="button" class="search-toggle" :class="{ active: showSearch }" @click="showSearch = !showSearch">
          <Search :size="14" />
        </button>
      </div>
    </div>

    <!-- 搜索栏 -->
    <Transition name="search">
      <div v-if="showSearch" class="search-bar">
        <Search :size="14" class="search-icon" />
        <input
          type="text"
          class="search-input"
          :placeholder="t('details.placeholder.search')"
          :value="searchQuery"
          @input="onSearchInput(($event.target as HTMLInputElement).value)"
        />
        <button v-if="searchQuery" type="button" class="search-clear" @click="clearSearch">
          <X :size="14" />
        </button>
      </div>
    </Transition>

    <!-- 系统日志开关 (事件 tab 选中时显示) -->
    <div v-if="selectedType === 'event'" class="log-toggle-row">
      <button type="button" class="log-toggle-btn" @click="showSystemLogs = !showSystemLogs">
        <component :is="showSystemLogs ? Eye : EyeOff" :size="14" />
        <span>{{ showSystemLogs ? t('details.task.hideLogs') : t('details.task.showLogs') }}</span>
      </button>
    </div>

    <!-- 滚动记录列表 -->
    <div class="scroll-container">
      <!-- 待办任务区域（仅在未筛选类型或选中事件时显示） -->
      <div v-if="(!selectedType || selectedType === 'event') && eventsStore.pendingTasks.value.length > 0" class="pending-tasks-section">
        <div class="section-header">
          <CalendarCheck :size="16" />
          <span>{{ t('details.task.pendingTasks') }}</span>
          <span class="task-count">{{ eventsStore.pendingTasks.value.length }}</span>
        </div>
        <div class="task-list">
          <div
            v-for="task in eventsStore.pendingTasks.value"
            :key="task.id"
            class="task-item"
          >
            <div class="task-info">
              <span class="task-name">{{ task.description }}</span>
              <span class="task-meta">
                <Clock :size="12" />
                <span :class="eventsStore.getCountdown(task) < 0 ? 'overdue' : eventsStore.getCountdown(task) === 0 ? 'today' : ''">
                  {{ eventsStore.getCountdown(task) < 0 ? t('record.task.overdue', { days: Math.abs(eventsStore.getCountdown(task)) }) : eventsStore.getCountdown(task) === 0 ? t('record.task.today') : t('record.task.upcoming', { days: eventsStore.getCountdown(task) }) }}
                </span>
              </span>
            </div>
            <button type="button" class="checkin-btn" :class="{ overdue: eventsStore.getCountdown(task) < 0 }" @click="confirmCheckin(task)">
              <CalendarCheck :size="14" />
              {{ eventsStore.getCountdown(task) < 0 ? t('details.task.makeCheckin') : t('details.task.checkin') }}
            </button>
          </div>
        </div>
      </div>

      <div v-for="group in groupedRecords" :key="group.date" class="record-group">
        <div class="group-date">
          <Calendar :size="14" />
          {{ formatDate(group.date) }}
        </div>
        <RecordList>
          <RecordRow
            v-for="record in group.records"
            :key="record.id"
            :icon="record.icon"
            :icon-color="record.iconColor"
            :title="record.title"
            :subtitle="record.subtitle"
            :value="record.value"
            :images="record.images"
            @edit="openEdit(record.raw, record.type)"
            @delete="handleDelete(record.raw, record.type)"
          />
        </RecordList>
      </div>

      <!-- 无限滚动 sentinel -->
      <div v-if="hasMore" ref="sentinelRef" class="infinite-sentinel">
        <div v-if="infiniteLoading" class="loading-indicator">
          <span class="loading-spinner"></span>
          <span>{{ t('common.status.loading') }}</span>
        </div>
      </div>

      <!-- 没有更多了 -->
      <div v-if="!hasMore && displayedRecords.length > 0 && !infiniteLoading" class="no-more">
        {{ t('details.status.noMore') }}
      </div>

      <div v-if="filteredRecords.length === 0" class="empty-state">
        <div class="empty-icon-wrapper">
          <PawPrint :size="64" :stroke-width="1.5" class="empty-icon" />
        </div>
        <p class="empty-text">{{ searchQuery ? t('details.empty.noMatch') : t('details.empty.noRecords') }}</p>
        <p class="empty-hint">{{ searchQuery ? t('details.empty.tryOtherKeywords') : t('details.empty.addFirstRecord') }}</p>
      </div>
    </div>

  </div>
</template>

<style scoped>
.details-page {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

/* 筛选栏（对齐洞察页） */
.filter-bar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
}

.type-filter {
  display: flex;
  gap: 2px;
  padding: 3px;
  background: var(--color-bg);
  border-radius: 12px;
  border: 1.5px solid var(--color-border);
}

.tf-tab {
  display: flex;
  align-items: center;
  gap: 5px;
  padding: 6px 14px;
  border-radius: 10px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: none;
  cursor: pointer;
  transition: all 0.15s;
  min-height: auto !important;
}

.tf-tab.active {
  background: var(--color-primary);
  color: white;
}

.tf-tab:hover:not(.active) {
  color: var(--color-primary);
}

.scope-nav {
  display: flex;
  align-items: center;
  gap: 6px;
}

.search-toggle {
  width: 30px;
  height: 30px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 6px;
  border: 1.5px solid var(--color-border);
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.search-toggle:hover,
.search-toggle.active {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

.fixed-toolbar {
  position: sticky;
  top: -24px;
  z-index: 10;
  background: var(--color-bg);
  margin: -24px -24px 16px -24px;
  padding: 12px 16px;
  border-bottom: 1.5px solid var(--color-border);
  display: flex;
  flex-direction: column;
  gap: 10px;
}

@media (max-width: 768px) {
  .fixed-toolbar {
    top: -16px;
    margin: -16px -16px 16px -16px;
    padding: 10px 12px;
  }
}

/* 搜索栏 */
.search-bar {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 6px 10px;
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
}

.search-icon {
  color: var(--color-text-tertiary);
  flex-shrink: 0;
}

.search-input {
  flex: 1;
  border: none;
  outline: none;
  background: transparent;
  font-size: 13px;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  min-height: auto !important;
}

.search-input::placeholder {
  color: var(--color-text-tertiary);
}

.search-clear {
  width: 20px;
  height: 20px;
  min-height: 20px !important;
  border-radius: 50%;
  border: none;
  background: var(--color-bg-warm);
  color: var(--color-text-tertiary);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.15s;
}

.search-clear:hover {
  background: var(--color-error-bg);
  color: var(--color-error);
}

.search-enter-active,
.search-leave-active {
  transition: all 0.2s ease;
}

.search-enter-from,
.search-leave-to {
  opacity: 0;
  max-height: 0;
  padding-top: 0;
  padding-bottom: 0;
  margin-bottom: 0;
}

.search-enter-to,
.search-leave-from {
  opacity: 1;
  max-height: 50px;
}

.scroll-container {
  flex: 1;
  overflow-y: auto;
  padding: 0 0 24px 0;
}

.record-group {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin-bottom: 20px;
}

.group-date {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
  font-weight: 700;
  color: var(--color-text-secondary);
  padding: 0 4px;
}

.empty-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 60px 20px;
  text-align: center;
}

.empty-icon-wrapper {
  margin-bottom: 16px;
  animation: float 3s ease-in-out infinite;
}

.empty-icon {
  color: var(--color-text-tertiary);
}

@keyframes float {
  0%, 100% { transform: translateY(0); }
  50% { transform: translateY(-10px); }
}

.empty-text {
  font-size: 18px;
  font-weight: 700;
  color: var(--color-text);
  margin: 0 0 8px 0;
}

.empty-hint {
  font-size: 14px;
  color: var(--color-text-tertiary);
  margin: 0;
}

/* 无限滚动 */
.infinite-sentinel {
  display: flex;
  justify-content: center;
  padding: 16px 0;
}

.loading-indicator {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
  color: var(--color-text-tertiary);
  font-family: var(--font-handwrite);
}

.loading-spinner {
  width: 16px;
  height: 16px;
  border: 2px solid var(--color-border);
  border-top-color: var(--color-primary);
  border-radius: 50%;
  animation: spin 0.8s linear infinite;
}

@keyframes spin {
  to { transform: rotate(360deg); }
}

.no-more {
  text-align: center;
  padding: 16px 0;
  font-size: 12px;
  color: var(--color-text-tertiary);
  font-family: var(--font-handwrite);
}

/* 系统日志开关 */
.log-toggle-row {
  display: flex;
  justify-content: flex-end;
}
.log-toggle-btn {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 4px 10px;
  border-radius: var(--sketch-radius-sm);
  border: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text-tertiary);
  font-size: 11px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.15s;
  font-family: var(--font-handwrite);
}
.log-toggle-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

/* 待办任务区域 */
.pending-tasks-section {
  margin: 0 0 16px 0;
  padding: 12px 16px;
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
}
.section-header {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
  font-weight: 700;
  color: var(--color-text);
  margin-bottom: 10px;
}
.task-count {
  background: var(--color-primary);
  color: white;
  font-size: 11px;
  font-weight: 700;
  padding: 1px 6px;
  border-radius: 10px;
  margin-left: auto;
}
.task-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.task-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  padding: 10px 12px;
  background: var(--color-bg);
  border-radius: var(--sketch-radius-sm);
  border: 1px solid var(--color-border);
  transition: background var(--duration-fast, 0.2s);
}
.task-item:hover {
  background: var(--color-primary-bg);
}
.task-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}
.task-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.task-meta {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 12px;
  color: var(--color-text-tertiary);
}
.task-meta .overdue { color: var(--color-error); font-weight: 600; }
.task-meta .today { color: var(--color-primary); font-weight: 600; }
.checkin-btn {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 6px 14px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-primary);
  background: var(--color-primary);
  color: white;
  font-size: 12px;
  font-weight: 700;
  cursor: pointer;
  transition: all 0.15s;
  white-space: nowrap;
  font-family: var(--font-handwrite);
  min-height: auto !important;
}
.checkin-btn:hover {
  opacity: 0.9;
  transform: translateY(-1px);
}
.checkin-btn.overdue {
  background: var(--color-error);
  border-color: var(--color-error);
}
</style>
