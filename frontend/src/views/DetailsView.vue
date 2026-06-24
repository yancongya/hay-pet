<script setup lang="ts">
import { ref, computed } from 'vue'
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
  Plus,
  Calendar,
  PawPrint,
} from 'lucide-vue-next'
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
  icon: Component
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
      icon: Scale,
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
      icon: DollarSign,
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
      icon: ClipboardList,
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
    icon: Scale,
    label: '体重',
    value: weightStore.count.value,
    color: '#10b981',
  },
  {
    type: 'expense',
    icon: DollarSign,
    label: '花费',
    value: expensesStore.count.value,
    color: '#8b5cf6',
  },
  {
    type: 'event',
    icon: ClipboardList,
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
          class="filter-card al-icon-wrapper"
          :class="{ active: selectedType === stat.type }"
          @click="toggleType(stat.type)"
        >
          <component :is="stat.icon" :size="22" :stroke-width="2" class="filter-icon" />
          <div class="filter-content">
            <span class="filter-count">{{ stat.value }}</span>
            <span class="filter-label">{{ stat.label }}</span>
          </div>
        </div>
        <a-dropdown>
          <a-button type="primary" class="add-btn">
            <Plus :size="20" :stroke-width="2.5" />
          </a-button>
          <template #overlay>
            <a-menu @click="({ key }) => openAddForm(key as any)">
              <a-menu-item key="weight">
                <Scale :size="16" />
                <span style="margin-left: 8px">记录体重</span>
              </a-menu-item>
              <a-menu-item key="expense">
                <DollarSign :size="16" />
                <span style="margin-left: 8px">记录花费</span>
              </a-menu-item>
              <a-menu-item key="event">
                <ClipboardList :size="16" />
                <span style="margin-left: 8px">记录事件</span>
              </a-menu-item>
            </a-menu>
          </template>
        </a-dropdown>
      </div>
    </div>

    <!-- 滚动记录列表 -->
    <div class="scroll-container">
      <div v-for="group in groupedRecords" :key="group.date" class="record-group">
        <div class="group-date">
          <Calendar :size="14" />
          {{ group.date }}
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
            @edit="openEditForm(record.raw, record.type)"
            @delete="handleDelete(record.raw, record.type)"
          />
        </RecordList>
      </div>

      <div v-if="filteredRecords.length === 0" class="empty-state">
        <div class="empty-icon-wrapper">
          <PawPrint :size="64" :stroke-width="1.5" class="empty-icon" />
        </div>
        <p class="empty-text">暂无记录</p>
        <p class="empty-hint">点击上方 + 按钮添加第一条记录</p>
      </div>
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
  height: 100%;
}

.fixed-toolbar {
  position: sticky;
  top: -24px;
  z-index: 10;
  background: var(--color-bg, #faf9f7);
  margin: -24px -24px 16px -24px;
  padding: 16px 24px;
  border-bottom: 2px dashed var(--color-border, #f0ebe3);
}

@media (max-width: 768px) {
  .fixed-toolbar {
    top: -16px;
    margin: -16px -16px 16px -16px;
    padding: 12px 16px;
  }
}

.stats-row {
  display: flex;
  gap: 10px;
  align-items: center;
}

.filter-card {
  flex: 1;
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 12px 14px;
  background: var(--color-bg-elevated, #ffffff);
  border-radius: var(--radius-lg, 20px);
  border: 2px solid var(--color-border, #f0ebe3);
  cursor: pointer;
  transition: all var(--duration-normal, 0.3s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
}

.filter-card:hover {
  border-color: var(--color-primary-border, #ffcba4);
  transform: translateY(-2px);
}

.filter-card.active {
  border-color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
  box-shadow: 0 4px 12px rgba(255, 140, 66, 0.2);
}

.filter-icon {
  color: var(--color-text-tertiary, #b2bec3);
  transition: transform var(--duration-fast, 0.2s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
}

.filter-card:hover .filter-icon {
  transform: scale(1.15) rotate(-5deg);
  color: var(--color-primary, #ff8c42);
}

.filter-card.active .filter-icon {
  transform: scale(1.2);
  color: var(--color-primary, #ff8c42);
}

.filter-content {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.filter-count {
  font-size: 18px;
  font-weight: 800;
  color: var(--color-text, #2d3436);
  line-height: 1.2;
}

.filter-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-tertiary, #b2bec3);
}

.add-btn {
  width: 48px;
  height: 48px;
  border-radius: var(--radius-lg, 20px);
  flex-shrink: 0;
  display: flex;
  align-items: center;
  justify-content: center;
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
  color: var(--color-text-secondary, #636e72);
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
  color: var(--color-text-tertiary, #b2bec3);
}

@keyframes float {
  0%, 100% { transform: translateY(0); }
  50% { transform: translateY(-10px); }
}

.empty-text {
  font-size: 18px;
  font-weight: 700;
  color: var(--color-text, #2d3436);
  margin: 0 0 8px 0;
}

.empty-hint {
  font-size: 14px;
  color: var(--color-text-tertiary, #b2bec3);
  margin: 0;
}
</style>
