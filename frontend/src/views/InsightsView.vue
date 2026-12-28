<script setup lang="ts">
import { acquisitionExpense, acquisitionDate } from '@/utils/acquisitionExpense'
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { Scale, DollarSign, ClipboardList, TrendingUp, TrendingDown, CalendarCheck, Clock, CheckCircle, XCircle, Receipt, Tags, PawPrint, Share2 } from 'lucide-vue-next'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { usePetStore } from '@/stores/pet'
import { useSettingsStore } from '@/stores/settings'
import LineChart from '@/components/charts/LineChart.vue'
import PieChart from '@/components/charts/PieChart.vue'
import MonthlyTrend from '@/components/insights/MonthlyTrend.vue'
import HabitStats from '@/components/insights/HabitStats.vue'
import ExpenseTrend from '@/components/insights/ExpenseTrend.vue'
import ExpenseHeatmap from '@/components/insights/ExpenseHeatmap.vue'
import TopExpenses from '@/components/insights/TopExpenses.vue'
import ExpenseComparison from '@/components/insights/ExpenseComparison.vue'
import EventTypePie from '@/components/insights/EventTypePie.vue'
import EventTypeRanking from '@/components/insights/EventTypeRanking.vue'
import EventMonthlyTrend from '@/components/insights/EventMonthlyTrend.vue'
import EventHeatmap from '@/components/insights/EventHeatmap.vue'
import WeightTrendCard from '@/components/insights/WeightTrendCard.vue'
import WeightComparison from '@/components/insights/WeightComparison.vue'
import WeightSafetyRange from '@/components/insights/WeightSafetyRange.vue'
import WeightYearCurve from '@/components/insights/WeightYearCurve.vue'
import ExpenseTrendCard from '@/components/insights/ExpenseTrendCard.vue'
import EventTrendCard from '@/components/insights/EventTrendCard.vue'
import EmptyState from '@/components/common/EmptyState.vue'
import TimeScopeSelector from '@/components/common/TimeScopeSelector.vue'
import InsightReportPrintDialog from '@/components/share/InsightReportPrintDialog.vue'
import { usePetConfig } from '@/composables/usePetConfig'
import { getInsightReportLink } from '@/utils/share'
import { getMonthlyExpenseRange } from '@/utils/breedLookup'

const { t } = useI18n()
const router = useRouter()
const petStore = usePetStore()
const currentPet = computed(() => petStore.currentPet)
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()
const settingsStore = useSettingsStore()
const { loadPetConfig, getExpenseCategoryLabel, getEventTypeLabel } = usePetConfig()

onMounted(() => {
  void loadPetConfig()
})

// 体重单位转换
function convertWeight(weightInGrams: number, targetUnit: string): { value: number; unit: string } {
  switch (targetUnit) {
    case 'kg':
      return { value: weightInGrams / 1000, unit: 'kg' }
    case 'lb':
      return { value: weightInGrams / 453.592, unit: 'lb' }
    case 'g':
    default:
      return { value: weightInGrams, unit: 'g' }
  }
}

// 格式化体重显示
function formatWeight(weightInGrams: number): string {
  const converted = convertWeight(weightInGrams, settingsStore.weightUnit)
  if (converted.value < 1 && converted.unit === 'kg') {
    return `${(converted.value * 1000).toFixed(1)}g`
  }
  return `${converted.value.toFixed(1)}${converted.unit}`
}

// 获取体重单位标签
function getWeightUnit(): string {
  return settingsStore.weightUnit
}

// === 分享功能 ===
const showShareDialog = ref(false)
const shareLink = computed(() => {
  const petId = petStore.activePetId || ''
  const focus = `${currentYear.value}-${String(currentMonth.value).padStart(2, '0')}`
  return getInsightReportLink(petId, timeScope.value, focus)
})

const reportWeights = computed(() => filteredWeights.value.length > 0 ? filteredWeights.value : weightStore.sortedRecords.value)
const reportExpenses = computed(() => filteredExpenses.value)
const reportEvents = computed(() => filteredEvents.value.length > 0 ? filteredEvents.value : eventsStore.sortedRecords.value)
const reportUsedFallback = computed(() => {
  if (selectedType.value === 'weight') return filteredWeights.value.length === 0 && reportWeights.value.length > 0
  if (selectedType.value === 'expense') return filteredExpenses.value.length === 0 && reportExpenses.value.length > 0
  return filteredEvents.value.length === 0 && reportEvents.value.length > 0
})

const reportWeightStats = computed(() => {
  const records = reportWeights.value
  if (records.length === 0) return { latest: 0, max: 0, min: 0, avg: '0.0', change: '0.0' }
  const weights = records.map(r => r.weight)
  return {
    latest: weights[0],
    max: Math.max(...weights),
    min: Math.min(...weights),
    avg: (weights.reduce((a, b) => a + b, 0) / weights.length).toFixed(1),
    change: records.length >= 2 ? (records[0].weight - records[records.length - 1].weight).toFixed(1) : '0.0',
  }
})

const reportWeightTrend = computed(() => {
  return reportWeights.value.slice().reverse().map(r => ({ date: r.date.slice(5, 10), value: r.weight }))
})

const reportExpenseTotal = computed(() => reportExpenses.value.reduce((sum, e) => sum + e.amount, 0) + (periodAcquisition.value ?? 0))
const reportExpenseBenchmark = computed(() => {
  const breed = currentPet.value?.species
  if (!breed) return null
  return getMonthlyExpenseRange(breed)
})
const reportCategoryRanking = computed(() => {
  const map: Record<string, { amount: number; count: number }> = {}
  reportExpenses.value.forEach(r => {
    const label = getExpenseCategoryLabel(r.category)
    if (!map[label]) map[label] = { amount: 0, count: 0 }
    map[label].amount += r.amount
    map[label].count++
  })
  if (periodAcquisition.value !== null) {
    const label = t('profile.field.acquisitionPrice')
    if (!map[label]) map[label] = { amount: 0, count: 0 }
    map[label].amount += periodAcquisition.value
  }
  return Object.entries(map).map(([name, data]) => ({ name, ...data })).sort((a, b) => b.amount - a.amount)
})

