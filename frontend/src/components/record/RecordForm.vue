<script setup lang="ts">
import { ref, computed, watch } from 'vue'
import { message } from 'ant-design-vue'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { usePhotosStore } from '@/stores/photos'
import ImageUpload from './ImageUpload.vue'
import {
  Scale, DollarSign, ClipboardList, X,
  UtensilsCrossed, Stethoscope, Scissors, Package, MoreHorizontal,
  Syringe, HeartPulse, Bug, Thermometer, PawPrint,
} from 'lucide-vue-next'

type RecordType = 'weight' | 'expense' | 'event'

interface Props {
  open: boolean
  editRecord?: any
  editType?: RecordType
  defaultType?: RecordType
}

const props = withDefaults(defineProps<Props>(), {
  defaultType: 'weight',
})

const emit = defineEmits<{
  'update:open': [value: boolean]
  saved: []
}>()

const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()
const photosStore = usePhotosStore()

const activeType = ref<RecordType>(props.defaultType)

const formData = ref({
  weight: null as number | null,
  weightUnit: 'kg' as 'kg' | 'g',
  amount: null as number | null,
  category: '',
  eventType: '',
  nextDueDate: '',
  date: '',
  notes: '',
  images: [] as string[],
})

const isEditing = computed(() => !!props.editRecord)
const dialogTitle = computed(() => {
  if (isEditing.value) return '编辑记录'
  const titles: Record<RecordType, string> = { weight: '记录体重', expense: '记录花费', event: '记录事件' }
  return titles[activeType.value]
})

const typeTabs = [
  { key: 'weight', label: '体重', icon: Scale },
  { key: 'expense', label: '花费', icon: DollarSign },
  { key: 'event', label: '事件', icon: ClipboardList },
]

const expenseCategories = [
  { value: 'food', label: '食品', icon: UtensilsCrossed, color: '#f59e0b' },
  { value: 'medical', label: '医疗', icon: Stethoscope, color: '#ef4444' },
  { value: 'grooming', label: '洗护', icon: Scissors, color: '#8b5cf6' },
  { value: 'toys', label: '玩具', icon: PawPrint, color: '#10b981' },
  { value: 'supplies', label: '用品', icon: Package, color: '#3b82f6' },
  { value: 'other', label: '其他', icon: MoreHorizontal, color: '#636e72' },
]

const eventTypes = [
  { value: 'vaccination', label: '疫苗', icon: Syringe, color: '#3b82f6' },
  { value: 'checkup', label: '体检', icon: Stethoscope, color: '#10b981' },
  { value: 'deworming', label: '驱虫', icon: Bug, color: '#f59e0b' },
  { value: 'illness', label: '疾病', icon: HeartPulse, color: '#ef4444' },
  { value: 'surgery', label: '手术', icon: Thermometer, color: '#8b5cf6' },
  { value: 'other', label: '其他', icon: MoreHorizontal, color: '#636e72' },
]

function initForm() {
  const dateStr = new Date().toISOString().slice(0, 16)
  if (props.editRecord && props.editType) {
    activeType.value = props.editType
    const r = props.editRecord
    formData.value = {
      weight: r.weight ?? null, weightUnit: r.unit || 'kg',
      amount: r.amount ?? null, category: r.category || '',
      eventType: r.record_type || '', nextDueDate: r.next_due_date || '',
      date: r.date ? r.date.slice(0, 16) : dateStr,
      notes: r.notes || r.description || '', images: r.images || [],
    }
  } else {
    formData.value = { weight: null, weightUnit: 'kg', amount: null, category: '', eventType: '', nextDueDate: '', date: dateStr, notes: '', images: [] }
  }
}

watch(() => props.open, (val) => { if (val) initForm() })
watch(() => props.editRecord, () => { if (props.open) initForm() })

function handleTypeChange(type: RecordType) {
  if (!isEditing.value) activeType.value = type
}

