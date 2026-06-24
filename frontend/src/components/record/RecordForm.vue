<script setup lang="ts">
import { ref, computed, watch, onMounted } from 'vue'
import { message } from 'ant-design-vue'
import { useWeightStore, WeightRecord } from '@/stores/weight'
import { useExpensesStore, ExpenseRecord } from '@/stores/expenses'
import { useEventsStore, EventRecord } from '@/stores/events'
import { usePhotosStore } from '@/stores/photos'
import { EXPENSE_CATEGORIES, EVENT_TYPES } from '@/mock/data'
import ImageUpload from './ImageUpload.vue'
import {
  Scale, DollarSign, ClipboardList, X,
  UtensilsCrossed, Stethoscope, Scissors, Package, MoreHorizontal,
  Syringe, HeartPulse, Bug, Thermometer
} from 'lucide-vue-next'

type RecordType = 'weight' | 'expense' | 'event'

interface Props {
  /** 是否显示 */
  open: boolean
  /** 编辑的记录 */
  editRecord?: any
  /** 编辑的记录类型 */
  editType?: RecordType
  /** 默认类型 */
  defaultType?: RecordType
}

const props = withDefaults(defineProps<Props>(), {
  defaultType: 'weight',
})

const emit = defineEmits<{
  'update:open': [value: boolean]
  saved: []
}>()

// Store
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()
const photosStore = usePhotosStore()

// 当前类型
const activeType = ref<RecordType>(props.defaultType)

// 表单数据
const formData = ref({
  // 体重
  weight: null as number | null,
  weightUnit: 'kg' as 'kg' | 'g',
  // 花费
  amount: null as number | null,
  category: '',
  // 事件
  eventType: '',
  nextDueDate: '',
  // 公共
  date: '',
  notes: '',
  images: [] as string[],
})

// 编辑模式
const isEditing = computed(() => !!props.editRecord)
const dialogTitle = computed(() => {
  if (isEditing.value) return '编辑记录'
  const titles: Record<RecordType, string> = {
    weight: '记录体重',
    expense: '记录花费',
    event: '记录事件',
  }
  return titles[activeType.value]
})

// 类型 Tab 选项
const typeTabs = [
  { key: 'weight', label: '体重', icon: Scale },
  { key: 'expense', label: '花费', icon: DollarSign },
  { key: 'event', label: '事件', icon: ClipboardList },
]

// 分类选项 - Lucide 图标映射
const expenseCategories = [
  { value: 'food', label: '食品', icon: UtensilsCrossed },
  { value: 'medical', label: '医疗', icon: Stethoscope },
  { value: 'grooming', label: '洗护', icon: Scissors },
  { value: 'toys', label: '玩具', icon: MoreHorizontal },
  { value: 'supplies', label: '用品', icon: Package },
  { value: 'other', label: '其他', icon: MoreHorizontal },
]

const eventTypes = [
  { value: 'vaccination', label: '疫苗', icon: Syringe },
  { value: 'checkup', label: '体检', icon: Stethoscope },
  { value: 'deworming', label: '驱虫', icon: Bug },
  { value: 'illness', label: '疾病', icon: HeartPulse },
  { value: 'surgery', label: '手术', icon: Thermometer },
  { value: 'other', label: '其他', icon: MoreHorizontal },
]

// 初始化表单
function initForm() {
  const now = new Date()
  const dateStr = now.toISOString().slice(0, 16) // YYYY-MM-DDTHH:mm

  if (props.editRecord && props.editType) {
    // 编辑模式
    activeType.value = props.editType
    const record = props.editRecord

    formData.value = {
      weight: record.weight ?? null,
      weightUnit: record.unit || 'kg',
      amount: record.amount ?? null,
      category: record.category || '',
      eventType: record.record_type || '',
      nextDueDate: record.next_due_date || '',
      date: record.date ? record.date.slice(0, 16) : dateStr,
      notes: record.notes || record.description || '',
      images: record.images || [],
    }
  } else {
    // 新增模式
    formData.value = {
      weight: null,
      weightUnit: 'kg',
      amount: null,
      category: '',
      eventType: '',
      nextDueDate: '',
      date: dateStr,
      notes: '',
      images: [],
    }
  }
}