const reportTopExpenses = computed(() => {
  return [...reportExpenses.value]
    .sort((a, b) => b.amount - a.amount)
    .slice(0, 6)
    .map(r => ({
      category: getExpenseCategoryLabel(r.category),
      amount: r.amount,
      date: r.date,
      description: r.description,
    }))
})

const reportEventRanking = computed(() => {
  const map: Record<string, number> = {}
  reportEvents.value.forEach(r => {
    const label = getEventTypeLabel(r.record_type)
    map[label] = (map[label] || 0) + 1
  })
  return Object.entries(map).map(([name, count]) => ({ name, count })).sort((a, b) => b.count - a.count)
})

const reportShareStats = computed(() => {
  if (selectedType.value === 'weight') {
    return [
      { label: t('insights.weight.latest'), value: formatWeight(reportWeightStats.value.latest) },
      { label: t('insights.weight.highest'), value: formatWeight(reportWeightStats.value.max) },
      { label: t('insights.weight.lowest'), value: formatWeight(reportWeightStats.value.min) },
      { label: t('insights.weight.average'), value: formatWeight(Number(reportWeightStats.value.avg)) },
    ]
  } else if (selectedType.value === 'expense') {
    return [
      { label: t('insights.expense.total'), value: `¥${reportExpenseTotal.value.toLocaleString()}` },
      { label: t('insights.expense.dailyAvg'), value: `¥${Math.round(reportExpenseTotal.value / Math.max(1, reportExpenses.value.length))}` },
      { label: t('insights.expense.transactionCount'), value: `${reportExpenses.value.length}` },
      { label: t('insights.expense.categoryCount'), value: `${reportCategoryRanking.value.length}` },
    ]
  } else {
    return [
      { label: t('insights.event.total'), value: `${reportEvents.value.length} ${t('common.unit.times')}` },
      { label: t('insights.event.typeCount'), value: `${reportEventRanking.value.length}` },
      { label: t('insights.event.topType'), value: reportEventRanking.value[0]?.name || '-' },
      { label: t('insights.event.frequency'), value: `${Math.max(0.1, reportEvents.value.length / 1).toFixed(1)}次/月` },
    ]
  }
})

// === Filters ===
const selectedType = ref<'weight' | 'expense' | 'event'>('weight')
const timeScope = ref<'month' | 'quarter' | 'year' | 'all'>('month')
function getLatestRecordMonth() {
  const dates = [
    ...weightStore.sortedRecords.value.map(r => r.date),
    ...expensesStore.sortedRecords.value.map(r => r.date),
    ...eventsStore.sortedRecords.value.map(r => r.date),
  ].filter(Boolean).sort((a, b) => b.localeCompare(a))
  const latest = dates[0]
  if (!latest) {
    const now = new Date()
    return { year: now.getFullYear(), month: now.getMonth() + 1 }
  }
  return {
    year: Number(latest.slice(0, 4)),
    month: Number(latest.slice(5, 7)),
  }
}

const initialRecordMonth = getLatestRecordMonth()
const currentYear = ref(initialRecordMonth.year)
const currentMonth = ref(initialRecordMonth.month)

const reportButtonTitle = computed(() => {
  const titleMap = {
    weight: '打开体重质检报告',
    expense: '打开口粮财务报告',
    event: '打开笔记事件画报',
  }
  return titleMap[selectedType.value]
})

const typeTabs = computed(() => [
  { key: 'weight' as const, label: t('insights.tab.weight'), icon: Scale },
  { key: 'expense' as const, label: t('insights.tab.expense'), icon: DollarSign },
  { key: 'event' as const, label: t('insights.tab.event'), icon: ClipboardList },
])

function goToLatest() {
  const now = new Date()
  currentYear.value = now.getFullYear()
  currentMonth.value = now.getMonth() + 1
  timeScope.value = 'month'
}

