<script setup lang="ts">
import { ref, computed } from 'vue'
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

// 时间范围（参考 BeeCount 月/年/全部）
const timeScope = ref<'month' | 'year' | 'all'>('month')
const currentYear = ref(new Date().getFullYear())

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

// 月份标签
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

// 日期范围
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

// 筛选数据
function filterByRange<T extends { date: string }>(records: T[]): T[] {
  return records.filter(r => {
    const d = new Date(r.date)
    return d >= dateRange.value.start && d < dateRange.value.end
  })
}

const filteredWeights = computed(() => filterByRange(weightStore.sortedRecords.value))
const filteredExpenses = computed(() => filterByRange(expensesStore.sortedRecords.value))
const filteredEvents = computed(() => filterByRange(eventsStore.sortedRecords.value))

// InsightsHero 数据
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
  const trend = computedExpenseTrend.value
  return { current: total, previous: prevTotal, total, trend }
})

// HabitStats 数据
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

// 月度趋势数据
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

// 花费趋势数据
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

// 分类排行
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

// 事件排行
const eventRanking = computed(() => {
  const map: Record<string, number> = {}
  filteredEvents.value.forEach(r => {
    const label = EVENT_TYPES.find(t => t.value === r.record_type)?.label || r.record_type
    map[label] = (map[label] || 0) + 1
  })
  return Object.entries(map).map(([name, count]) => ({ name, count }))
})

// 年度热力图数据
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
</script>

<template>
  <div class="insights-page">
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

    <!-- 核心指标 + sparkline -->
    <InsightsHero
      :weight="heroWeight"
      :expense="heroExpense"
      :event-count="filteredEvents.length"
    />

    <!-- 习惯统计 -->
    <HabitStats
      :weight-change-rate="habitWeightChange"
      :daily-avg-expense="habitDailyExpense"
      :records-per-day="habitRecordsPerDay"
      :total-days="Math.max(1, (dateRange.end.getTime() - dateRange.start.getTime()) / (1000 * 60 * 60 * 24))"
    />

    <!-- 分类排行 + 花费趋势 -->
    <div class="analytics-grid">
      <CategoryRanking
        :categories="categoryRanking"
        title="花费分类"
      />
      <MonthlyTrend :data="monthlyTrendData" />
    </div>

    <!-- 年度热力图 -->
    <YearHeatmap :data="yearHeatmapData" :year="currentYear" />

    <!-- 排行榜 -->
    <TopRankings :expense-ranks="categoryRanking" :event-ranks="eventRanking" />
  </div>
</template>

<style scoped>
.insights-page {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

/* 胶囊导航（参考 BeeCount capsule switcher） */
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

/* 分析网格 */
.analytics-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 10px;
}

@media (max-width: 768px) {
  .analytics-grid {
    grid-template-columns: 1fr;
  }
}
</style>