// 监听 open 变化
watch(() => props.open, (val) => {
  if (val) initForm()
})

// 监听 editRecord 变化
watch(() => props.editRecord, () => {
  if (props.open) initForm()
})

// 切换类型
function handleTypeChange(type: RecordType) {
  if (isEditing.value) return // 编辑模式不允许切换类型
  activeType.value = type
}

// 表单验证
function validate(): boolean {
  if (!formData.value.date) {
    message.warning('请选择日期时间')
    return false
  }

  if (activeType.value === 'weight') {
    if (!formData.value.weight || formData.value.weight <= 0) {
      message.warning('请输入有效的体重值')
      return false
    }
  } else if (activeType.value === 'expense') {
    if (!formData.value.amount || formData.value.amount <= 0) {
      message.warning('请输入有效的金额')
      return false
    }
    if (!formData.value.category) {
      message.warning('请选择花费分类')
      return false
    }
  } else if (activeType.value === 'event') {
    if (!formData.value.eventType) {
      message.warning('请选择事件类型')
      return false
    }
  }

  return true
}

// 保存
async function handleSave() {
  if (!validate()) return

  const baseData = {
    date: formData.value.date,
    notes: formData.value.notes,
    images: formData.value.images,
  }

  let success = false

  if (activeType.value === 'weight') {
    if (isEditing.value) {
      const result = await weightStore.updateRecord(props.editRecord.id, {
        ...baseData,
        weight: formData.value.weight!,
        unit: formData.value.weightUnit,
      })
      success = !!result
    } else {
      const result = await weightStore.addRecord({
        ...baseData,
        weight: formData.value.weight!,
        unit: formData.value.weightUnit,
      } as any)
      success = !!result
    }
  } else if (activeType.value === 'expense') {
    if (isEditing.value) {
      const result = await expensesStore.updateRecord(props.editRecord.id, {
        ...baseData,
        amount: formData.value.amount!,
        category: formData.value.category,
        description: formData.value.notes,
      })
      success = !!result
    } else {
      const result = await expensesStore.addRecord({
        ...baseData,
        amount: formData.value.amount!,
        category: formData.value.category,
        description: formData.value.notes,
      } as any)
      success = !!result
    }
  } else if (activeType.value === 'event') {
    if (isEditing.value) {
      const result = await eventsStore.updateRecord(props.editRecord.id, {
        ...baseData,
        record_type: formData.value.eventType,
        description: formData.value.notes,
        next_due_date: formData.value.nextDueDate || undefined,
      })
      success = !!result
    } else {
      const result = await eventsStore.addRecord({
        ...baseData,
        record_type: formData.value.eventType,
        description: formData.value.notes,
        next_due_date: formData.value.nextDueDate || undefined,
      } as any)
      success = !!result
    }
  }

  if (success) {
    // 同步图片到相册
    if (formData.value.images.length > 0) {
      await photosStore.syncFromRecord({
        record_id: isEditing.value ? props.editRecord.id : `new-${Date.now()}`,
        record_type: activeType.value,
        images: formData.value.images,
      })
    }

    message.success(isEditing.value ? '记录已更新' : '记录已保存')
    emit('update:open', false)
    emit('saved')
  } else {
    message.error('保存失败')
  }
}

// 取消
function handleCancel() {
  emit('update:open', false)
}
</script>

