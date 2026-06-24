<script setup lang="ts">
import { ref, computed } from 'vue'
import { TrendingUp, TrendingDown, Scale, DollarSign, ClipboardList, Filter } from 'lucide-vue-next'
import { usePetStore } from '@/stores/pet'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { EXPENSE_CATEGORIES, EVENT_TYPES } from '@/mock/data'
import InsightsHero from '@/components/insights/InsightsHero.vue'
import HabitStats from '@/components/insights/HabitStats.vue'
import CategoryRanking from '@/components/insights/CategoryRanking.vue'
import YearHeatmap from '@/components/insights/YearHeatmap.vue'
import MonthlyTrend from '@/components/insights/MonthlyTrend.vue'
import TopRankings from '@/components/insights/TopRankings.vue'

const petStore = usePetStore()
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()

const selectedType = ref<'all' | 'weight' | 'expense' | 'event'>('all')
const timeScope = ref<'month' | 'year' | 'all'>('month')
const currentYear = ref(new Date().getFullYear())

const typeTabs = [
  { key: 'all' as const, label: '全部', icon: Filter },
  { key: 'weight' as const, label: '体重', icon: Scale },
  { key: 'expense' as const, label: '花费', icon: DollarSign },
  { key: 'event' as const, label: '事件', icon: ClipboardList },
]

function prevPeriod() {
  if (timeScope.value === 'month') {
    const d = new Date(currentYear.value, new Date().getMonth() - 1, 1)
    currentYear.value = d.getFullYear()
  } else {
    currentYear.value--
  }
}

function nextPeriod() {
  if (timeScope.value === 'month') {
    const d = new Date(currentYear.value, new Date().getMonth() + 1, 1)
    currentYear.value = d.getFullYear()
  } else {
    currentYear.value++
  }
}

function goToCurrent() {
  currentYear.value = new Date().getFullYear()
}

const periodLabel = computed(() => {
  const now = new Date()
  if (timeScope.value === 'month') {
    return `${now.getFullYear()}年${now.getMonth() + 1}月`
  }
  if (timeScope.value === 'year') {
    return `${currentYear.value} 年`
  }
  return '全部'
})

const dateRange = computed(() => {
  const now = new Date()
  if (timeScope.value === 'month') {
    const start = new Date(now.getFullYear(), now.getMonth(), 1)
    const end = new Date(now.getFullYear(), now.getMonth() + 1, 1)
    return { start, end }
  }
  if (timeScope.value === 'year') {
    const start = new Date(currentYear.value, 0, 1)
    const end = new Date(currentYear.value + 1, 0, 1)
    return { start, end }
  }
  return { start: new Date(2020, 0, 1), end: now }
})

function filterByRange<T extends { date: string }>(records: T[]): T[] {
  return records.filter(r => {
    const d = new Date(r.date)
    return d >= dateRange.value.start && d < dateRange.value.end
  })
}

const filteredWeights = computed(() => filterByRange(weightStore.sortedRecords.value))
const filteredExpenses = computed(() => filterByRange(expensesStore.sortedRecords.value))
const filteredEvents = computed(() => filterByRange(eventsStore.sortedRecords.value))

// === InsightsHero data ===
const heroWeight = computed(() => {
  const records = weightStore.sortedRecords.value
  const current = filteredWeights.value.length > 0 ? filteredWeights.value[0].weight : 0
  const prev = records.length > 1 ? records[1].weight : current
  const trend = filteredWeights.value
    .slice()
    .reverse()
    .map(r => ({ date: r.date.slice(5, 10), value: r.weight }))
  return { current, previous: prev, trend }
})

const heroExpense = computed(() => {
  const total = filteredExpenses.value.reduce((sum, e) => sum + e.amount, 0)
  const prevTotal = expensesStore.sortedRecords.value
    .filter(r => {
      const d = new Date(r.date)
      return d >= new Date(dateRange.value.start.getFullYear(), dateRange.value.start.getMonth() - 1, 1) &&
             d < dateRange.value.start
    })
    .reduce((sum, e) => sum + e.amount, 0)
  const days = Math.max(1, (dateRange.value.end.getTime() - dateRange.value.start.getTime()) / (1000 * 60 * 60 * 24))
  const dailyAvg = total / days
  const trend = computedExpenseTrend.value
  return { current: total, previous: prevTotal, total, dailyAvg, trend }
})

