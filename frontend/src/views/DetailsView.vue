<script setup lang="ts">
import { ref, computed } from 'vue'
import { usePetStore } from '@/stores/pet'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { EXPENSE_CATEGORIES, EVENT_TYPES } from '@/mock/data'
import {
  PlusOutlined,
} from '@ant-design/icons-vue'
import RecordList from '@/components/common/RecordList.vue'
import RecordRow from '@/components/common/RecordRow.vue'
import RecordForm from '@/components/record/RecordForm.vue'
import { Modal, message } from 'ant-design-vue'

const petStore = usePetStore()
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()

// RecordForm 状态
const formOpen = ref(false)
const formDefaultType = ref<'weight' | 'expense' | 'event'>('weight')
const editRecord = ref<any>(null)
const editType = ref<'weight' | 'expense' | 'event'>('weight')

// 类型筛选
const selectedType = ref<string | null>(null)

function toggleType(type: string) {
  selectedType.value = selectedType.value === type ? null : type
}

// 打开新增表单
function openAddForm(type: 'weight' | 'expense' | 'event') {
  editRecord.value = null
  editType.value = type
  formDefaultType.value = type
  formOpen.value = true
}

// 打开编辑表单
function openEditForm(record: any, type: 'weight' | 'expense' | 'event') {
  editRecord.value = record
  editType.value = type
  formOpen.value = true
}