function openSelectedReport() {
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

// === Date range ===
const dateRange = computed(() => {
  const now = new Date()
  if (timeScope.value === 'month') return { start: new Date(currentYear.value, currentMonth.value - 1, 1), end: new Date(currentYear.value, currentMonth.value, 1) }
  if (timeScope.value === 'quarter') {
    const q = Math.ceil(currentMonth.value / 3)
    const startMonth = (q - 1) * 3
    return { start: new Date(currentYear.value, startMonth, 1), end: new Date(currentYear.value, startMonth + 3, 1) }
  }
  if (timeScope.value === 'year') return { start: new Date(currentYear.value, 0, 1), end: new Date(currentYear.value + 1, 0, 1) }
  return { start: new Date(2020, 0, 1), end: now }
})

function filterByRange<T extends { date: string }>(records: T[]): T[] {
  if (timeScope.value === 'all') return records
  return records.filter(r => { const d = new Date(r.date); return d >= dateRange.value.start && d < dateRange.value.end })
}

const filteredWeights = computed(() => filterByRange(weightStore.sortedRecords.value))
const filteredExpenses = computed(() => filterByRange(expensesStore.sortedRecords.value))
const filteredEvents = computed(() => filterByRange(eventsStore.sortedRecords.value))

// === Weight stats ===
const weightCurrent = computed(() => filteredWeights.value.length > 0 ? filteredWeights.value[0].weight : 0)
const weightTrend = computed(() => {
  const records = filteredWeights.value.slice().reverse()
  return records.map(r => ({ date: r.date.slice(5, 10), value: r.weight }))
})
const weightStats = computed(() => {
  const records = filteredWeights.value
  if (records.length === 0) return { latest: 0, max: 0, min: 0, avg: '0.0', change: '0.0' }
  const weights = records.map(r => r.weight)
  return {
    latest: weights[0],
    max: Math.max(...weights),
    min: Math.min(...weights),
    avg: (weights.reduce((a, b) => a + b, 0) / weights.length).toFixed(1),
    change: records.length >= 2 ? (records[0].weight - records[records.length - 1].weight).toFixed(1) : '0.0',
  }
})

// === Weight analysis computed ===
const weightTrendRecords = computed(() => {
  return filteredWeights.value.slice().sort((a, b) => a.date.localeCompare(b.date))
})
const weightCurrentMonthRecords = computed(() => {
  const now = new Date()
  const start = new Date(now.getFullYear(), now.getMonth(), 1)
  const end = new Date(now.getFullYear(), now.getMonth() + 1, 1)
  return weightStore.sortedRecords.value
    .filter(r => { const d = new Date(r.date); return d >= start && d < end })
    .map(r => ({ weight: r.weight }))
})
const weightPreviousMonthRecords = computed(() => {
  const now = new Date()
  const start = new Date(now.getFullYear(), now.getMonth() - 1, 1)
  const end = new Date(now.getFullYear(), now.getMonth(), 1)
  return weightStore.sortedRecords.value
    .filter(r => { const d = new Date(r.date); return d >= start && d < end })
    .map(r => ({ weight: r.weight }))
})
const weightLast30Days = computed(() => {
  const now = new Date()
  const start = new Date(now.getTime() - 30 * 86400000)
  return weightStore.sortedRecords.value
    .filter(r => { const d = new Date(r.date); return d >= start && d <= now })
    .sort((a, b) => a.date.localeCompare(b.date))
})
const weightMonthlyAverage = computed(() => {
  const allRecords = weightStore.sortedRecords.value
  const monthMap: Record<string, { sum: number; cnt: number }> = {}
  allRecords.forEach(r => {
    const k = r.date.slice(0, 7)
    if (!monthMap[k]) monthMap[k] = { sum: 0, cnt: 0 }
    monthMap[k].sum += r.weight
    monthMap[k].cnt++
  })
  return Object.entries(monthMap)
    .sort(([a], [b]) => a.localeCompare(b))
    .slice(-12)
    .map(([month, d]) => ({ month: month.slice(5), weight: +(d.sum / d.cnt).toFixed(1) }))
})

// 根据时间维度生成曲线数据
const weightChartData = computed(() => {
  if (timeScope.value === 'month') {
    // 月维度：显示当月每日数据
    const now = new Date()
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1)
    const monthEnd = new Date(now.getFullYear(), now.getMonth() + 1, 0)
    const records = weightStore.sortedRecords.value.filter(r => {
      const d = new Date(r.date)
      return d >= monthStart && d <= monthEnd
    }).sort((a, b) => a.date.localeCompare(b.date))

    return records.map(r => ({
      month: r.date.slice(8, 10) + '日',
      weight: r.weight,
    }))
  } else if (timeScope.value === 'year') {
    // 年维度：显示月度平均
    return weightMonthlyAverage.value
  } else {
    // 全部：显示月度平均
    return weightMonthlyAverage.value
  }
})

// === Expense stats ===
const periodAcquisition = computed(() => acquisitionExpense(currentPet.value, timeScope.value === 'all' ? undefined : dateRange.value))
const recordedExpenseTotal = computed(() => filteredExpenses.value.reduce((sum, e) => sum + e.amount, 0))
const expenseTotal = computed(() => recordedExpenseTotal.value + (periodAcquisition.value ?? 0))
const expenseDailyAvg = computed(() => {
  const days = Math.max(1, (dateRange.value.end.getTime() - dateRange.value.start.getTime()) / 86400000)
  return Math.round(expenseTotal.value / days)
})
const expenseTrend = computed(() => {
  const map: Record<string, number> = {}
  const bucket = (date: string) => timeScope.value === 'all' ? date.slice(0,4) : timeScope.value === 'month' ? date.slice(0,10) : date.slice(0,7)
  filteredExpenses.value.forEach(r => { const k = bucket(r.date); map[k] = (map[k] || 0) + r.amount })
  const date = acquisitionDate(currentPet.value)
  if (date && periodAcquisition.value !== null) {
    const key = bucket(currentPet.value!.contract_date!)
    map[key] = (map[key] || 0) + periodAcquisition.value
  }
  return Object.entries(map).sort(([a], [b]) => a.localeCompare(b)).map(([date, value]) => ({ date, value }))
})
const categoryRanking = computed(() => {
  const map: Record<string, { amount: number; count: number }> = {}
  filteredExpenses.value.forEach(r => {
    const label = getExpenseCategoryLabel(r.category)
    if (!map[label]) map[label] = { amount: 0, count: 0 }
    map[label].amount += r.amount; map[label].count++
  })
  if (periodAcquisition.value !== null) {
    const label = t('profile.field.acquisitionPrice')
    if (!map[label]) map[label] = { amount: 0, count: 0 }
    map[label].amount += periodAcquisition.value
  }
  const colors = ['#8b5cf6', '#3b82f6', '#10b981', '#f59e0b', '#ef4444', '#ec4899']
  return Object.entries(map).map(([name, data], i) => ({ name, ...data, color: colors[i % colors.length] }))
})
const pieData = computed(() => categoryRanking.value.map(c => ({ name: c.name, value: c.amount })))

// === Event stats ===
const eventRanking = computed(() => {
  const map: Record<string, number> = {}
  filteredEvents.value.forEach(r => {
    const label = getEventTypeLabel(r.record_type)
    map[label] = (map[label] || 0) + 1
  })
  return Object.entries(map).map(([name, count]) => ({ name, count })).sort((a, b) => b.count - a.count)
})
const eventPieData = computed(() => eventRanking.value.map(e => ({ name: e.name, value: e.count })))