const monthlyEventCount = computed(() => {
  const now = new Date()
  return eventsStore.sortedRecords.value.filter(r => {
    const d = new Date(r.date)
    return d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth()
  }).length
})

// === HabitStats data ===
const habitWeightChange = computed(() => {
  const records = filteredWeights.value
  if (records.length < 2) return 0
  return +(records[0].weight - records[records.length - 1].weight).toFixed(1)
})

const habitDailyExpense = computed(() => {
  const total = filteredExpenses.value.reduce((sum, e) => sum + e.amount, 0)
  const days = Math.max(dateRange.value.end.getTime() - dateRange.value.start.getTime()) / (1000 * 60 * 60 * 24)
  return days > 0 ? total / days : 0
})

const habitRecordsPerDay = computed(() => {
  const total = filteredWeights.value.length + filteredExpenses.value.length + filteredEvents.value.length
  const days = Math.max(1, (dateRange.value.end.getTime() - dateRange.value.start.getTime()) / (1000 * 60 * 60 * 24))
  return total / days
})

// === 体重统计 ===
const weightStats = computed(() => {
  const records = filteredWeights.value
  if (records.length === 0) return { latest: 0, max: 0, min: 0, avg: 0 }
  const weights = records.map(r => r.weight)
  const latest = records[0].weight
  const max = Math.max(...weights)
  const min = Math.min(...weights)
  const avg = +(weights.reduce((a, b) => a + b, 0) / weights.length).toFixed(1)
  return { latest, max, min, avg }
})

// === 月度趋势数据 ===
const monthlyTrendData = computed(() => {
  const monthMap: Record<string, { weight: number; expense: number; events: number; weightSum: number; weightCount: number }> = {}

  weightStore.sortedRecords.value.forEach(r => {
    const key = r.date.slice(0, 7)
    if (!monthMap[key]) monthMap[key] = { weight: 0, expense: 0, events: 0, weightSum: 0, weightCount: 0 }
    monthMap[key].weightSum += r.weight
    monthMap[key].weightCount++
  })

  expensesStore.sortedRecords.value.forEach(r => {
    const key = r.date.slice(0, 7)
    if (!monthMap[key]) monthMap[key] = { weight: 0, expense: 0, events: 0, weightSum: 0, weightCount: 0 }
    monthMap[key].expense += r.amount
  })

  eventsStore.sortedRecords.value.forEach(r => {
    const key = r.date.slice(0, 7)
    if (!monthMap[key]) monthMap[key] = { weight: 0, expense: 0, events: 0, weightSum: 0, weightCount: 0 }
    monthMap[key].events++
  })

  return Object.entries(monthMap)
    .sort(([a], [b]) => a.localeCompare(b))
    .slice(-12)
    .map(([month, data]) => ({
      month: month.slice(5),
      weight: data.weightCount > 0 ? +(data.weightSum / data.weightCount).toFixed(1) : 0,
      expense: data.expense,
      events: data.events,
    }))
})

// === 花费趋势 ===
const computedExpenseTrend = computed(() => {
  const dateMap: Record<string, number> = {}
  filteredExpenses.value.forEach(r => {
    const key = r.date.slice(5, 10)
    dateMap[key] = (dateMap[key] || 0) + r.amount
  })
  return Object.entries(dateMap)
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([date, value]) => ({ date, value }))
})

// === 分类排行 ===
const categoryRanking = computed(() => {
  const map: Record<string, { amount: number; count: number }> = {}
  filteredExpenses.value.forEach(r => {
    const label = EXPENSE_CATEGORIES.find(c => c.value === r.category)?.label || r.category
    if (!map[label]) map[label] = { amount: 0, count: 0 }
    map[label].amount += r.amount
    map[label].count++
  })
  const colors = ['#8b5cf6', '#3b82f6', '#10b981', '#f59e0b', '#ef4444', '#ec4899']
  return Object.entries(map)
    .map(([name, data], i) => ({ name, ...data, color: colors[i % colors.length] }))
})

// === 事件排行 ===
const eventRanking = computed(() => {
  const map: Record<string, number> = {}
  filteredEvents.value.forEach(r => {
    const label = EVENT_TYPES.find(t => t.value === r.record_type)?.label || r.record_type
    map[label] = (map[label] || 0) + 1
  })
  return Object.entries(map).map(([name, count]) => ({ name, count }))
})

