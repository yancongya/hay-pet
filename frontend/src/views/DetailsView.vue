<script setup lang="ts">
import { ref, computed, watch, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRoute, useRouter } from 'vue-router'
import { weightLabel } from '@/utils/weightUnits'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { usePetStore } from '@/stores/pet'
import { useSettingsStore } from '@/stores/settings'
import { type Component } from 'vue'
import {
  Scale,
  DollarSign,
  ClipboardList,
  Calendar,
  PawPrint,
  Search,
  X,
  CalendarCheck,
  Clock,
  Eye,
  EyeOff,
} from 'lucide-vue-next'
import RecordList from '@/components/common/RecordList.vue'
import RecordRow from '@/components/common/RecordRow.vue'
import TimeScopeSelector from '@/components/common/TimeScopeSelector.vue'
import EmptyState from '@/components/common/EmptyState.vue'
import { useRecordForm } from '@/composables/useRecordForm'
import { useInfiniteScroll } from '@/composables/useInfiniteScroll'
import { usePetConfig } from '@/composables/usePetConfig'
import { useUserTags } from '@/composables/useUserTags'
import { GENERAL_EVENT_TYPES, PARROT_EVENT_TYPES } from '@/config/parrot-categories'
import { findTaxonomyItem } from '@/utils/taxonomyLookup'
import { Modal, message, Tooltip } from 'ant-design-vue'

const { t, locale } = useI18n()
const settingsStore = useSettingsStore()
const route = useRoute()
const router = useRouter()
const petStore = usePetStore()
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()
const { config: petConfig, loadPetConfig, getExpenseCategoryLabel, getEventTypeLabel } = usePetConfig()
const eventUserTags = useUserTags('event')
void eventUserTags.load()

// RecordForm 全局状态
const { openEdit } = useRecordForm()

// 类型筛选 - 从路由 query 初始化
const initialType = route.query.type
const selectedType = ref<string | null>(
  initialType === 'weight' || initialType === 'expense' || initialType === 'event' ? initialType : null,
)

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

// 系统日志开关（持久化到 settingsStore）
const showSystemLogs = computed({
  get: () => settingsStore.showSystemLogs,
  set: (val: boolean) => settingsStore.setShowSystemLogs(val),
})

// 时间范围选择器
const timeScope = ref<'month' | 'quarter' | 'year' | 'all'>('month')
const currentYear = ref(new Date().getFullYear())
const currentMonth = ref(new Date().getMonth() + 1)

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

// 是否已根据数据修正过月份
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
    const latest = findLatestMonthWithData()
    currentYear.value = latest.getFullYear()
    currentMonth.value = latest.getMonth() + 1
  }
}

function toggleType(type: string) {
  selectedType.value = selectedType.value === type ? null : type
}

const reportButtonTitle = computed(() => {
  const titleMap: Record<string, string> = {
    weight: 'details.report.weight',
    expense: 'details.report.expense',
    event: 'details.report.event',
  }
  const titleKey = selectedType.value && titleMap[selectedType.value]
  return titleKey ? t(titleKey) : t('details.report.selectType', {
    weight: t('details.stats.weight'),
    expense: t('details.stats.expenses'),
    event: t('details.stats.events'),
  })
})

function openSelectedReport() {
  if (!selectedType.value) return
  router.push({
    name: 'ReportDetail',
    params: { type: selectedType.value },
    query: {
      scope: timeScope.value,
      year: String(currentYear.value),
      month: String(currentMonth.value),
    },
  })
}

// 计算当前时间范围
const currentMonthRange = computed(() => {
  if (timeScope.value === 'all') {
    return { start: new Date(2020, 0, 1), end: new Date() }
  }
  if (timeScope.value === 'year') {
    return { start: new Date(currentYear.value, 0, 1), end: new Date(currentYear.value + 1, 0, 1) }
  }
  if (timeScope.value === 'quarter') {
    const q = Math.ceil(currentMonth.value / 3)
    const startMonth = (q - 1) * 3
    return { start: new Date(currentYear.value, startMonth, 1), end: new Date(currentYear.value, startMonth + 3, 1) }
  }
  // month
  return { start: new Date(currentYear.value, currentMonth.value - 1, 1), end: new Date(currentYear.value, currentMonth.value, 1) }
})

