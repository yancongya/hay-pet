<script setup lang="ts">
import { ref, computed } from 'vue'
import { usePetStore } from '@/stores/pet'
import { MOCK_WEIGHTS, MOCK_EXPENSES, MOCK_EVENTS } from '@/mock/data'
import StatsCard from '@/components/common/StatsCard.vue'
import StatsGrid from '@/components/common/StatsGrid.vue'
import ChartCard from '@/components/common/ChartCard.vue'
import DateNavigator from '@/components/common/DateNavigator.vue'
import FilterTags from '@/components/common/FilterTags.vue'
import LineChart from '@/components/charts/LineChart.vue'
import BarChart from '@/components/charts/BarChart.vue'
import PieChart from '@/components/charts/PieChart.vue'

const petStore = usePetStore()

// 类型切换
const selectedType = ref('weight')
const typeOptions = [
  { value: 'weight', label: '体重', color: '#10b981' },
  { value: 'expense', label: '花费', color: '#8b5cf6' },
  { value: 'event', label: '事件', color: '#3b82f6' },
]

// 日期导航
const currentDate = ref(new Date().toISOString().split('T')[0])
const dimension = ref<'day' | 'week' | 'month' | 'year'>('month')

// 获取数据
const weightRecords = computed(() => MOCK_WEIGHTS[petStore.activePetId || ''] || [])
const expenseRecords = computed(() => MOCK_EXPENSES[petStore.activePetId || ''] || [])
const eventRecords = computed(() => MOCK_EVENTS[petStore.activePetId || ''] || [])

// 体重图表数据
const weightChartData = computed(() => {
  return weightRecords.value
    .slice()
    .sort((a, b) => a.date.localeCompare(b.date))
    .map(r => ({ date: r.date.slice(5), value: r.weight }))
})

// 花费图表数据
const expenseChartData = computed(() => {
  const categoryMap: Record<string, number> = {}
  expenseRecords.value.forEach(r => {
    categoryMap[r.category] = (categoryMap[r.category] || 0) + r.amount
  })
  return Object.entries(categoryMap).map(([name, value]) => ({ name, value }))
})

// 花费趋势数据
const expenseTrendData = computed(() => {
  const dateMap: Record<string, number> = {}
  expenseRecords.value.forEach(r => {
    dateMap[r.date] = (dateMap[r.date] || 0) + r.amount
  })
  return Object.entries(dateMap)
    .sort(([a], [b]) => a.localeCompare(b))
    .map(([date, value]) => ({ date: date.slice(5), value }))
})

// 统计数据
const weightStats = computed(() => {
  const records = weightRecords.value
  if (records.length === 0) return []
  const latest = records[0].weight
  const oldest = records[records.length - 1].weight
  const avg = (records.reduce((sum, r) => sum + r.weight, 0) / records.length).toFixed(1)
  return [
    { icon: '⚖️', label: '最新体重', value: `${latest} kg`, color: '#10b981' },
    { icon: '📊', label: '平均体重', value: `${avg} kg`, color: '#3b82f6' },
    { icon: '📈', label: '总变化', value: `${(latest - oldest).toFixed(1)} kg`, color: latest > oldest ? '#ef4444' : '#10b981' },
    { icon: '📝', label: '记录数', value: records.length, color: '#f59e0b' },
  ]
})

const expenseStats = computed(() => {
  const records = expenseRecords.value
  const total = records.reduce((sum, r) => sum + r.amount, 0)
  const avg = records.length > 0 ? (total / records.length).toFixed(0) : 0
  return [
    { icon: '💰', label: '总花费', value: `¥${total}`, color: '#ef4444' },
    { icon: '📊', label: '平均花费', value: `¥${avg}`, color: '#8b5cf6' },
    { icon: '📝', label: '记录数', value: records.length, color: '#f59e0b' },
  ]
})

const eventStats = computed(() => {
  const records = eventRecords.value
  return [
    { icon: '📋', label: '总事件', value: records.length, color: '#3b82f6' },
  ]
})

// 当前统计
const currentStats = computed(() => {
  switch (selectedType.value) {
    case 'weight': return weightStats.value
    case 'expense': return expenseStats.value
    case 'event': return eventStats.value
    default: return []
  }
})
</script>

<template>
  <div class="insights-page">
    <!-- 类型切换 -->
    <FilterTags
      v-model="selectedType"
      :options="typeOptions"
    />

    <!-- 日期导航 -->
    <DateNavigator
      v-model="currentDate"
      v-model:dimension="dimension"
    />

    <!-- 统计卡片 -->
    <StatsGrid :columns="selectedType === 'weight' ? 4 : 3">
      <StatsCard
        v-for="stat in currentStats"
        :key="stat.label"
        :icon="stat.icon"
        :label="stat.label"
        :value="stat.value"
        :color="stat.color"
      />
    </StatsGrid>

    <!-- 图表 -->
    <template v-if="selectedType === 'weight'">
      <ChartCard title="体重趋势">
        <LineChart :data="weightChartData" color="#10b981" />
      </ChartCard>
    </template>

    <template v-else-if="selectedType === 'expense'">
      <ChartCard title="花费趋势">
        <BarChart :data="expenseTrendData" color="#8b5cf6" />
      </ChartCard>
      <ChartCard title="花费分类">
        <PieChart :data="expenseChartData" />
      </ChartCard>
    </template>

    <template v-else-if="selectedType === 'event'">
      <ChartCard title="事件统计">
        <a-empty description="暂无事件数据" />
      </ChartCard>
    </template>
  </div>
</template>

<style scoped>
.insights-page {
  display: flex;
  flex-direction: column;
  gap: var(--space-lg);
}
</style>