// === 年度热力图 ===
const yearHeatmapData = computed(() => {
  const map: Record<string, number> = {}
  const allRecords = [
    ...weightStore.sortedRecords.value,
    ...expensesStore.sortedRecords.value,
    ...eventsStore.sortedRecords.value,
  ]
  allRecords.forEach(r => {
    const key = r.date.slice(0, 7)
    map[key] = (map[key] || 0) + 1
  })
  return map
})

const showHabitStats = computed(() => {
  if (selectedType.value === 'all') return true
  if (selectedType.value === 'expense') return true
  return false
})

const showAnalyticsPair1 = computed(() => {
  if (selectedType.value === 'expense') return true
  if (selectedType.value === 'all') return true
  return false
})

const showAnalyticsPair2 = computed(() => {
  if (selectedType.value === 'expense') return true
  if (selectedType.value === 'all') return true
  return false
})

const showHeatmap = computed(() => {
  if (selectedType.value === 'all') return true
  if (selectedType.value === 'expense') return true
  return false
})

const showRankings = computed(() => {
  if (selectedType.value === 'all') return true
  if (selectedType.value === 'expense' || selectedType.value === 'event') return true
  return false
})

const showMonthlyTrend = computed(() => {
  if (selectedType.value === 'all') return true
  if (selectedType.value === 'expense') return true
  if (selectedType.value === 'event') return true
  return false
})
</script>