function validate(): boolean {
  if (!formData.value.date) { message.warning('请选择日期时间'); return false }
  if (activeType.value === 'weight') {
    if (!formData.value.weight || formData.value.weight <= 0) { message.warning('请输入有效的体重值'); return false }
  } else if (activeType.value === 'expense') {
    if (!formData.value.amount || formData.value.amount <= 0) { message.warning('请输入有效的金额'); return false }
    if (!formData.value.category) { message.warning('请选择花费分类'); return false }
  } else if (activeType.value === 'event') {
    if (!formData.value.eventType) { message.warning('请选择事件类型'); return false }
  }
  return true
}

async function handleSave() {
  if (!validate()) return
  const baseData = { date: formData.value.date, notes: formData.value.notes, images: formData.value.images }
  let success = false

  if (activeType.value === 'weight') {
    if (isEditing.value) {
      success = !!(await weightStore.updateRecord(props.editRecord.id, { ...baseData, weight: formData.value.weight!, unit: formData.value.weightUnit }))
    } else {
      success = !!(await weightStore.addRecord({ ...baseData, weight: formData.value.weight!, unit: formData.value.weightUnit } as any))
    }
  } else if (activeType.value === 'expense') {
    if (isEditing.value) {
      success = !!(await expensesStore.updateRecord(props.editRecord.id, { ...baseData, amount: formData.value.amount!, category: formData.value.category, description: formData.value.notes }))
    } else {
      success = !!(await expensesStore.addRecord({ ...baseData, amount: formData.value.amount!, category: formData.value.category, description: formData.value.notes } as any))
    }
  } else if (activeType.value === 'event') {
    if (isEditing.value) {
      success = !!(await eventsStore.updateRecord(props.editRecord.id, { ...baseData, record_type: formData.value.eventType, description: formData.value.notes, next_due_date: formData.value.nextDueDate || undefined }))
    } else {
      success = !!(await eventsStore.addRecord({ ...baseData, record_type: formData.value.eventType, description: formData.value.notes, next_due_date: formData.value.nextDueDate || undefined } as any))
    }
  }

  if (success) {
    if (formData.value.images.length > 0) {
      await photosStore.syncFromRecord({ record_id: isEditing.value ? props.editRecord.id : `new-${Date.now()}`, record_type: activeType.value, images: formData.value.images })
    }
    message.success(isEditing.value ? '记录已更新' : '记录已保存')
    emit('update:open', false)
    emit('saved')
  } else {
    message.error('保存失败')
  }
}

function handleCancel() { emit('update:open', false) }
</script>