// 删除记录
function handleDelete(record: any, type: 'weight' | 'expense' | 'event') {
  Modal.confirm({
    title: '确认删除',
    content: '确定要删除这条记录吗？删除后无法恢复。',
    okText: '删除',
    okType: 'danger',
    cancelText: '取消',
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
        message.success('已删除')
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
  icon: string
  iconColor: string
  raw: any
}

// 获取分类/类型标签
function getCategoryLabel(category: string): string {
  return EXPENSE_CATEGORIES.find(c => c.value === category)?.label || category
}

function getEventLabel(type: string): string {
  return EVENT_TYPES.find(t => t.value === type)?.label || type
}

const allRecords = computed<UnifiedRecord[]>(() => {
  const records: UnifiedRecord[] = []

  // 体重记录
  weightStore.sortedRecords.value.forEach(w => {
    records.push({
      id: w.id,
      type: 'weight',
      date: w.date,
      title: `体重: ${w.weight} kg`,
      subtitle: w.notes || '',
      value: `${w.weight} kg`,
      icon: '⚖️',
      iconColor: '#10b981',
      raw: w,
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
      value: `¥${e.amount}`,
      icon: '💰',
      iconColor: '#8b5cf6',
      raw: e,
    })
  })

  // 事件记录
  eventsStore.sortedRecords.value.forEach(e => {
    records.push({
      id: e.id,
      type: 'event',
      date: e.date,
      title: e.description,
      subtitle: getEventLabel(e.record_type),
      value: '',
      icon: '📋',
      iconColor: '#3b82f6',
      raw: e,
    })
  })

  // 按日期排序
  records.sort((a, b) => b.date.localeCompare(a.date))
  return records
})

// 筛选后的记录
const filteredRecords = computed(() => {
  if (!selectedType.value) return allRecords.value
  return allRecords.value.filter(r => r.type === selectedType.value)
})

// 按日期分组
const groupedRecords = computed(() => {
  const groups: Record<string, UnifiedRecord[]> = {}
  filteredRecords.value.forEach(record => {
    const dateKey = record.date.split('T')[0]
    if (!groups[dateKey]) {
      groups[dateKey] = []
    }
    groups[dateKey].push(record)
  })
  return Object.entries(groups).map(([date, records]) => ({ date, records }))
})

// 统计卡片配置
const stats = computed(() => [
  {
    type: 'weight',
    icon: '⚖️',
    label: '体重',
    value: weightStore.count.value,
    color: '#10b981',
  },
  {
    type: 'expense',
    icon: '💰',
    label: '花费',
    value: expensesStore.count.value,
    color: '#8b5cf6',
  },
  {
    type: 'event',
    icon: '📋',
    label: '事件',
    value: eventsStore.count.value,
    color: '#3b82f6',
  },
])
</script>

<template>
  <div class="details-page">
    <!-- 固定顶部栏 -->
    <div class="fixed-toolbar">
      <div class="stats-row">
        <div
          v-for="stat in stats"
          :key="stat.type"
          class="stats-card"
          :class="{ active: selectedType === stat.type }"
          @click="toggleType(stat.type)"
        >
          <div class="stats-icon" :style="{ background: stat.color + '15', color: stat.color }">
            {{ stat.icon }}
          </div>
          <div class="stats-content">
            <span class="stats-value">{{ stat.value }}</span>
            <span class="stats-label">{{ stat.label }}</span>
          </div>
        </div>
        <a-dropdown>
          <a-button type="primary" class="add-btn">
            <PlusOutlined />
          </a-button>
          <template #overlay>
            <a-menu @click="({ key }) => openAddForm(key as any)">
              <a-menu-item key="weight">
                <span>⚖️ 记录体重</span>
              </a-menu-item>
              <a-menu-item key="expense">
                <span>💰 记录花费</span>
              </a-menu-item>
              <a-menu-item key="event">
                <span>📋 记录事件</span>
              </a-menu-item>
            </a-menu>
          </template>
        </a-dropdown>
      </div>
    </div>

    <!-- 滚动记录列表 -->
    <div class="scroll-container">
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
            @edit="openEditForm(record.raw, record.type)"
            @delete="handleDelete(record.raw, record.type)"
          />
        </RecordList>
      </div>

      <a-empty v-if="filteredRecords.length === 0" description="暂无记录" />
    </div>

    <!-- 记录表单 -->
    <RecordForm
      v-model:open="formOpen"
      :edit-record="editRecord"
      :edit-type="editType"
      :default-type="formDefaultType"
      @saved="formOpen = false"
    />
  </div>
</template>

<style scoped>
.details-page {
  display: flex;
  flex-direction: column;
  min-height: 100%;
}

.fixed-toolbar {
  position: sticky;
  top: -24px;
  z-index: 10;
  background: var(--color-bg);
  margin: -24px -24px var(--space-md) -24px;
  padding: var(--space-md) 24px;
  border-bottom: 1px solid var(--color-border);
}

@media (max-width: 768px) {
  .fixed-toolbar {
    top: -16px;
    margin: -16px -16px var(--space-md) -16px;
    padding: var(--space-md) 16px;
  }
}

.stats-row {
  display: flex;
  gap: var(--space-sm);
  align-items: center;
}

.stats-card {
  flex: 1;
  display: flex;
  align-items: center;
  gap: var(--space-sm);
  padding: var(--space-sm) var(--space-md);
  background: var(--color-bg-elevated);
  border-radius: var(--radius-md);
  border: 2px solid transparent;
  cursor: pointer;
  transition: all var(--duration-fast);
}

.stats-card:hover {
  opacity: 0.9;
}

.stats-card.active {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.stats-icon {
  width: 36px;
  height: 36px;
  border-radius: var(--radius-md);
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 18px;
  flex-shrink: 0;
}

.stats-content {
  flex: 1;
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.stats-value {
  font-size: var(--font-size-lg);
  font-weight: 600;
  color: var(--color-text);
  line-height: 1.2;
}

.stats-label {
  font-size: var(--font-size-xs);
  color: var(--color-text-tertiary);
}

.add-btn {
  width: 44px;
  height: 44px;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.scroll-container {
  flex: 1;
  overflow-y: auto;
  padding: var(--space-md) 0;
}

.record-group {
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
  margin-bottom: var(--space-lg);
}

.group-date {
  font-size: var(--font-size-sm);
  font-weight: 500;
  color: var(--color-text-secondary);
  padding-left: var(--space-sm);
}
</style>