const eventMonthlyTrend = computed(() => {
  const map: Record<string, number> = {}
  eventsStore.sortedRecords.value.forEach(r => {
    const k = r.date.slice(0, 7)
    map[k] = (map[k] || 0) + 1
  })
  return Object.entries(map).sort(([a], [b]) => a.localeCompare(b)).slice(-12).map(([month, count]) => ({
    month: month.slice(5),
    count,
  }))
})

const eventHeatmapData = computed(() => {
  const map: Record<string, number> = {}
  eventsStore.sortedRecords.value.forEach(r => {
    const k = r.date.slice(0, 7)
    map[k] = (map[k] || 0) + 1
  })
  return map
})

// === Expense habit stats ===
const expenseHabitStats = computed(() => {
  const now = new Date()
  const dayOfMonth = now.getDate()
  const totalDays = Math.max(1, (dateRange.value.end.getTime() - dateRange.value.start.getTime()) / 86400000)
  const days = timeScope.value === 'month' ? dayOfMonth : totalDays

  const dailyAvg = Math.round(expenseTotal.value / days)
  const recordsPerDay = totalDays > 0 ? +(filteredExpenses.value.length / totalDays).toFixed(1) : 0
  const categoryCount = categoryRanking.value.length

  return [
    {
      icon: DollarSign,
      label: t('insights.habit.dailyExpense'),
      value: `¥${dailyAvg}`,
      unit: t('common.unit.perDay'),
      color: '#8b5cf6',
      progress: Math.min(dailyAvg / 200 * 100, 100),
    },
    {
      icon: Receipt,
      label: t('insights.habit.recordFrequency'),
      value: recordsPerDay.toFixed(1),
      unit: t('common.unit.recordsPerDay'),
      color: '#3b82f6',
      progress: Math.min(recordsPerDay / 3 * 100, 100),
    },
    {
      icon: Tags,
      label: t('insights.expense.categoryCount'),
      value: `${categoryCount}`,
      unit: t('common.unit.times'),
      color: '#10b981',
      progress: Math.min(categoryCount / 8 * 100, 100),
    },
  ]
})

// === Expense advanced analytics ===
const expenseMonthlyTrend = computed(() => {
  const map: Record<string, number> = {}
  expensesStore.sortedRecords.value.forEach(r => {
    const k = r.date.slice(0, 7)
    map[k] = (map[k] || 0) + r.amount
  })
  return Object.entries(map).sort(([a], [b]) => a.localeCompare(b)).slice(-12).map(([month, amount]) => ({
    month: month.slice(5),
    amount,
  }))
})

const expenseHeatmapData = computed(() => {
  const map: Record<string, number> = {}
  expensesStore.sortedRecords.value.forEach(r => {
    const k = r.date.slice(0, 7)
    map[k] = (map[k] || 0) + r.amount
  })
  return map
})

const topExpenses = computed(() => {
  return [...expensesStore.sortedRecords.value]
    .sort((a, b) => b.amount - a.amount)
    .slice(0, 5)
    .map(r => ({
      category: getExpenseCategoryLabel(r.category),
      amount: r.amount,
      date: r.date,
      description: r.description,
    }))
})