<template>
  <Teleport to="body">
    <Transition name="modal">
      <div v-if="open" class="tx-overlay" @click.self="handleCancel">
        <div class="tx-dialog">
          <!-- Header -->
          <div class="tx-header">
            <h3 class="tx-title">{{ dialogTitle }}</h3>
            <button class="tx-close" @click="handleCancel">
              <X :size="18" :stroke-width="2" />
            </button>
          </div>

          <!-- Scrollable Body -->
          <div class="tx-body">
            <!-- Type Tabs -->
            <div class="tx-type-tabs">
              <button
                v-for="tab in typeTabs"
                :key="tab.key"
                class="tx-type-tab"
                :class="{ active: activeType === tab.key }"
                :disabled="isEditing"
                @click="handleTypeChange(tab.key as RecordType)"
              >
                <component :is="tab.icon" :size="15" :stroke-width="2" />
                <span>{{ tab.label }}</span>
              </button>
            </div>

            <!-- Form Grid -->
            <div class="tx-form-grid">
              <!-- Weight -->
              <template v-if="activeType === 'weight'">
                <div class="tx-field">
                  <label class="tx-label">体重</label>
                  <div class="tx-amount-row">
                    <a-input-number
                      v-model:value="formData.weight"
                      :precision="1" :step="0.1" :min="0"
                      placeholder="0.0"
                      class="tx-amount-input"
                    />
                    <a-select v-model:value="formData.weightUnit" class="tx-unit-select">
                      <a-select-option value="kg">kg</a-select-option>
                      <a-select-option value="g">g</a-select-option>
                    </a-select>
                  </div>
                </div>
              </template>

              <!-- Expense -->
              <template v-if="activeType === 'expense'">
                <div class="tx-field tx-field-full">
                  <label class="tx-label">金额</label>
                  <div class="tx-big-amount">
                    <span class="tx-currency">¥</span>
                    <a-input-number
                      v-model:value="formData.amount"
                      :precision="2" :step="1" :min="0"
                      placeholder="0.00"
                      class="tx-big-input"
                    />
                  </div>
                </div>
                <div class="tx-field tx-field-full">
                  <label class="tx-label">分类</label>
                  <div class="tx-category-grid">
                    <button
                      v-for="cat in expenseCategories"
                      :key="cat.value"
                      class="tx-cat-cell"
                      :class="{ selected: formData.category === cat.value }"
                      type="button"
                      @click="formData.category = cat.value"
                    >
                      <div class="tx-cat-circle" :style="formData.category === cat.value ? { background: cat.color + '18', color: cat.color, boxShadow: `0 0 0 2px ${cat.color}` } : {}">
                        <component :is="cat.icon" :size="22" :stroke-width="2" />
                      </div>
                      <span class="tx-cat-label">{{ cat.label }}</span>
                    </button>
                  </div>
                </div>
              </template>

              <!-- Event -->
              <template v-if="activeType === 'event'">
                <div class="tx-field tx-field-full">
                  <label class="tx-label">事件类型</label>
                  <div class="tx-category-grid">
                    <button
                      v-for="evt in eventTypes"
                      :key="evt.value"
                      class="tx-cat-cell"
                      :class="{ selected: formData.eventType === evt.value }"
                      type="button"
                      @click="formData.eventType = evt.value"
                    >
                      <div class="tx-cat-circle" :style="formData.eventType === evt.value ? { background: evt.color + '18', color: evt.color, boxShadow: `0 0 0 2px ${evt.color}` } : {}">
                        <component :is="evt.icon" :size="22" :stroke-width="2" />
                      </div>
                      <span class="tx-cat-label">{{ evt.label }}</span>
                    </button>
                  </div>
                </div>
                <div class="tx-field">
                  <label class="tx-label">下次日期</label>
                  <a-input v-model:value="formData.nextDueDate" type="date" class="tx-input" />
                </div>
              </template>

              <!-- Common fields -->
              <div class="tx-field">
                <label class="tx-label">日期时间</label>
                <a-input v-model:value="formData.date" type="datetime-local" class="tx-input" />
              </div>

              <div class="tx-field tx-field-full">
                <label class="tx-label">备注</label>
                <a-textarea v-model:value="formData.notes" placeholder="可选" :rows="2" class="tx-input" />
              </div>

              <div class="tx-field tx-field-full">
                <label class="tx-label">图片</label>
                <ImageUpload v-model="formData.images" :max-count="3" />
              </div>
            </div>
          </div>

          <!-- Footer -->
          <div class="tx-footer">
            <button class="tx-btn tx-btn-cancel" @click="handleCancel">取消</button>
            <button class="tx-btn tx-btn-save" @click="handleSave">
              {{ isEditing ? '更新' : '保存' }}
            </button>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
/* === Overlay === */
.tx-overlay {
  position: fixed;
  inset: 0;
  z-index: 1000;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.4);
  backdrop-filter: blur(2px);
  padding: 16px;
}

/* === Dialog === */
.tx-dialog {
  width: 100%;
  max-width: 520px;
  max-height: 85vh;
  display: flex;
  flex-direction: column;
  background: var(--color-bg-elevated);
  border-radius: 16px;
  border: 1.5px solid var(--color-border);
  box-shadow: 0 20px 60px rgba(0, 0, 0, 0.15);
  overflow: hidden;
  font-family: var(--font-handwrite);
}

/* === Header === */
.tx-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px 20px;
  border-bottom: 1px solid var(--color-border);
  flex-shrink: 0;
}

.tx-title {
  margin: 0;
  font-size: 16px;
  font-weight: 700;
  color: var(--color-text);
}

.tx-close {
  width: 32px;
  height: 32px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 8px;
  border: none;
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all 0.15s;
}
.tx-close:hover {
  background: var(--color-bg);
  color: var(--color-text);
}

/* === Body === */
.tx-body {
  flex: 1;
  overflow-y: auto;
  padding: 0 20px 20px;
}

