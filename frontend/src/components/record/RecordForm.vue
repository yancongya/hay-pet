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
  Weight,
} from 'lucide-vue-next'

type RecordType = 'weight' | 'expense' | 'event'

interface Props {
  open: boolean
  editRecord?: any
  editType?: RecordType
  defaultType?: RecordType
}

const props = withDefaults(defineProps<Props>(), { defaultType: 'weight' })
const emit = defineEmits<{ 'update:open': [value: boolean]; saved: [] }>()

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
  const t: Record<RecordType, string> = { weight: '记录体重', expense: '记录花费', event: '记录事件' }
  return t[activeType.value]
})

const typeTabs = [
  { key: 'weight', label: '体重', icon: Scale },
  { key: 'expense', label: '花费', icon: DollarSign },
  { key: 'event', label: '事件', icon: ClipboardList },
]

// Weight presets - same circular grid pattern as categories
const weightPresets = [
  { value: 'kg', label: '千克', icon: Weight, color: '#10b981' },
  { value: 'g', label: '克', icon: Weight, color: '#3b82f6' },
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

// Get current category list based on active type
const currentCategories = computed(() => {
  if (activeType.value === 'expense') return expenseCategories
  if (activeType.value === 'event') return eventTypes
  return []
})

// Get current selected value
const currentSelection = computed(() => {
  if (activeType.value === 'expense') return formData.value.category
  if (activeType.value === 'event') return formData.value.eventType
  return ''
})

function setCurrentSelection(value: string) {
  if (activeType.value === 'expense') formData.value.category = value
  else if (activeType.value === 'event') formData.value.eventType = value
}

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
            <button class="tx-close" @click="handleCancel"><X :size="18" /></button>
          </div>

          <!-- Body -->
          <div class="tx-body">
            <!-- Type Tabs -->
            <div class="tx-tabs">
              <button v-for="tab in typeTabs" :key="tab.key" class="tx-tab" :class="{ active: activeType === tab.key }" :disabled="isEditing" @click="handleTypeChange(tab.key as RecordType)">
                <component :is="tab.icon" :size="15" />
                <span>{{ tab.label }}</span>
              </button>
            </div>

            <!-- Unified Form Structure: Value → Category → Meta → Notes → Images -->
            <div class="tx-form">

              <!-- === SECTION 1: Value Input (same position for all types) === -->
              <div class="tx-value-section">
                <!-- Weight: big number + unit -->
                <template v-if="activeType === 'weight'">
                  <div class="tx-big-row">
                    <a-input-number v-model:value="formData.weight" :precision="1" :step="0.1" :min="0" placeholder="0.0" class="tx-big-num" />
                    <div class="tx-unit-group">
                      <button v-for="u in [{v:'kg',l:'kg'},{v:'g',l:'g'}]" :key="u.v" class="tx-unit-btn" :class="{ active: formData.weightUnit === u.v }" @click="formData.weightUnit = u.v as any">{{ u.l }}</button>
                    </div>
                  </div>
                  <span class="tx-value-hint">公斤 / 克</span>
                </template>

                <!-- Expense: big ¥ number -->
                <template v-if="activeType === 'expense'">
                  <div class="tx-big-row">
                    <span class="tx-currency">¥</span>
                    <a-input-number v-model:value="formData.amount" :precision="2" :step="1" :min="0" placeholder="0.00" class="tx-big-num" />
                  </div>
                  <span class="tx-value-hint">输入金额</span>
                </template>

                <!-- Event: no big number, just a hint -->
                <template v-if="activeType === 'event'">
                  <div class="tx-big-row">
                    <ClipboardList :size="36" :stroke-width="1.5" class="tx-event-icon" />
                  </div>
                  <span class="tx-value-hint">选择事件类型</span>
                </template>
              </div>

              <!-- === SECTION 2: Category Grid (expense + event only, consistent position) === -->
              <div v-if="activeType !== 'weight'" class="tx-section">
                <label class="tx-section-label">{{ activeType === 'expense' ? '分类' : '事件类型' }}</label>
                <div class="tx-cat-grid">
                  <button v-for="cat in currentCategories" :key="cat.value" class="tx-cat" :class="{ selected: currentSelection === cat.value }" type="button" @click="setCurrentSelection(cat.value)">
                    <div class="tx-cat-icon" :style="currentSelection === cat.value ? { background: cat.color + '18', color: cat.color, boxShadow: `0 0 0 2px ${cat.color}` } : {}">
                      <component :is="cat.icon" :size="22" />
                    </div>
                    <span class="tx-cat-text">{{ cat.label }}</span>
                  </button>
                </div>
              </div>

              <!-- === SECTION 2 alt: Weight info (consistent position for weight type) === -->
              <div v-if="activeType === 'weight'" class="tx-section">
                <label class="tx-section-label">记录信息</label>
                <div class="tx-info-row">
                  <div class="tx-info-chip"><Scale :size="14" /><span>记录当前宠物体重</span></div>
                </div>
              </div>

              <!-- === SECTION 3: Meta (same layout for all types) === -->
              <div class="tx-section tx-meta-grid">
                <div class="tx-field">
                  <label class="tx-label">日期时间</label>
                  <a-input v-model:value="formData.date" type="datetime-local" class="tx-input" />
                </div>
                <div class="tx-field" v-if="activeType === 'event'">
                  <label class="tx-label">下次日期</label>
                  <a-input v-model:value="formData.nextDueDate" type="date" class="tx-input" placeholder="可选" />
                </div>
              </div>

              <!-- === SECTION 4: Notes (same for all) === -->
              <div class="tx-section">
                <label class="tx-label">备注</label>
                <a-textarea v-model:value="formData.notes" placeholder="可选" :rows="2" class="tx-input tx-textarea" />
              </div>

              <!-- === SECTION 5: Images (same for all) === -->
              <div class="tx-section">
                <label class="tx-label">图片</label>
                <ImageUpload v-model="formData.images" :max-count="3" />
              </div>
            </div>
          </div>

          <!-- Footer -->
          <div class="tx-footer">
            <button class="tx-btn cancel" @click="handleCancel">取消</button>
            <button class="tx-btn save" @click="handleSave">{{ isEditing ? '更新' : '保存' }}</button>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
/* Overlay */
.tx-overlay { position: fixed; inset: 0; z-index: 1000; display: flex; align-items: center; justify-content: center; background: rgba(0,0,0,0.4); backdrop-filter: blur(2px); padding: 16px; }

/* Dialog */
.tx-dialog { width: 100%; max-width: 520px; max-height: 85vh; display: flex; flex-direction: column; background: var(--color-bg-elevated); border-radius: 16px; border: 1.5px solid var(--color-border); box-shadow: 0 20px 60px rgba(0,0,0,0.15); overflow: hidden; font-family: var(--font-handwrite); }

/* Header */
.tx-header { display: flex; align-items: center; justify-content: space-between; padding: 16px 20px; border-bottom: 1px solid var(--color-border); flex-shrink: 0; }
.tx-title { margin: 0; font-size: 16px; font-weight: 700; color: var(--color-text); }
.tx-close { width: 32px; height: 32px; display: flex; align-items: center; justify-content: center; border-radius: 8px; border: none; background: transparent; color: var(--color-text-secondary); cursor: pointer; transition: all 0.15s; }
.tx-close:hover { background: var(--color-bg); color: var(--color-text); }

/* Body */
.tx-body { flex: 1; overflow-y: auto; padding: 0 20px 20px; }

/* Tabs */
.tx-tabs { display: flex; gap: 4px; padding: 12px 0 14px; border-bottom: 1px solid var(--color-border); margin-bottom: 16px; }
.tx-tab { flex: 1; display: flex; align-items: center; justify-content: center; gap: 6px; padding: 8px; border-radius: 10px; font-size: 13px; font-weight: 600; color: var(--color-text-secondary); background: transparent; border: 1.5px solid transparent; cursor: pointer; transition: all 0.15s; font-family: var(--font-handwrite); }
.tx-tab:hover:not(:disabled) { background: var(--color-bg); color: var(--color-text); }
.tx-tab.active { background: var(--color-primary-bg); color: var(--color-primary); border-color: var(--color-primary-border); }
.tx-tab:disabled { opacity: 0.4; cursor: not-allowed; }

/* Form - unified structure */
.tx-form { display: flex; flex-direction: column; gap: 16px; }

/* Value Section - consistent for all types */
.tx-value-section { display: flex; flex-direction: column; align-items: center; gap: 6px; padding: 8px 0; }
.tx-big-row { display: flex; align-items: center; justify-content: center; gap: 8px; }
.tx-big-num { max-width: 200px; }
:deep(.tx-big-num .ant-input-number-input) { font-size: 28px; font-weight: 800; text-align: center; height: 48px; line-height: 48px; font-family: var(--font-handwrite); }
.tx-currency { font-size: 28px; font-weight: 800; color: var(--color-primary); }
.tx-value-hint { font-size: 11px; color: var(--color-text-tertiary); font-weight: 600; }
.tx-event-icon { color: var(--color-primary); opacity: 0.6; }

/* Unit toggle for weight */
.tx-unit-group { display: flex; gap: 2px; padding: 3px; background: var(--color-bg); border-radius: 10px; border: 1.5px solid var(--color-border); }
.tx-unit-btn { padding: 6px 14px; border-radius: 8px; font-size: 13px; font-weight: 600; color: var(--color-text-secondary); background: transparent; border: none; cursor: pointer; transition: all 0.15s; font-family: var(--font-handwrite); }
.tx-unit-btn.active { background: var(--color-primary); color: white; }

/* Section - consistent spacing for all types */
.tx-section { display: flex; flex-direction: column; gap: 8px; }
.tx-section-label { font-size: 12px; font-weight: 600; color: var(--color-text-secondary); text-transform: uppercase; letter-spacing: 0.05em; }

.tx-info-row { display: flex; gap: 8px; }
.tx-info-chip { display: inline-flex; align-items: center; gap: 6px; padding: 8px 12px; border-radius: 10px; background: var(--color-bg); border: 1px solid var(--color-border); font-size: 12px; color: var(--color-text-secondary); }

/* Category Grid - consistent for expense & event */
.tx-cat-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
@media (min-width: 480px) { .tx-cat-grid { grid-template-columns: repeat(6, 1fr); } }

.tx-cat { display: flex; flex-direction: column; align-items: center; gap: 5px; padding: 8px 2px; border-radius: 12px; border: none; background: transparent; cursor: pointer; transition: all 0.15s; }
.tx-cat:hover { background: var(--color-bg); }
.tx-cat-icon { width: 52px; height: 52px; border-radius: 50%; display: flex; align-items: center; justify-content: center; background: var(--color-bg); color: var(--color-text-secondary); transition: all 0.2s; }
.tx-cat-text { font-size: 11px; font-weight: 600; color: var(--color-text-secondary); transition: color 0.15s; }
.tx-cat.selected .tx-cat-text { color: var(--color-text); }

/* Meta Grid */
.tx-meta-grid { display: grid; grid-template-columns: 1fr; gap: 12px; }
@media (min-width: 480px) { .tx-meta-grid { grid-template-columns: 1fr 1fr; } }

/* Fields */
.tx-field { display: flex; flex-direction: column; gap: 5px; }
.tx-label { font-size: 12px; font-weight: 600; color: var(--color-text-secondary); }
.tx-input { width: 100%; height: 40px; border-radius: 10px; font-family: var(--font-handwrite); }
.tx-textarea { height: auto; }
:deep(.tx-input.ant-input), :deep(.tx-input textarea) { border-radius: 10px; border: 1.5px solid var(--color-border); font-family: var(--font-handwrite); }
:deep(.tx-input:focus) { border-color: var(--color-primary); }

/* Footer */
.tx-footer { display: flex; justify-content: flex-end; gap: 8px; padding: 14px 20px; border-top: 1px solid var(--color-border); flex-shrink: 0; }
.tx-btn { padding: 8px 20px; border-radius: 10px; font-size: 14px; font-weight: 600; cursor: pointer; transition: all 0.15s; border: 1.5px solid var(--color-border); font-family: var(--font-handwrite); }
.tx-btn.cancel { background: transparent; color: var(--color-text-secondary); }
.tx-btn.cancel:hover { background: var(--color-bg); color: var(--color-text); }
.tx-btn.save { background: var(--color-primary); color: white; border-color: var(--color-primary); }
.tx-btn.save:hover { opacity: 0.9; transform: translateY(-1px); }

/* Transition */
.modal-enter-active, .modal-leave-active { transition: opacity 0.2s; }
.modal-enter-active .tx-dialog, .modal-leave-active .tx-dialog { transition: transform 0.2s, opacity 0.2s; }
.modal-enter-from, .modal-leave-to { opacity: 0; }
.modal-enter-from .tx-dialog { transform: scale(0.95) translateY(10px); opacity: 0; }
.modal-leave-to .tx-dialog { transform: scale(0.95) translateY(10px); opacity: 0; }
</style>