const expenseComparison = computed(() => {
  const now = new Date()
  const thisMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`
  const prevDate = new Date(now.getFullYear(), now.getMonth() - 1, 1)
  const prevMonth = `${prevDate.getFullYear()}-${String(prevDate.getMonth() + 1).padStart(2, '0')}`

  let current = 0
  let previous = 0
  expensesStore.sortedRecords.value.forEach(r => {
    const k = r.date.slice(0, 7)
    if (k === thisMonth) current += r.amount
    if (k === prevMonth) previous += r.amount
  })
  return { current, previous }
})

// === Task stats ===
const taskStats = computed(() => {
  const tasks = eventsStore.checkinTasks.value
  const totalCheckins = tasks.reduce((sum, t) => sum + (t.total_checkins || 0), 0)
  const totalMissed = tasks.reduce((sum, t) => sum + (t.missed_count || 0), 0)
  const avgStreak = tasks.length > 0 ? Math.round(tasks.reduce((sum, t) => sum + (t.streak || 0), 0) / tasks.length) : 0
  const completionRate = totalCheckins + totalMissed > 0 ? Math.round(totalCheckins / (totalCheckins + totalMissed) * 100) : 0
  return { total: tasks.length, totalCheckins, totalMissed, avgStreak, completionRate }
})

// === Monthly trend ===
const monthlyTrendData = computed(() => {
  const monthMap: Record<string, { weight: number; expense: number; events: number; wSum: number; wCnt: number }> = {}
  weightStore.sortedRecords.value.forEach(r => {
    const k = r.date.slice(0, 7)
    if (!monthMap[k]) monthMap[k] = { weight: 0, expense: 0, events: 0, wSum: 0, wCnt: 0 }
    monthMap[k].wSum += r.weight; monthMap[k].wCnt++
  })
  expensesStore.sortedRecords.value.forEach(r => {
    const k = r.date.slice(0, 7)
    if (!monthMap[k]) monthMap[k] = { weight: 0, expense: 0, events: 0, wSum: 0, wCnt: 0 }
    monthMap[k].expense += r.amount
  })
  eventsStore.sortedRecords.value.forEach(r => {
    const k = r.date.slice(0, 7)
    if (!monthMap[k]) monthMap[k] = { weight: 0, expense: 0, events: 0, wSum: 0, wCnt: 0 }
    monthMap[k].events++
  })
  return Object.entries(monthMap).sort(([a], [b]) => a.localeCompare(b)).slice(-12).map(([month, d]) => ({
    month: month.slice(5), weight: d.wCnt > 0 ? +(d.wSum / d.wCnt).toFixed(1) : 0, expense: d.expense, events: d.events,
  }))
})

// === Year heatmap ===
const yearHeatmapData = computed(() => {
  const map: Record<string, number> = {}
  const allRecords = (weightStore.sortedRecords.value as { date: string }[]).concat(expensesStore.sortedRecords.value, eventsStore.sortedRecords.value)
  allRecords.forEach(r => {
    const k = r.date.slice(0, 7); map[k] = (map[k] || 0) + 1
  })
  return map
})
</script>

<template>
  <div class="insights">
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
    <!-- Filter Bar: Type + Time -->
    <div class="filter-bar">
      <div class="type-report-group">
        <div class="type-filter">
          <button v-for="tab in typeTabs" :key="tab.key" class="tf-tab" :class="{ active: selectedType === tab.key }" @click="selectedType = tab.key">
            <component :is="tab.icon" :size="14" :stroke-width="2" />
            <span>{{ tab.label }}</span>
          </button>
        </div>
        <button class="report-entry-btn" type="button" :title="reportButtonTitle" @click="openSelectedReport">
          <ClipboardList :size="16" />
        </button>
      </div>
      <div class="scope-nav">
        <TimeScopeSelector
          :scope="timeScope"
          :year="currentYear"
          :month="currentMonth"
          @update:scope="timeScope = $event"
          @update:year="currentYear = $event"
          @update:month="currentMonth = $event"
          @go-to-latest="goToLatest"
        />
        <button class="share-btn-inline" @click="showShareDialog = true" :title="t('share.generatePoster')">
          <Share2 :size="16" />
        </button>
      </div>
    </div>

    <!-- ======== WEIGHT VIEW ======== -->
    <EmptyState v-if="selectedType === 'weight' && filteredWeights.length === 0" :text="t('insights.empty.noData')" />
    <template v-if="selectedType === 'weight' && filteredWeights.length > 0">
      <!-- Hero: Weight -->
      <div class="hero-card">
        <div class="hero-left">
          <div class="hero-badge weight-badge"><Scale :size="14" /><span>{{ t('insights.weight.trend') }}</span></div>
          <div class="hero-big" v-if="selectedType === 'weight'">{{ formatWeight(weightCurrent) }}</div>
          <div class="hero-big" v-else>{{ formatWeight(weightCurrent) }}</div>
          <div class="hero-change" v-if="Number(weightStats.change) !== 0">
            <component :is="Number(weightStats.change) > 0 ? TrendingUp : TrendingDown" :size="12" />
            <span :class="Number(weightStats.change) > 0 ? 'up' : 'down'">
              {{ Number(weightStats.change) > 0 ? '+' : '' }}{{ formatWeight(Number(weightStats.change)) }}
            </span>
            <span class="hero-period">{{ t('insights.weight.monthlyChange') }}</span>
          </div>
          <!-- Weight stat tiles -->
          <div class="hero-tiles">
            <div class="tile"><span class="tile-label">{{ t('insights.weight.latest') }}</span><span class="tile-val">{{ formatWeight(weightStats.latest) }}</span></div>
            <div class="tile"><span class="tile-label">{{ t('insights.weight.highest') }}</span><span class="tile-val">{{ formatWeight(weightStats.max) }}</span></div>
            <div class="tile"><span class="tile-label">{{ t('insights.weight.lowest') }}</span><span class="tile-val">{{ formatWeight(weightStats.min) }}</span></div>
            <div class="tile"><span class="tile-label">{{ t('insights.weight.average') }}</span><span class="tile-val">{{ formatWeight(Number(weightStats.avg)) }}</span></div>
          </div>
        </div>
        <div class="hero-spark" v-if="weightTrend.length > 1">
          <div class="spark-header"><span>{{ t('insights.weight.trendLabel') }}</span><span>{{ weightTrend.length }} {{ t('insights.unit.dataPoints') }}</span></div>
          <LineChart :data="weightTrend" color="#10b981" :height="160" />
        </div>
      </div>
      <!-- Weight Analysis Cards -->
      <div class="grid-pair">
        <WeightTrendCard
          :records="weightTrendRecords"
          :breed="currentPet?.species"
          :birth-date="currentPet?.birth_date"
        />
        <WeightComparison :current-records="weightCurrentMonthRecords" :previous-records="weightPreviousMonthRecords" />
      </div>
      <div class="grid-pair">
        <WeightSafetyRange
          :records="weightLast30Days"
          :breed="currentPet?.species"
          :birth-date="currentPet?.birth_date"
        />
        <WeightYearCurve :data="weightChartData" />
      </div>
    </template>
    <template v-if="selectedType === 'expense'">
      <!-- Hero: Expense -->
      <div class="hero-card">
        <div class="hero-left">
          <div class="hero-badge expense-badge"><DollarSign :size="14" /><span>{{ t('insights.expense.overview') }}</span></div>
          <div class="hero-big">¥{{ expenseTotal.toLocaleString() }}</div>
          <div class="hero-tiles">
            <div class="tile"><span class="tile-label">{{ t('insights.expense.dailyAvg') }}</span><span class="tile-val">¥{{ expenseDailyAvg }}</span></div>
            <div class="tile"><span class="tile-label">{{ t('insights.expense.perTransaction') }}</span><span class="tile-val">¥{{ filteredExpenses.length > 0 ? Math.round(recordedExpenseTotal / filteredExpenses.length) : 0 }}</span></div>
            <div class="tile"><span class="tile-label">{{ t('insights.expense.transactionCount') }}</span><span class="tile-val">{{ filteredExpenses.length }}</span></div>
            <div class="tile"><span class="tile-label">{{ t('insights.expense.categoryCount') }}</span><span class="tile-val">{{ categoryRanking.length }}</span></div>
          </div>
        </div>
        <div class="hero-spark" v-if="expenseTrend.length > 1">
          <div class="spark-header"><span>{{ t('insights.expense.trend') }}</span><span>{{ expenseTrend.length }} {{ t('common.unit.days') }}</span></div>
          <LineChart :data="expenseTrend" color="#8b5cf6" :height="160" />
        </div>
      </div>
      <HabitStats :stats="expenseHabitStats" />
    </template>

    <!-- ======== EVENT VIEW ======== -->
    <template v-if="selectedType === 'event'">
      <div class="hero-card">
        <div class="hero-left">
          <div class="hero-badge event-badge"><ClipboardList :size="14" /><span>{{ t('insights.event.overview') }}</span></div>
          <div class="hero-big">{{ filteredEvents.length }} <small>{{ t('common.unit.times') }}</small></div>
          <div class="hero-tiles">
            <div class="tile" v-for="r in eventRanking.slice(0, 4)" :key="r.name">
              <span class="tile-label">{{ r.name }}</span>
              <span class="tile-val">{{ r.count }}{{ t('common.unit.times') }}</span>
            </div>
          </div>
        </div>
      </div>
      <!-- Event Type Pie + Ranking -->
      <template v-if="eventPieData.length > 0">
        <div class="grid-pair">
          <div class="card">
            <EventTypePie :data="eventPieData" />
          </div>
          <div class="card">
            <EventTypeRanking :data="eventRanking" />
          </div>
        </div>
      </template>
      <!-- Event Monthly Trend + Heatmap -->
      <template v-if="eventMonthlyTrend.length > 0">
        <div class="grid-pair">
          <div class="card">
            <EventMonthlyTrend :data="eventMonthlyTrend" />
          </div>
          <div class="card">
            <EventHeatmap :data="eventHeatmapData" :year="currentYear" />
          </div>
        </div>
      </template>
    </template>

    <!-- ======== DIVIDER ======== -->
    <template v-if="filteredWeights.length + filteredExpenses.length + filteredEvents.length > 0">
      <div class="divider"><span class="divider-line" /><span class="divider-text">{{ t('insights.section.analysis') }}</span><span class="divider-line" /></div>
    </template>

    <!-- ======== EXPENSE ANALYTICS ======== -->
    <template v-if="selectedType === 'expense' && pieData.length > 0">
      <div class="grid-pair">
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.expense.categoryChart') }}</span><span class="card-meta">{{ t('insights.expense.totalAmount', { amount: expenseTotal.toLocaleString() }) }}</span></div>
          <div class="card-body">
            <PieChart :data="pieData" :height="220" />
          </div>
        </div>
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.expense.categoryRanking') }}</span></div>
          <div class="card-body rank-list">
            <div v-for="(c, i) in categoryRanking" :key="c.name" class="rank-item">
              <span class="rank-idx" :class="{ top: i < 3 }">{{ i + 1 }}</span>
              <span class="rank-name">{{ c.name }}</span>
              <div class="rank-bar-bg"><div class="rank-bar" :style="{ width: (expenseTotal > 0 ? c.amount / expenseTotal * 100 : 0) + '%', background: c.color }" /></div>
              <span class="rank-val">¥{{ c.amount.toLocaleString() }}</span>
              <span class="rank-pct">{{ expenseTotal > 0 ? (c.amount / expenseTotal * 100).toFixed(1) : 0 }}%</span>
            </div>
          </div>
        </div>
      </div>
    </template>

    <!-- ======== EXPENSE ADVANCED ANALYTICS ======== -->
    <template v-if="selectedType === 'expense'">
      <div class="grid-pair">
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.expense.monthlyTrend') }}</span></div>
          <div class="card-body">
            <ExpenseTrend :data="expenseMonthlyTrend" />
          </div>
        </div>
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.expense.comparison') }}</span></div>
          <div class="card-body">
            <ExpenseComparison :current="expenseComparison.current" :previous="expenseComparison.previous" />
          </div>
        </div>
      </div>
      <div class="grid-pair">
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.expense.heatmap') }}</span></div>
          <div class="card-body">
            <ExpenseHeatmap :data="expenseHeatmapData" :year="currentYear" />
          </div>
        </div>
        <div class="card" v-if="topExpenses.length > 0">
          <div class="card-head"><span class="card-title">{{ t('insights.expense.topExpenses') }}</span></div>
          <div class="card-body">
            <TopExpenses :records="topExpenses" />
          </div>
        </div>
      </div>
    </template>

    <!-- ======== EVENT ANALYTICS ======== -->
    <template v-if="selectedType === 'event' && eventPieData.length > 0">
      <div class="grid-pair">
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.event.distribution') }}</span><span class="card-meta">{{ t('insights.event.totalCount', { count: filteredEvents.length }) }}</span></div>
          <div class="card-body">
            <PieChart :data="eventPieData" :height="220" />
          </div>
        </div>
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.event.ranking') }}</span></div>
          <div class="card-body rank-list">
            <div v-for="(r, i) in eventRanking" :key="r.name" class="rank-item">
              <span class="rank-idx" :class="{ top: i < 3 }">{{ i + 1 }}</span>
              <span class="rank-name">{{ r.name }}</span>
              <div class="rank-bar-bg"><div class="rank-bar" :style="{ width: (filteredEvents.length > 0 ? r.count / filteredEvents.length * 100 : 0) + '%', background: 'var(--color-category-event)' }" /></div>
              <span class="rank-val">{{ r.count }}{{ t('common.unit.times') }}</span>
              <span class="rank-pct">{{ filteredEvents.length > 0 ? (r.count / filteredEvents.length * 100).toFixed(1) : 0 }}%</span>
            </div>
          </div>
        </div>
      </div>
    </template>

    <!-- ======== TASK STATS ======== -->
    <template v-if="selectedType === 'event' && taskStats.total > 0">
      <div class="grid-pair">
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.task.title') }}</span></div>
          <div class="card-body">
            <div class="hero-tiles">
              <div class="tile">
                <span class="tile-label">{{ t('insights.task.taskCount') }}</span>
                <span class="tile-val">{{ taskStats.total }}</span>
              </div>
              <div class="tile">
                <span class="tile-label">{{ t('insights.task.totalCheckins') }}</span>
                <span class="tile-val">{{ taskStats.totalCheckins }}{{ t('common.unit.times') }}</span>
              </div>
              <div class="tile">
                <span class="tile-label">{{ t('insights.task.avgStreak') }}</span>
                <span class="tile-val">{{ taskStats.avgStreak }}{{ t('common.unit.days') }}</span>
              </div>
              <div class="tile">
                <span class="tile-label">{{ t('insights.task.completionRate') }}</span>
                <span class="tile-val">{{ taskStats.completionRate }}%</span>
              </div>
            </div>
          </div>
        </div>
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.task.taskDetail') }}</span></div>
          <div class="card-body rank-list">
            <div v-for="task in eventsStore.checkinTasks.value" :key="task.id" class="rank-item task-rank-item">
              <div class="task-rank-left">
                <CalendarCheck :size="14" class="task-rank-icon" />
                <span class="rank-name">{{ task.description }}</span>
              </div>
              <div class="task-rank-stats">
                <span class="task-stat"><CheckCircle :size="12" />{{ task.total_checkins || 0 }}</span>
                <span class="task-stat missed"><XCircle :size="12" />{{ task.missed_count || 0 }}</span>
                <span class="task-stat streak"><Clock :size="12" />{{ task.streak || 0 }}</span>
              </div>
            </div>
          </div>
        </div>
      </div>
    </template>

    <!-- ======== HEATMAP + MONTHLY TREND ======== -->
    <template>
      <div class="grid-pair">
        <!-- Heatmap -->
        <div class="card">
          <div class="card-head"><span class="card-title">{{ t('insights.heatmap.yearRecords', { year: currentYear }) }}</span></div>
          <div class="card-body">
            <div class="heatmap-grid">
              <div v-for="m in 12" :key="m" class="hm-cell" :style="{ opacity: (yearHeatmapData[`${currentYear}-${String(m).padStart(2, '0')}`] || 0) > 0 ? 0.3 + Math.min((yearHeatmapData[`${currentYear}-${String(m).padStart(2, '0')}`] || 0) / 10, 0.7) : 0.15 }">
                <span class="hm-label">{{ t(`common.month.${m}`) }}</span>
                <span class="hm-count">{{ yearHeatmapData[`${currentYear}-${String(m).padStart(2, '0')}`] || 0 }}</span>
              </div>
            </div>
          </div>
        </div>
        <!-- Monthly Trend -->
        <div class="card">
          <MonthlyTrend :data="monthlyTrendData" />
        </div>
      </div>
    </template>

    <!-- Empty state -->
    <div v-if="filteredWeights.length === 0 && filteredExpenses.length === 0 && periodAcquisition === null && filteredEvents.length === 0" class="empty">
      <p>{{ t('insights.empty.noData') }}</p>
    </div>

    </template>

  <!-- 分享对话框 -->
  <InsightReportPrintDialog
    v-model:visible="showShareDialog"
    :type="selectedType"
    :year="currentYear"
    :month="currentMonth"
    :scope="timeScope"
    :pet-name="currentPet?.name || ''"
    :pet-avatar="currentPet?.avatar_url"
    :stats="reportShareStats"
    :weight-trend="reportWeightTrend"
    :category-ranking="reportCategoryRanking"
    :event-ranking="reportEventRanking"
    :expense-total="reportExpenseTotal"
    :expense-benchmark="reportExpenseBenchmark"
    :top-expenses="reportTopExpenses"
    :task-stats="taskStats"
    :share-link="shareLink"
    :used-fallback="reportUsedFallback"
  />
  </div>
</template>

<style scoped>
.insights {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

/* Type Filter */
.filter-bar {
  display: flex;
  align-items: center;
  justify-content: flex-start;
  gap: 8px;
  flex-wrap: wrap;
}

.type-report-group {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  flex: 0 0 auto;
  position: relative;
  z-index: 2;
}

.type-filter {
  display: flex;
  align-items: center;
  gap: 2px;
  padding: 3px;
  background: var(--color-bg);
  border-radius: 12px;
  border: 1.5px solid var(--color-border);
}
.tf-tab {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 6px 14px;
  border-radius: 10px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: none;
  cursor: pointer;
  transition: all 0.15s;
  font-family: var(--font-handwrite);
}
.tf-tab.active {
  background: var(--color-primary);
  color: var(--color-bg-elevated);
}
.tf-tab:hover:not(.active) { color: var(--color-primary); }

.report-entry-btn {
  width: 38px;
  height: 38px;
  min-height: auto;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  margin-left: 0;
  padding: 0;
  border-radius: 12px;
  border: 2px solid var(--color-primary);
  background: linear-gradient(135deg, var(--color-primary), var(--color-primary-hover));
  color: var(--color-bg-elevated);
  box-shadow: var(--sketch-shadow-lg);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  opacity: 1;
  visibility: visible;
}

.report-entry-btn:hover {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow-lg);
  background: var(--color-primary);
  color: var(--color-bg-elevated);
}

.report-entry-btn:active {
  transform: scale(0.97);
}

/* Scope Nav */
.scope-nav {
  display: flex;
  align-items: center;
  gap: 8px;
  justify-content: center;
  margin-left: auto;
}

/* 分享按钮（内联） */
.share-btn-inline {
  width: 36px;
  height: 36px;
  border-radius: 10px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, var(--color-primary), var(--color-primary-hover));
  color: white;
  border: none;
  cursor: pointer;
  transition: all 0.2s;
  flex-shrink: 0;
}

.share-btn-inline:hover {
  transform: scale(1.05);
  box-shadow: 0 2px 8px rgba(255, 140, 66, 0.4);
}

/* Hero Card (BeeCount HomeHero) */
.hero-card {
  display: flex;
  gap: 16px;
  padding: 20px;
  border-radius: 16px;
  border: 1.5px solid var(--color-primary-border);
  background: var(--color-bg-warm);
  position: relative;
  overflow: hidden;
}
.hero-card::before {
  content: '';
  position: absolute;
  right: -60px;
  top: -60px;
  width: 200px;
  height: 200px;
  border-radius: 50%;
  background: var(--color-primary-bg);
  filter: blur(40px);
  pointer-events: none;
}
@media (max-width: 768px) {
  .hero-card { flex-direction: column; padding: 16px; }
}

.hero-left {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.hero-badge {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-secondary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}
.weight-badge { color: var(--color-success); }
.expense-badge { color: var(--color-accent-purple); }
.event-badge { color: var(--color-info); }

.hero-big {
  font-size: 32px;
  font-weight: 800;
  color: var(--color-text);
  line-height: 1.1;
  font-family: var(--font-handwrite);
}
.hero-big small {
  font-size: 16px;
  font-weight: 600;
  color: var(--color-text-secondary);
}
@media (max-width: 768px) {
  .hero-big { font-size: 26px; }
}

.hero-change {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 12px;
  font-weight: 600;
}
.hero-change .up { color: var(--color-error); }
.hero-change .down { color: var(--color-success); }
.hero-period { color: var(--color-text-tertiary); margin-left: 4px; }

.hero-tiles {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 6px;
  margin-top: 4px;
}
@media (max-width: 768px) {
  .hero-tiles { grid-template-columns: repeat(2, 1fr); }
}

.tile {
  padding: 8px 10px;
  border-radius: 10px;
  border: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
  backdrop-filter: blur(4px);
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.tile-label {
  font-size: 10px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}
.tile-val {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.hero-spark {
  flex: 0 0 40%;
  min-width: 200px;
  display: flex;
  flex-direction: column;
  gap: 6px;
  padding: 12px;
  border-radius: 12px;
  border: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
  backdrop-filter: blur(4px);
  overflow: visible;
}
@media (max-width: 768px) {
  .hero-spark { flex: none; min-width: 0; }
}

.spark-header {
  display: flex;
  justify-content: space-between;
  font-size: 11px;
  color: var(--color-text-tertiary);
  font-weight: 600;
}

/* Divider */
.divider {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 4px 0;
}
.divider-line {
  flex: 1;
  height: 1px;
  background: var(--color-border);
}
.divider-text {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  text-transform: uppercase;
  letter-spacing: 0.15em;
}

/* Grid Pair (BeeCount analytics layout) */
.grid-pair {
  display: grid;
  gap: 12px;
}
@media (min-width: 1200px) {
  .grid-pair { grid-template-columns: 1fr 1fr; }
}

/* Card (BeeCount Card) */
.card {
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  transition: all var(--duration-normal) var(--ease-bounce);
}
.card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}
.card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}
.card-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px 0;
}
.card-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
.card-meta {
  font-size: 11px;
  color: var(--color-text-tertiary);
}
.card-body {
  padding: 12px 16px 16px;
}

/* Rank List */
.rank-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.rank-item {
  display: flex;
  align-items: center;
  gap: 8px;
}
.rank-idx {
  width: 18px;
  font-size: 12px;
  font-weight: 700;
  color: var(--color-text-tertiary);
  text-align: center;
  font-family: var(--font-handwrite);
}
.rank-idx.top { color: var(--color-primary); }
.rank-name {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text);
  min-width: 48px;
}
.rank-bar-bg {
  flex: 1;
  height: 6px;
  background: var(--color-border);
  border-radius: 3px;
  overflow: hidden;
}
.rank-bar {
  height: 100%;
  border-radius: 3px;
  transition: width 0.6s ease;
}
.rank-val {
  font-size: 12px;
  font-weight: 700;
  color: var(--color-text);
  min-width: 48px;
  text-align: right;
  font-family: var(--font-handwrite);
}
.rank-pct {
  font-size: 11px;
  color: var(--color-text-tertiary);
  min-width: 36px;
  text-align: right;
}

/* Heatmap */
.heatmap-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 6px;
}
@media (min-width: 576px) {
  .heatmap-grid { grid-template-columns: repeat(6, 1fr); }
}
.hm-cell {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 2px;
  padding: 10px 4px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-primary);
  transition: all var(--duration-fast) var(--ease-bounce);
}
.hm-cell:hover { transform: scale(1.05); }
.hm-label { font-size: 10px; font-weight: 600; color: white; }
.hm-count { font-size: 14px; font-weight: 800; color: white; font-family: var(--font-handwrite); }

/* Empty */
.empty {
  text-align: center;
  padding: 48px 20px;
  color: var(--color-text-tertiary);
  font-family: var(--font-handwrite);
}

/* Task Stats */
.task-rank-item {
  justify-content: space-between;
}
.task-rank-left {
  display: flex;
  align-items: center;
  gap: 6px;
}
.task-rank-icon {
  color: var(--color-primary);
  flex-shrink: 0;
}
.task-rank-stats {
  display: flex;
  gap: 10px;
  flex-shrink: 0;
}
.task-stat {
  display: flex;
  align-items: center;
  gap: 3px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-success);
  font-family: var(--font-handwrite);
}
.task-stat.missed {
  color: var(--color-error);
}
.task-stat.streak {
  color: var(--color-primary);
}
</style>