/* === Type Tabs === */
.tx-type-tabs {
  display: flex;
  gap: 4px;
  padding: 6px 0 16px;
  border-bottom: 1px solid var(--color-border);
  margin: 0 -20px 16px;
  padding: 6px 20px 16px;
}

.tx-type-tab {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 8px;
  border-radius: 10px;
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: 1.5px solid transparent;
  cursor: pointer;
  transition: all 0.2s;
  font-family: var(--font-handwrite);
}
.tx-type-tab:hover:not(:disabled) {
  background: var(--color-bg);
  color: var(--color-text);
}
.tx-type-tab.active {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border-color: var(--color-primary-border);
}
.tx-type-tab:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

/* === Form Grid === */
.tx-form-grid {
  display: flex;
  flex-direction: column;
  gap: 14px;
}

.tx-field {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.tx-field-full {
  grid-column: 1 / -1;
}

.tx-label {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
}

.tx-input {
  width: 100%;
  height: 40px;
  border-radius: 10px;
  font-family: var(--font-handwrite);
}

:deep(.tx-input.ant-input),
:deep(.tx-input textarea) {
  border-radius: 10px;
  border: 1.5px solid var(--color-border);
  font-family: var(--font-handwrite);
}
:deep(.tx-input:focus) {
  border-color: var(--color-primary);
}

/* === Big Amount === */
.tx-big-amount {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 4px;
  padding: 8px 0;
}

.tx-currency {
  font-size: 28px;
  font-weight: 800;
  color: var(--color-primary);
}

.tx-big-input {
  max-width: 200px;
}

:deep(.tx-big-input .ant-input-number-input) {
  font-size: 28px;
  font-weight: 800;
  text-align: center;
  height: 48px;
  line-height: 48px;
}

.tx-amount-row {
  display: flex;
  gap: 8px;
  align-items: center;
}
.tx-amount-input {
  flex: 1;
}
:deep(.tx-amount-input .ant-input-number-input) {
  font-size: 22px;
  font-weight: 700;
  text-align: center;
  height: 48px;
  line-height: 48px;
}
.tx-unit-select {
  width: 72px !important;
}

/* === Category Grid === */
.tx-category-grid {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 8px;
}
@media (min-width: 480px) {
  .tx-category-grid {
    grid-template-columns: repeat(6, 1fr);
  }
}

.tx-cat-cell {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 5px;
  padding: 8px 2px;
  border-radius: 12px;
  border: none;
  background: transparent;
  cursor: pointer;
  transition: all 0.2s;
}
.tx-cat-cell:hover {
  background: var(--color-bg);
}

.tx-cat-circle {
  width: 52px;
  height: 52px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-bg);
  color: var(--color-text-secondary);
  transition: all 0.2s;
}

.tx-cat-label {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-secondary);
  transition: color 0.2s;
}
.tx-cat-cell.selected .tx-cat-label {
  color: var(--color-text);
}

/* === Footer === */
.tx-footer {
  display: flex;
  justify-content: flex-end;
  gap: 8px;
  padding: 14px 20px;
  border-top: 1px solid var(--color-border);
  flex-shrink: 0;
}

.tx-btn {
  padding: 8px 20px;
  border-radius: 10px;
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.15s;
  border: 1.5px solid var(--color-border);
  font-family: var(--font-handwrite);
}
.tx-btn-cancel {
  background: transparent;
  color: var(--color-text-secondary);
}
.tx-btn-cancel:hover {
  background: var(--color-bg);
  color: var(--color-text);
}
.tx-btn-save {
  background: var(--color-primary);
  color: white;
  border-color: var(--color-primary);
}
.tx-btn-save:hover {
  opacity: 0.9;
  transform: translateY(-1px);
}

/* === Transition === */
.modal-enter-active, .modal-leave-active {
  transition: opacity 0.2s;
}
.modal-enter-active .tx-dialog, .modal-leave-active .tx-dialog {
  transition: transform 0.2s, opacity 0.2s;
}
.modal-enter-from, .modal-leave-to {
  opacity: 0;
}
.modal-enter-from .tx-dialog {
  transform: scale(0.95) translateY(10px);
  opacity: 0;
}
.modal-leave-to .tx-dialog {
  transform: scale(0.95) translateY(10px);
  opacity: 0;
}
</style>
