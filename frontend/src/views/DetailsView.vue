<script setup lang="ts">
import { ref, computed } from 'vue'
import { usePetStore } from '@/stores/pet'
import { MOCK_WEIGHTS, MOCK_EXPENSES, MOCK_EVENTS } from '@/mock/data'
import {
  PlusOutlined,
  SwapOutlined,
} from '@ant-design/icons-vue'
import StatsCard from '@/components/common/StatsCard.vue'
import StatsGrid from '@/components/common/StatsGrid.vue'
import RecordList from '@/components/common/RecordList.vue'
import RecordRow from '@/components/common/RecordRow.vue'
import FilterTags from '@/components/common/FilterTags.vue'

const petStore = usePetStore()

// 类型筛选
const selectedType = ref('all')
const typeOptions = [
  { value: 'all', label: '全部' },
  { value: 'weight', label: '体重' },
  { value: 'expense', label: '花费' },
  { value: 'event', label: '事件' },
]

// 获取当前宠物的记录
const weightRecords = computed(() => {
  return MOCK_WEIGHTS[petStore.activePetId || ''] || []
})

const expenseRecords = computed(() => {
  return MOCK_EXPENSES[petStore.activePetId || ''] || []
})

const eventRecords = computed(() => {
  return MOCK_EVENTS[petStore.activePetId || ''] || []
})

// 统一记录列表
interface UnifiedRecord {
  id: string
  type: 'weight' | 'expense' | 'event'
  date: string
  title: string
  subtitle: string
  value: string
  icon: string
  iconColor: string
}

const allRecords = computed<UnifiedRecord[]>(() => {
  const records: UnifiedRecord[] = []

  // 体重记录
  weightRecords.value.forEach(w => {
    records.push({
      id: w.id,
      type: 'weight',
      date: w.date,
      title: `体重: ${w.weight} kg`,
      subtitle: w.notes || '',
      value: `${w.weight} kg`,
      icon: '⚖️',
      iconColor: '#10b981',
    })
  })

  // 花费记录
  expenseRecords.value.forEach(e => {
    records.push({
      id: e.id,
      type: 'expense',
      date: e.date,
      title: e.description || e.category,
      subtitle: e.category,
      value: `¥${e.amount}`,
      icon: '💰',
      iconColor: '#8b5cf6',
    })
  })

  // 事件记录
  eventRecords.value.forEach(e => {
    records.push({
      id: e.id,
      type: 'event',
      date: e.date,
      title: e.description,
      subtitle: e.record_type,
      value: '',
      icon: '📋',
      iconColor: '#3b82f6',
    })
  })

  // 按日期排序
  records.sort((a, b) => b.date.localeCompare(a.date))
  return records
})

// 筛选后的记录
const filteredRecords = computed(() => {
  if (selectedType.value === 'all') return allRecords.value
  return allRecords.value.filter(r => r.type === selectedType.value)
})

// 按日期分组
const groupedRecords = computed(() => {
  const groups: Record<string, UnifiedRecord[]> = {}
  filteredRecords.value.forEach(record => {
    if (!groups[record.date]) {
      groups[record.date] = []
    }
    groups[record.date].push(record)
  })
  return Object.entries(groups).map(([date, records]) => ({ date, records }))
})

// 统计数据
const stats = computed(() => [
  { icon: '⚖️', label: '体重记录', value: weightRecords.value.length, color: '#10b981' },
  { icon: '💰', label: '花费记录', value: expenseRecords.value.length, color: '#8b5cf6' },
  { icon: '📋', label: '事件记录', value: eventRecords.value.length, color: '#3b82f6' },
])
</script>

<template>
  <div class="details-page">
    <!-- 统计卡片 -->
    <StatsGrid :columns="3">
      <StatsCard
        v-for="stat in stats"
        :key="stat.label"
        :icon="stat.icon"
        :label="stat.label"
        :value="stat.value"
        :color="stat.color"
      />
    </StatsGrid>

    <!-- 筛选和操作 -->
    <div class="toolbar">
      <FilterTags
        v-model="selectedType"
        :options="typeOptions"
      />
      <a-button type="primary">
        <PlusOutlined /> 记录
      </a-button>
    </div>

    <!-- 记录列表 -->
    <div class="records-container">
      <div v-for="group in groupedRecords" :key="group.date" class="record-group">
        <div class="group-date">{{ group.date }}</div>
        <RecordList>
          <RecordRow
            v-for="record in group.records"
            :key="record.id"
            :icon="record.icon"
            :icon-color="record.iconColor"
            :title="record.title"
            :subtitle="record.subtitle"
            :value="record.value"
          />
        </RecordList>
      </div>

      <a-empty v-if="filteredRecords.length === 0" description="暂无记录" />
    </div>
  </div>
</template>

<style scoped>
.details-page {
  display: flex;
  flex-direction: column;
  gap: var(--space-lg);
}

.toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.records-container {
  display: flex;
  flex-direction: column;
  gap: var(--space-lg);
}

.record-group {
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
}

.group-date {
  font-size: var(--font-size-sm);
  font-weight: 500;
  color: var(--color-text-secondary);
  padding-left: var(--space-sm);
}
</style>