<template>
  <div class="insights-page">
    <!-- 类型筛选（BeeCount ScopeSwitcher 风格） -->
    <div class="type-filter">
      <button
        v-for="tab in typeTabs"
        :key="tab.key"
        type="button"
        class="type-tab"
        :class="{ active: selectedType === tab.key }"
        @click="selectedType = tab.key"
      >
        <component :is="tab.icon" :size="14" :stroke-width="2" />
        <span>{{ tab.label }}</span>
      </button>
    </div>

    <!-- 时间范围切换（BeeCount 胶囊风格） -->
    <div class="scope-navigator">
      <button type="button" class="scope-arrow" @click="prevPeriod">
        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5"><path d="M15 18l-6-6 6-6"/></svg>
      </button>
      <span class="scope-label">{{ periodLabel }}</span>
      <button type="button" class="scope-arrow" @click="nextPeriod">
        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5"><path d="M9 18l6-6-6-6"/></svg>
      </button>
      <div class="scope-tabs">
        <button
          type="button"
          class="scope-tab"
          :class="{ active: timeScope === 'month' }"
          @click="timeScope = 'month'"
        >月</button>
        <button
          type="button"
          class="scope-tab"
          :class="{ active: timeScope === 'year' }"
          @click="timeScope = 'year'"
        >年</button>
        <button
          type="button"
          class="scope-tab"
          :class="{ active: timeScope === 'all' }"
          @click="timeScope = 'all'; goToCurrent()"
        >全部</button>
      </div>
    </div>

    <!-- ==================== 体重视图 ==================== -->
    <template v-if="selectedType === 'weight'">
      <InsightsHero
        :weight="heroWeight"
        :expense="{ current: 0, previous: 0, total: 0, dailyAvg: 0, trend: [] }"
        :event-count="0"
        view-mode="weight"
      />

      <div class="weight-stats-row">
        <div class="weight-stat-card">
          <span class="weight-stat-label">最新体重</span>
          <span class="weight-stat-value">{{ weightStats.latest }} kg</span>
        </div>
        <div class="weight-stat-card">
          <span class="weight-stat-label">最高体重</span>
          <span class="weight-stat-value">{{ weightStats.max }} kg</span>
        </div>
        <div class="weight-stat-card">
          <span class="weight-stat-label">最低体重</span>
          <span class="weight-stat-value">{{ weightStats.min }} kg</span>
        </div>
        <div class="weight-stat-card">
          <span class="weight-stat-label">平均体重</span>
          <span class="weight-stat-value">{{ weightStats.avg }} kg</span>
        </div>
      </div>

      <div class="section-divider">
        <span class="divider-line"></span>
        <span class="divider-label">趋势</span>
        <span class="divider-line"></span>
      </div>

      <MonthlyTrend :data="monthlyTrendData" />
    </template>

    <!-- ==================== 花费视图（BeeCount 完整布局） ==================== -->
    <template v-if="selectedType === 'expense'">
      <InsightsHero
        :weight="{ current: 0, previous: 0, trend: [] }"
        :expense="heroExpense"
        :event-count="0"
        view-mode="expense"
      />

      <HabitStats
        :weight-change-rate="0"
        :daily-avg-expense="habitDailyExpense"
        :records-per-day="filteredExpenses.length / Math.max(1, (dateRange.end.getTime() - dateRange.start.getTime()) / (1000 * 60 * 60 * 24))"
        :total-days="Math.max(1, (dateRange.end.getTime() - dateRange.start.getTime()) / (1000 * 60 * 60 * 24))"
      />

      <div class="section-divider">
        <span class="divider-line"></span>
        <span class="divider-label">分析</span>
        <span class="divider-line"></span>
      </div>

      <!-- Row 1: 分类饼图 + 年度热力图 -->
      <div class="analytics-pair">
        <CategoryRanking
          :categories="categoryRanking"
          title="花费分类"
        />
        <YearHeatmap :data="yearHeatmapData" :year="currentYear" />
      </div>

      <!-- Row 2: 月度趋势 + 分类排行 -->
      <div class="analytics-pair-wide">
        <MonthlyTrend :data="monthlyTrendData" />
        <TopRankings :expense-ranks="categoryRanking" :event-ranks="[]" />
      </div>
    </template>

    <!-- ==================== 事件视图（比例分布） ==================== -->
    <template v-if="selectedType === 'event'">
      <InsightsHero
        :weight="{ current: 0, previous: 0, trend: [] }"
        :expense="{ current: 0, previous: 0, total: 0, dailyAvg: 0, trend: [] }"
        :event-count="filteredEvents.length"
        :monthly-event-count="monthlyEventCount"
        view-mode="event"
      />

      <div class="section-divider">
        <span class="divider-line"></span>
        <span class="divider-label">分析</span>
        <span class="divider-line"></span>
      </div>

      <!-- 事件类型分布饼图 -->
      <div class="event-distribution">
        <div class="distribution-header">
          <span class="distribution-title">事件类型分布</span>
          <span class="distribution-total">共 {{ filteredEvents.length }} 次</span>
        </div>
        <div v-if="eventRanking.length === 0" class="empty-hint">暂无事件数据</div>
        <div v-else class="distribution-list">
          <div
            v-for="(item, index) in eventRanking"
            :key="item.name"
            class="distribution-item"
          >
            <div class="distribution-rank" :style="{ color: index < 3 ? '#3b82f6' : 'var(--color-text-tertiary)' }">
              {{ index + 1 }}
            </div>
            <div class="distribution-info">
              <div class="distribution-name-row">
                <span class="distribution-name">{{ item.name }}</span>
                <span class="distribution-count">{{ item.count }} 次</span>
              </div>
              <div class="distribution-bar">
                <div
                  class="distribution-bar-fill"
                  :style="{
                    width: (filteredEvents.length > 0 ? (item.count / filteredEvents.length * 100) : 0) + '%',
                    background: EVENT_TYPES.find(t => t.label === item.name)?.color || '#3b82f6',
                  }"
                />
              </div>
              <div class="distribution-meta">
                <span>{{ filteredEvents.length > 0 ? (item.count / filteredEvents.length * 100).toFixed(1) : 0 }}%</span>
              </div>
            </div>
          </div>
        </div>
      </div>

      <!-- 月度事件数量柱状图 -->
      <MonthlyTrend :data="monthlyTrendData" />

      <!-- 事件类型排行 -->
      <TopRankings :expense-ranks="[]" :event-ranks="eventRanking" />
    </template>

    <!-- ==================== 全部视图 ==================== -->
    <template v-if="selectedType === 'all'">
      <InsightsHero
        :weight="heroWeight"
        :expense="heroExpense"
        :event-count="filteredEvents.length"
        view-mode="all"
      />

      <HabitStats
        :weight-change-rate="habitWeightChange"
        :daily-avg-expense="habitDailyExpense"
        :records-per-day="habitRecordsPerDay"
        :total-days="Math.max(1, (dateRange.end.getTime() - dateRange.start.getTime()) / (1000 * 60 * 60 * 24))"
      />

      <div class="section-divider">
        <span class="divider-line"></span>
        <span class="divider-label">分析</span>
        <span class="divider-line"></span>
      </div>

      <div class="analytics-pair">
        <CategoryRanking
          :categories="categoryRanking"
          title="花费分类"
        />
        <YearHeatmap :data="yearHeatmapData" :year="currentYear" />
      </div>

      <div class="analytics-pair-wide">
        <MonthlyTrend :data="monthlyTrendData" />
        <TopRankings :expense-ranks="categoryRanking" :event-ranks="eventRanking" />
      </div>
    </template>
  </div>