<template>
  <a-modal
    :open="open"
    :title="dialogTitle"
    :width="520"
    @cancel="handleCancel"
    :footer="null"
    centered
    :closable="false"
    class="record-modal"
  >
    <div class="record-form">
      <!-- Header -->
      <div class="modal-header">
        <h3 class="modal-title">{{ dialogTitle }}</h3>
        <button class="close-btn" @click="handleCancel">
          <X :size="20" :stroke-width="2" />
        </button>
      </div>

      <!-- 类型 TabBar -->
      <div class="type-tabs">
        <div
          v-for="tab in typeTabs"
          :key="tab.key"
          class="type-tab"
          :class="{ active: activeType === tab.key, disabled: isEditing }"
          @click="handleTypeChange(tab.key as RecordType)"
        >
          <component :is="tab.icon" :size="16" :stroke-width="2" class="tab-icon" />
          <span class="tab-label">{{ tab.label }}</span>
        </div>
      </div>

      <!-- 表单内容 -->
      <div class="form-content">
        <!-- 体重字段 -->
        <template v-if="activeType === 'weight'">
          <div class="weight-input-area">
            <label class="form-label">体重</label>
            <div class="weight-input-row">
              <a-input-number
                v-model:value="formData.weight"
                :precision="1"
                :step="0.1"
                :min="0"
                placeholder="0.0"
                class="weight-input"
              />
              <a-select v-model:value="formData.weightUnit" class="unit-select">
                <a-select-option value="kg">kg</a-select-option>
                <a-select-option value="g">g</a-select-option>
              </a-select>
            </div>
          </div>
        </template>

        <!-- 花费字段 -->
        <template v-if="activeType === 'expense'">
          <div class="amount-display">
            <span class="currency-symbol">¥</span>
            <a-input-number
              v-model:value="formData.amount"
              :precision="2"
              :step="0.1"
              :min="0"
              placeholder="0.00"
              class="amount-input"
            />
          </div>
          <div class="form-row full-width">
            <label class="form-label">分类</label>
            <div class="category-grid">
              <div
                v-for="cat in expenseCategories"
                :key="cat.value"
                class="category-cell"
                :class="{ selected: formData.category === cat.value }"
                @click="formData.category = cat.value"
              >
                <div class="category-circle">
                  <component :is="cat.icon" :size="22" :stroke-width="2" />
                </div>
                <span class="category-label">{{ cat.label }}</span>
              </div>
            </div>
          </div>
        </template>

        <!-- 事件字段 -->
        <template v-if="activeType === 'event'">
          <div class="form-row full-width">
            <label class="form-label">事件类型</label>
            <div class="category-grid">
              <div
                v-for="evt in eventTypes"
                :key="evt.value"
                class="category-cell"
                :class="{ selected: formData.eventType === evt.value }"
                @click="formData.eventType = evt.value"
              >
                <div class="category-circle">
                  <component :is="evt.icon" :size="22" :stroke-width="2" />
                </div>
                <span class="category-label">{{ evt.label }}</span>
              </div>
            </div>
          </div>
          <div class="form-row full-width">
            <label class="form-label">下次日期</label>
            <a-input
              v-model:value="formData.nextDueDate"
              type="date"
              placeholder="可选，设置提醒日期"
              class="input-full"
            />
          </div>
        </template>

        <!-- 公共字段: 日期时间 + 备注 (grid) -->
        <div class="form-row full-width">
          <label class="form-label">日期时间</label>
          <a-input
            v-model:value="formData.date"
            type="datetime-local"
            class="input-full"
          />
        </div>

        <div class="form-row full-width">
          <label class="form-label">备注</label>
          <a-textarea
            v-model:value="formData.notes"
            placeholder="输入备注信息（可选）"
            :rows="3"
            class="input-full"
          />
        </div>

        <div class="form-row full-width">
          <label class="form-label">图片</label>
          <ImageUpload v-model="formData.images" :max-count="3" />
        </div>
      </div>

      <!-- 底部按钮 -->
      <div class="form-footer">
        <a-button class="btn-cancel" @click="handleCancel">取消</a-button>
        <a-button type="primary" class="btn-save" @click="handleSave">
          {{ isEditing ? '更新' : '保存' }}
        </a-button>
      </div>
    </div>
  </a-modal>
</template>

<style scoped>
.record-form {
  display: flex;
  flex-direction: column;
  gap: 0;
}

/* Modal header */
.modal-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px 20px;
  border-bottom: 1.5px solid var(--color-border);
}

.modal-title {
  margin: 0;
  font-size: var(--font-size-lg);
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.close-btn {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 32px;
  height: 32px;
  border-radius: var(--sketch-radius-sm);
  border: none;
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast);
}

.close-btn:hover {
  background: var(--color-bg);
  color: var(--color-text);
}