// 初始化：当月没数据就跳到最近有数据的月份
onMounted(() => {
  void loadPetConfig()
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
  titleColor?: string
  raw: any
  images?: string[]
}

// 获取分类/类型标签
function getCategoryLabel(category: string): string {
  return getExpenseCategoryLabel(category)
}

function getEventLabel(type: string): string {
  // Keep configured labels (including aliases and disabled items) authoritative.
  if (petConfig.value?.record_categories?.event?.length) {
    const configured = findTaxonomyItem(petConfig.value, 'event', type)
    if (configured) return configured.label
  }

  const key = type.trim()
  if (key === 'checkin') return t('details.record.checkin')
  const fallback = [...PARROT_EVENT_TYPES, ...GENERAL_EVENT_TYPES].find(item => item.value === key)
  return fallback ? t(fallback.labelKey) : getEventTypeLabel(type)
}

const allRecords = computed<UnifiedRecord[]>(() => {
  const records: UnifiedRecord[] = []

  // 体重记录
  weightStore.sortedRecords.value.forEach(w => {
    const displayWeight = weightLabel(w.weight, settingsStore.weightUnit)
    records.push({
      id: w.id,
      type: 'weight',
      date: w.date,
      title: `${t('details.record.weightPrefix')} ${displayWeight}`,
      subtitle: w.notes || '',
      value: displayWeight,
      icon: Scale,
      iconColor: '#10b981',
      titleColor: '#10b981',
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
      iconColor: '#f59e0b',
      titleColor: '#f59e0b',
      raw: e,
      images: e.images || [],
    })
  })

  // 事件记录
  eventsStore.sortedRecords.value.forEach(e => {
    if (e.event_category === 'checkin_task') return
    if (e.event_category === 'system' && !showSystemLogs.value) return
    const isCheckin = e.event_category === 'checkin_record'
    records.push({
      id: e.id,
      type: 'event',
      date: e.date,
      title: e.description,
      subtitle: [isCheckin ? t('details.record.checkin') : getEventLabel(e.record_type), ...(e.tag_ids || []).map(id => eventUserTags.resolve(id).label)].filter(Boolean).join(' · '),
      value: '',
      icon: ClipboardList,
      iconColor: isCheckin ? '#ef4444' : '#06b6d4',
      titleColor: isCheckin ? '#ef4444' : '#06b6d4',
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
    const dateKey = record.date.slice(0, 10)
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
    <!-- 无宠物时显示空状态 -->
    <template v-if="!petStore.hasPets">
      <EmptyState
        :icon="PawPrint"
        :text="t('common.empty.noPet')"
        :description="t('common.empty.noPetDesc')"
        :action-text="t('common.empty.addPet')"
        action-path="/settings"
      />
    </template>

    <template v-else>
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
      <Tooltip
        :title="reportButtonTitle"
        :trigger="selectedType ? ['hover', 'focus'] : ['hover', 'focus', 'click']"
      >
        <button
          v-if="selectedType"
          type="button"
          class="report-entry-btn active"
          :aria-label="reportButtonTitle"
          @click="openSelectedReport"
        >
          <ClipboardList :size="16" />
        </button>
        <span v-else class="report-entry-trigger" tabindex="0" role="group" :aria-label="reportButtonTitle">
          <button type="button" class="report-entry-btn disabled" :aria-label="reportButtonTitle" disabled>
            <ClipboardList :size="16" />
          </button>
        </span>
      </Tooltip>
      <div class="scope-nav">
        <TimeScopeSelector
          :scope="timeScope"
          :year="currentYear"
          :month="currentMonth"
          @update:scope="timeScope = $event"
          @update:year="currentYear = $event"
          @update:month="currentMonth = $event"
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

    <!-- 系统日志开关 -->
    <div class="log-toggle-row">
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
            :title-color="record.titleColor"
            :images="record.images"
            @edit="openEdit(record.type === 'weight' ? weightStore.getById(record.id) ?? record.raw : record.raw, record.type)"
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

    </template>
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
  justify-content: flex-start;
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

.report-entry-trigger {
  display: inline-flex;
  flex-shrink: 0;
  border-radius: 10px;
}

.report-entry-trigger[tabindex="0"] {
  cursor: not-allowed;
}

.report-entry-trigger:focus-visible,
.report-entry-btn:focus-visible {
  outline: 2px solid var(--color-text-secondary);
  outline-offset: 3px;
}

.report-entry-btn {
  width: 36px;
  height: 36px;
  min-height: auto !important;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  border-radius: 10px;
  border: 2px solid var(--color-primary);
  background: var(--color-primary-bg);
  color: var(--color-primary);
  box-shadow: var(--sketch-shadow);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  padding: 0;
}

.report-entry-btn:hover {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow-lg);
  background: var(--color-primary);
  color: var(--color-bg-elevated);
}

.report-entry-btn.disabled {
  border-color: var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text-tertiary);
  box-shadow: none;
  cursor: not-allowed;
  opacity: 0.65;
  pointer-events: none;
}

.report-entry-btn.disabled:hover {
  transform: none;
  box-shadow: none;
  background: var(--color-bg-elevated);
  color: var(--color-text-tertiary);
}

.report-entry-btn:active {
  transform: scale(0.97);
}

.scope-nav {
  display: flex;
  align-items: center;
  gap: 6px;
  margin-left: auto;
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
  color: var(--color-text-secondary);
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

.record-group :deep(.record-subtitle),
.record-group :deep(.image-more) {
  color: var(--color-text-secondary);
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
  color: var(--color-text-secondary);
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
  color: var(--color-text-secondary);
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
  color: var(--color-text-secondary);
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
  color: var(--color-text-secondary);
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
  color: var(--color-text-secondary);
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