</template>

<style scoped>
.insights-page {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

/* === 类型筛选（BeeCount ScopeSwitcher） === */
.type-filter {
  display: flex;
  gap: 4px;
  padding: 3px;
  background: var(--color-bg-warm);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  width: fit-content;
  align-self: center;
}

.type-tab {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 5px 14px;
  border-radius: 8px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: none;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  font-family: var(--font-handwrite);
}

.type-tab.active {
  background: var(--color-primary);
  color: white;
  box-shadow: 0 1px 4px rgba(255, 140, 66, 0.3);
}

.type-tab:hover:not(.active) {
  color: var(--color-primary);
}

/* === 胶囊导航 === */
.scope-navigator {
  display: flex;
  align-items: center;
  gap: 8px;
  justify-content: center;
}

.scope-arrow {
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

.scope-arrow:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.scope-label {
  font-size: 15px;
  font-weight: 700;
  color: var(--color-text);
  min-width: 80px;
  text-align: center;
  font-family: var(--font-handwrite);
}

.scope-tabs {
  display: flex;
  gap: 2px;
  padding: 3px;
  background: var(--color-bg-warm);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
}

.scope-tab {
  padding: 4px 12px;
  border-radius: 8px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: none;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  font-family: var(--font-handwrite);
}

.scope-tab.active {
  background: var(--color-primary);
  color: white;
  box-shadow: 0 1px 4px rgba(255, 140, 66, 0.3);
}

.scope-tab:hover:not(.active) {
  color: var(--color-primary);
}

/* === 体重视图统计行 === */
.weight-stats-row {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 10px;
}

@media (max-width: 768px) {
  .weight-stats-row {
    grid-template-columns: repeat(2, 1fr);
  }
}

.weight-stat-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  padding: 12px;
  display: flex;
  flex-direction: column;
  gap: 4px;
  text-align: center;
}

.weight-stat-label {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

.weight-stat-value {
  font-size: 18px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  line-height: 1.1;
}

@media (max-width: 768px) {
  .weight-stat-value {
    font-size: 16px;
  }
}

/* === Section Divider（BeeCount 风格） === */
.section-divider {
  display: flex;
  align-items: center;
  gap: 8px;
  padding-top: 8px;
}

.divider-line {
  flex: 1;
  height: 1px;
  background: var(--color-border);
}

.divider-label {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-secondary);
  text-transform: uppercase;
  letter-spacing: 0.1em;
}

/* === 分析网格（BeeCount grid patterns） === */
.analytics-pair {
  display: grid;
  gap: 12px;
}

@media (min-width: 1200px) {
  .analytics-pair {
    grid-template-columns: 1fr 1fr;
  }
}

.analytics-pair-wide {
  display: grid;
  gap: 12px;
}

@media (min-width: 1200px) {
  .analytics-pair-wide {
    grid-template-columns: 1.1fr 1fr;
  }
}

/* === 事件分布 === */
.event-distribution {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  padding: 14px;
}

.distribution-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 12px;
}

.distribution-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.distribution-total {
  font-size: 12px;
  color: var(--color-text-tertiary);
  font-family: var(--font-handwrite);
}

.empty-hint {
  font-size: 13px;
  color: var(--color-text-tertiary);
  text-align: center;
  padding: 20px 0;
}

.distribution-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.distribution-item {
  display: flex;
  align-items: flex-start;
  gap: 10px;
}

.distribution-rank {
  width: 20px;
  font-size: 13px;
  font-weight: 800;
  text-align: center;
  flex-shrink: 0;
  padding-top: 2px;
  font-family: var(--font-handwrite);
}

.distribution-info {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.distribution-name-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.distribution-name {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
}

.distribution-count {
  font-size: 13px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.distribution-bar {
  height: 4px;
  background: var(--color-border);
  border-radius: 2px;
  overflow: hidden;
}

.distribution-bar-fill {
  height: 100%;
  border-radius: 2px;
  transition: width 0.6s var(--ease-bounce);
}

.distribution-meta {
  font-size: 11px;
  color: var(--color-text-tertiary);
}
</style>