/* 类型 TabBar */
.type-tabs {
  display: flex;
  gap: 6px;
  padding: 8px 20px;
  background: var(--color-bg);
  border-bottom: 1.5px solid var(--color-border);
}

.type-tab {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 10px 12px;
  border-radius: var(--sketch-radius-sm);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  font-size: var(--font-size-sm);
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
  border: 1.5px solid transparent;
}

.type-tab:hover:not(.disabled) {
  background: var(--color-bg-elevated);
  color: var(--color-text);
  transform: translateY(-1px);
}

.type-tab.active {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  font-weight: 600;
  border: 1.5px solid var(--color-primary-border);
  box-shadow: var(--sketch-shadow);
}

.type-tab.disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.tab-icon {
  transition: transform var(--duration-fast) var(--ease-bounce);
}

.type-tab:hover:not(.disabled) .tab-icon {
  transform: scale(1.1);
}

.type-tab.active .tab-icon {
  color: var(--color-primary);
}

/* 表单内容 */
.form-content {
  display: flex;
  flex-direction: column;
  gap: var(--space-md);
  padding: 20px;
  max-height: 60vh;
  overflow-y: auto;
}

.form-row {
  display: flex;
  flex-direction: column;
  gap: var(--space-xs);
}

.form-label {
  font-size: var(--font-size-sm);
  font-weight: 600;
  color: var(--color-text);
  margin-bottom: 4px;
}

.input-full {
  width: 100%;
}

/* 体重输入区域 - 大号显示 */
.weight-input-area {
  display: flex;
  flex-direction: column;
  gap: var(--space-xs);
}

.weight-input-row {
  display: flex;
  gap: var(--space-sm);
  align-items: center;
}

.weight-input {
  flex: 1;
}

.weight-input :deep(.ant-input-number-input) {
  font-size: var(--font-size-2xl);
  font-weight: 700;
  font-family: var(--font-handwrite);
  text-align: center;
  height: 56px;
  line-height: 56px;
}

.unit-select {
  width: 80px !important;
}

/* 花费金额显示 */
.amount-display {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 12px 0;
}

.currency-symbol {
  font-size: var(--font-size-2xl);
  font-weight: 700;
  color: var(--color-primary);
  font-family: var(--font-handwrite);
}

.amount-input {
  flex: 0 1 200px;
}

.amount-input :deep(.ant-input-number-input) {
  font-size: var(--font-size-2xl);
  font-weight: 700;
  font-family: var(--font-handwrite);
  text-align: center;
  height: 56px;
  line-height: 56px;
}

/* 分类网格 */
.category-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 10px;
}

@media (min-width: 768px) {
  .category-grid {
    grid-template-columns: repeat(6, 1fr);
  }
}

.category-cell {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  cursor: pointer;
  padding: 8px 4px;
  border-radius: var(--sketch-radius-sm);
  transition: all var(--duration-fast);
}

.category-cell:hover {
  background: var(--color-bg);
}

.category-circle {
  width: 56px;
  height: 56px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.2s;
}

.category-cell.selected .category-circle {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  box-shadow: 0 0 0 2px var(--color-primary);
}

.category-cell:not(.selected) .category-circle {
  background: var(--color-bg);
  color: var(--color-text-secondary);
}

.category-label {
  font-size: var(--font-size-xs);
  font-weight: 600;
  color: var(--color-text);
}

.category-cell.selected .category-label {
  color: var(--color-primary);
}

.full-width {
  grid-column: 1 / -1;
}

/* 底部按钮 */
.form-footer {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-sm);
  padding: 16px 20px;
  border-top: 1.5px solid var(--color-border);
}

.btn-cancel {
  border-radius: var(--sketch-radius-sm);
  font-family: var(--font-handwrite);
}

.btn-save {
  border-radius: var(--sketch-radius-sm);
  font-family: var(--font-handwrite);
  font-weight: 600;
}

/* 覆盖全局 modal 样式 */
:deep(.ant-modal-content) {
  border-radius: 16px !important;
  padding: 0 !important;
  border: 2px solid var(--color-border) !important;
  overflow: hidden;
}

:deep(.ant-modal-body) {
  padding: 0;
}
</style>
