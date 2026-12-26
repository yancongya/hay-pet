<script setup lang="ts">
import { ref, computed, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { message } from 'ant-design-vue'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import type { EventCategory, RecurrenceType } from '@/stores/events'
import { usePhotosStore } from '@/stores/photos'
import { useSettingsStore } from '@/stores/settings'
import { usePetConfig } from '@/composables/usePetConfig'
import ImageUpload from './ImageUpload.vue'
import DateTimePickerInput from '@/components/common/DateTimePickerInput.vue'
import TagSelector from '@/components/tags/TagSelector.vue'
import { useUserTags } from '@/composables/useUserTags'
import { gramsToWeight, weightToGrams } from '@/utils/weightUnits'
import {
  Scale, DollarSign, ClipboardList, X, Plus,
  UtensilsCrossed, Stethoscope, Scissors, Package, Box, PawPrint,
  Syringe, HeartPulse, Bug, Thermometer, Pill, Sparkles, Dumbbell,
  Home, Car, Film, ShoppingBag, BookOpen, Coffee, Music, Camera,
  Gift, TreePine, Droplets, Zap, Shield, Clock, Tag,
  Repeat, CalendarCheck, MoreHorizontal, BriefcaseMedical, ReceiptText,
  NotebookTabs, Puzzle, Medal, Settings, UserRoundCog,
  type LucideIcon,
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

const { t } = useI18n()

const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()
const photosStore = usePhotosStore()
const settingsStore = useSettingsStore()
const eventUserTags = useUserTags('event')
const {
  loadPetConfig,
  expenseCategories: configuredExpenseCategories,
  eventTypes: configuredEventTypes,
} = usePetConfig()

const activeType = ref<RecordType>(props.defaultType)
const attachmentUploading = ref(false)
const saving = ref(false)
const formWeightUnit = ref(settingsStore.weightUnit)
const originalWeightValue = ref<number | null>(null)
const weightPrecision = computed(() => formWeightUnit.value === 'g' ? 1 : 5)

const formData = ref({
  weight: null as number | null,
  amount: null as number | null,
  category: '',
  eventType: '',
  date: '',
  notes: '',
  images: [] as string[],
  isCheckinTask: false,
  recurrenceType: 'none' as RecurrenceType,
  recurrenceInterval: 1,
  reminderTime: '',
  tagIds: [] as string[],
})

const isEditing = computed(() => !!props.editRecord)
const dialogTitle = computed(() => {
  if (isEditing.value) return t('record.title.edit')
  const titles: Record<RecordType, string> = { weight: t('record.title.addWeight'), expense: t('record.title.addExpense'), event: t('record.title.addEvent') }
  return titles[activeType.value]
})

const typeTabs = computed(() => [
  { key: 'weight', label: t('record.tab.weight'), icon: Scale },
  { key: 'expense', label: t('record.tab.expense'), icon: DollarSign },
  { key: 'event', label: t('record.tab.event'), icon: ClipboardList },
])

// ========= Icon library (BeeCount uses Material Symbols, we use Lucide) =========
const iconLibrary: Array<{ name: string; component: LucideIcon }> = [
  { name: 'UtensilsCrossed', component: UtensilsCrossed },
  { name: 'Bowl', component: UtensilsCrossed },
  { name: 'Stethoscope', component: Stethoscope },
  { name: 'BriefcaseMedical', component: BriefcaseMedical },
  { name: 'Scissors', component: Scissors },
  { name: 'Package', component: Package },
  { name: 'ReceiptText', component: ReceiptText },
  { name: 'NotebookTabs', component: NotebookTabs },
  { name: 'PawPrint', component: PawPrint },
  { name: 'Box', component: Box },
  { name: 'MoreHorizontal', component: MoreHorizontal },
  { name: 'Pill', component: Pill },
  { name: 'Sparkles', component: Sparkles },
  { name: 'Dumbbell', component: Dumbbell },
  { name: 'Puzzle', component: Puzzle },
  { name: 'Medal', component: Medal },
  { name: 'Settings', component: Settings },
  { name: 'UserRoundCog', component: UserRoundCog },
  { name: 'Home', component: Home },
  { name: 'Car', component: Car },
  { name: 'Film', component: Film },
  { name: 'ShoppingBag', component: ShoppingBag },
  { name: 'BookOpen', component: BookOpen },
  { name: 'Coffee', component: Coffee },
  { name: 'Music', component: Music },
  { name: 'Camera', component: Camera },
  { name: 'Gift', component: Gift },
  { name: 'TreePine', component: TreePine },
  { name: 'Droplets', component: Droplets },
  { name: 'Zap', component: Zap },
  { name: 'Shield', component: Shield },
  { name: 'Clock', component: Clock },
  { name: 'Tag', component: Tag },
  { name: 'Syringe', component: Syringe },
  { name: 'HeartPulse', component: HeartPulse },
  { name: 'Bug', component: Bug },
  { name: 'Thermometer', component: Thermometer },
]

function resolveIcon(name: string): LucideIcon {
  return iconLibrary.find(i => i.name === name)?.component || MoreHorizontal
}

// ========= Categories =========
const CUSTOM_EXPENSE_KEY = 'haypet_custom_expense_categories'
const CUSTOM_EVENT_KEY = 'haypet_custom_event_types'

interface StoredCategory { value: string; label: string; iconName: string; color: string }

function loadCustomCategories(key: string): StoredCategory[] {
  try { return JSON.parse(localStorage.getItem(key) || '[]') } catch { return [] }
}
function saveCustomCategories(key: string, cats: StoredCategory[]) {
  localStorage.setItem(key, JSON.stringify(cats))
}

const autoColors = ['#f59e0b', '#ef4444', '#8b5cf6', '#10b981', '#3b82f6', '#ec4899', '#f97316', '#06b6d4', '#84cc16', '#636e72']

interface CategoryItem { value: string; label: string; icon: LucideIcon; color: string; aliases?: string[] }

const defaultExpenseCategories = computed<CategoryItem[]>(() => [
  { value: 'food', label: t('record.category.food'), icon: UtensilsCrossed, color: '#f59e0b' },
  { value: 'medical', label: t('record.category.medical'), icon: Stethoscope, color: '#ef4444' },
  { value: 'grooming', label: t('record.category.grooming'), icon: Scissors, color: '#8b5cf6' },
  { value: 'toys', label: t('record.category.toys'), icon: PawPrint, color: '#10b981' },
  { value: 'supplies', label: t('record.category.supplies'), icon: Package, color: '#3b82f6' },
  { value: 'other', label: t('record.category.other'), icon: Box, color: '#6b7280' },
])

const defaultEventTypes = computed<CategoryItem[]>(() => [
  { value: 'vaccination', label: t('record.eventType.vaccination'), icon: Syringe, color: '#3b82f6' },
  { value: 'checkup', label: t('record.eventType.checkup'), icon: Stethoscope, color: '#10b981' },
  { value: 'deworming', label: t('record.eventType.deworming'), icon: Bug, color: '#f59e0b' },
  { value: 'illness', label: t('record.eventType.illness'), icon: Thermometer, color: '#ef4444' },
  { value: 'surgery', label: t('record.eventType.surgery'), icon: Scissors, color: '#8b5cf6' },
  { value: 'other', label: t('record.eventType.other'), icon: Box, color: '#6b7280' },
])

const customExpenseCats = ref(loadCustomCategories(CUSTOM_EXPENSE_KEY))
const customEventTypes = ref(loadCustomCategories(CUSTOM_EVENT_KEY))

function mapStored(stored: StoredCategory[]): CategoryItem[] {
  return stored.map(c => ({ value: c.value, label: c.label, icon: resolveIcon(c.iconName), color: c.color, aliases: [] }))
}

function mapTaxonomyItems(items: typeof configuredExpenseCategories.value): CategoryItem[] {
  return items.map(item => ({
    value: item.id,
    label: item.label,
    icon: resolveIcon(item.icon),
    color: item.color,
    aliases: item.aliases || [],
  }))
}

const expenseCategories = computed(() => {
  const configured = mapTaxonomyItems(configuredExpenseCategories.value)
  return configured.length ? configured : [...defaultExpenseCategories.value, ...mapStored(customExpenseCats.value)]
})
const eventTypes = computed(() => {
  const configured = mapTaxonomyItems(configuredEventTypes.value.filter(item => !item.system))
  return configured.length ? configured : [...defaultEventTypes.value, ...mapStored(customEventTypes.value)]
})
const currentCategories = computed(() => activeType.value === 'expense' ? expenseCategories.value : eventTypes.value)
const currentSelection = computed(() => activeType.value === 'expense' ? formData.value.category : formData.value.eventType)

function isCategorySelected(cat: CategoryItem): boolean {
  return currentSelection.value === cat.value || (cat.aliases || []).includes(currentSelection.value)
}

function normalizeSelection(items: CategoryItem[], value: string): string {
  return items.find(item => item.value === value || (item.aliases || []).includes(value))?.value || value
}

// ========= Recurrence options =========
const recurrenceOptions = computed<Array<{ value: RecurrenceType; label: string; icon: LucideIcon }>>(() => [
  { value: 'none', label: t('record.task.none'), icon: X },
  { value: 'daily', label: t('record.task.daily'), icon: CalendarCheck },
  { value: 'weekly', label: t('record.task.weekly'), icon: CalendarCheck },
  { value: 'monthly', label: t('record.task.monthly'), icon: Repeat },
  { value: 'yearly', label: t('record.task.yearly'), icon: Repeat },
])

const recurrenceUnitLabel = computed(() => {
  const units: Record<string, string> = { daily: t('record.task.unitDaily'), weekly: t('record.task.unitWeekly'), monthly: t('record.task.unitMonthly'), yearly: t('record.task.unitYearly') }
  return units[formData.value.recurrenceType] || ''
})

import dayjs, { type Dayjs } from 'dayjs'

const reminderTimeObj = computed({
  get: () => formData.value.reminderTime ? dayjs(formData.value.reminderTime, 'HH:mm') : null,
  set: (val: Dayjs | null) => { formData.value.reminderTime = val ? val.format('HH:mm') : '' },
})

function setCurrentSelection(value: string) {
  if (activeType.value === 'expense') formData.value.category = normalizeSelection(expenseCategories.value, value)
  else if (activeType.value === 'event') formData.value.eventType = normalizeSelection(eventTypes.value, value)
}

// ========= Custom category modal =========
const showCustomCatModal = ref(false)
const customCatName = ref('')
const customCatIcon = ref('Box')

function addCustomCategory() {
  if (!customCatName.value.trim()) { message.warning(t('record.warning.enterCategoryName')); return }
  const value = 'custom_' + Date.now()
  const total = customExpenseCats.value.length + customEventTypes.value.length
  const cat: StoredCategory = {
    value,
    label: customCatName.value.trim(),
    iconName: customCatIcon.value,
    color: autoColors[total % autoColors.length],
  }
  const key = activeType.value === 'expense' ? CUSTOM_EXPENSE_KEY : CUSTOM_EVENT_KEY
  const list = activeType.value === 'expense' ? customExpenseCats : customEventTypes
  list.value.push(cat)
  saveCustomCategories(key, list.value)
  customCatName.value = ''
  customCatIcon.value = 'Box'
  showCustomCatModal.value = false
}

// ========= Form logic =========
function nowLocal() {
  const d = new Date()
  const pad = (n: number) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`
}

function initForm() {
  attachmentUploading.value = false
  formWeightUnit.value = settingsStore.weightUnit
  originalWeightValue.value = null
  if (props.editRecord && props.editType) {
    activeType.value = props.editType
    const r = props.editRecord
    formData.value = {
      weight: props.editType === 'weight' && r.weight != null
        ? gramsToWeight(weightToGrams(r.weight, r.unit ?? 'g'), formWeightUnit.value)
        : (r.weight ?? null),
      amount: r.amount ?? null, category: r.category || '',
      eventType: r.record_type || '',
      date: r.date ? r.date.slice(0, 16) : nowLocal(),
      notes: props.editType === 'event' ? (r.description ?? '') : (r.notes || ''), images: r.images || [],
      isCheckinTask: r.event_category === 'checkin_task',
      recurrenceType: r.recurrence_type || 'none',
      recurrenceInterval: r.recurrence_interval || 1,
      reminderTime: r.reminder_time || '',
      tagIds: Array.isArray(r.tag_ids) ? r.tag_ids : [],
    }
    if (props.editType === 'weight' && formData.value.weight != null) {
      // Match the input's blur precision so a focus/blur alone never rewrites the stored pair.
      formData.value.weight = Number(formData.value.weight.toFixed(weightPrecision.value))
      originalWeightValue.value = formData.value.weight
    }
  } else {
    formData.value = { weight: null, amount: null, category: '', eventType: '', date: nowLocal(), notes: '', images: [], isCheckinTask: false, recurrenceType: 'none', recurrenceInterval: 1, reminderTime: '', tagIds: [] }
  }
}

watch(() => props.open, (val) => {
  if (val) {
    void loadPetConfig()
    void eventUserTags.load()
    initForm()
  }
})
watch(() => props.editRecord, () => { if (props.open) initForm() })

function handleTypeChange(type: RecordType) { if (!isEditing.value) activeType.value = type }

function validate(): boolean {
  if (!formData.value.date) { message.warning(t('record.warning.selectDateTime')); return false }
  if (activeType.value === 'weight' && (!formData.value.weight || formData.value.weight <= 0)) { message.warning(t('record.warning.invalidWeight')); return false }
  if (activeType.value === 'expense') {
    formData.value.category = normalizeSelection(expenseCategories.value, formData.value.category)
    if (!formData.value.amount || formData.value.amount <= 0) { message.warning(t('record.warning.invalidAmount')); return false }
    if (!formData.value.category) { message.warning(t('record.warning.selectCategory')); return false }
  }
  if (activeType.value === 'event') {
    formData.value.eventType = normalizeSelection(eventTypes.value, formData.value.eventType)
    if (!formData.value.eventType) { message.warning(t('record.warning.selectEventType')); return false }
    if (formData.value.isCheckinTask && formData.value.recurrenceType === 'none') { message.warning(t('record.warning.selectRecurrence')); return false }
  }
  return true
}

async function handleSave() {
  if (attachmentUploading.value || saving.value) return
  saving.value = true
  try {
    await persistRecord()
  } catch {
    message.error(t('record.error.saveFailed'))
  } finally {
    saving.value = false
  }
}

async function persistRecord() {
  if (!validate()) return
  const baseData = { date: formData.value.date, notes: formData.value.notes, images: formData.value.images }
  let savedRecord: { id: string } | null = null
  if (activeType.value === 'weight') {
    const unchanged = isEditing.value && formData.value.weight === originalWeightValue.value
    const weight = unchanged
      ? props.editRecord.weight
      : weightToGrams(formData.value.weight!, formWeightUnit.value)
    const unit = unchanged ? (props.editRecord.unit ?? 'g') : 'g'
    savedRecord = isEditing.value
      ? await weightStore.updateRecord(props.editRecord.id, { ...baseData, weight, unit })
      : await weightStore.addRecord({ ...baseData, weight, unit } as any)
  } else if (activeType.value === 'expense') {
    savedRecord = isEditing.value
      ? await expensesStore.updateRecord(props.editRecord.id, { ...baseData, amount: formData.value.amount!, category: formData.value.category, description: formData.value.notes })
      : await expensesStore.addRecord({ ...baseData, amount: formData.value.amount!, category: formData.value.category, description: formData.value.notes } as any)
  } else {
    const priorCategory: EventCategory = props.editRecord?.event_category || 'normal'
    const eventCategory: EventCategory = formData.value.isCheckinTask
      ? 'checkin_task' : (priorCategory === 'checkin_task' ? 'normal' : priorCategory)
    const recurrenceData = formData.value.isCheckinTask ? {
      event_category: eventCategory,
      recurrence_type: formData.value.recurrenceType,
      recurrence_interval: formData.value.recurrenceInterval,
      reminder_time: formData.value.reminderTime,
      ...(!isEditing.value || priorCategory !== 'checkin_task' ? {
        total_checkins: 0,
        missed_count: 0,
        streak: 0,
        next_due_date: formData.value.date.slice(0, 10),
      } : {}),
    } : {
      event_category: eventCategory,
      ...(priorCategory === 'checkin_task' ? {
        recurrence_type: 'none' as RecurrenceType, recurrence_interval: 1,
        reminder_time: null, next_due_date: null,
      } : {}),
    }

    if (isEditing.value) {
      savedRecord = await eventsStore.updateRecord(props.editRecord.id, { ...baseData, notes: props.editRecord.notes ?? null, record_type: formData.value.eventType, description: formData.value.notes, tag_ids: formData.value.tagIds, ...recurrenceData })
    } else {
      savedRecord = await eventsStore.addRecord({ ...baseData, record_type: formData.value.eventType, description: formData.value.notes, tag_ids: formData.value.tagIds, ...recurrenceData } as any)
    }
  }
  if (savedRecord) {
    if (formData.value.images.length > 0) {
      await photosStore.syncFromRecord({
        record_id: savedRecord.id,
        record_type: activeType.value,
        category: activeType.value === 'expense' ? formData.value.category : activeType.value === 'event' ? formData.value.eventType : undefined,
        images: formData.value.images,
      }).catch(() => message.warning(t('imageUpload.warning.albumSyncFailed')))
    }
    message.success(isEditing.value ? t('record.success.updated') : t('record.success.saved'))
    emit('update:open', false)
    emit('saved')
  } else {
    message.error(t('record.error.saveFailed'))
  }
}

function handleCancel() { if (!saving.value) emit('update:open', false) }
</script>

<template>
  <!-- ========== MAIN FORM DIALOG ========== -->
  <Teleport to="body">
    <Transition name="modal">
      <div v-if="open" class="tx-overlay" @click.self="handleCancel">
        <div class="tx-dialog">
          <div class="tx-header">
            <h3 class="tx-title">{{ dialogTitle }}</h3>
            <button class="tx-close" @click="handleCancel"><X :size="18" /></button>
          </div>
          <div class="tx-body">
            <!-- Type Tabs -->
            <div class="tx-tabs">
              <button v-for="tab in typeTabs" :key="tab.key" class="tx-tab" :class="{ active: activeType === tab.key }" :disabled="isEditing" @click="handleTypeChange(tab.key as RecordType)">
                <component :is="tab.icon" :size="15" /><span>{{ tab.label }}</span>
              </button>
            </div>

            <div class="tx-form">
              <!-- Value Section (weight & expense) -->
              <div v-if="activeType !== 'event'" class="tx-value-section">
                <template v-if="activeType === 'weight'">
                  <div class="tx-big-row">
                    <a-input-number v-model:value="formData.weight" :precision="weightPrecision" :step="formWeightUnit === 'g' ? 0.1 : 0.001" :min="0" placeholder="0.0" class="tx-big-num" />
                    <span class="tx-unit-label">{{ formWeightUnit }}</span>
                  </div>
                </template>
                <template v-if="activeType === 'expense'">
                  <div class="tx-big-row">
                    <span class="tx-currency">¥</span>
                    <a-input-number v-model:value="formData.amount" :precision="2" :step="1" :min="0" placeholder="0.00" class="tx-big-num" />
                  </div>
                  <span class="tx-value-hint">{{ t('record.hint.enterAmount') }}</span>
                </template>
              </div>

              <!-- Category Grid -->
              <div v-if="activeType !== 'weight'" class="tx-section">
                <label class="tx-section-label">{{ activeType === 'expense' ? t('record.section.category') : t('record.section.eventType') }}</label>
                <div class="tx-cat-grid">
                  <button v-for="cat in currentCategories" :key="activeType + '_' + cat.value" class="tx-cat" :class="{ selected: isCategorySelected(cat) }" type="button" @click="setCurrentSelection(cat.value)">
                    <div class="tx-cat-icon" :style="isCategorySelected(cat) ? { background: cat.color + '18', color: cat.color, boxShadow: `0 0 0 2px ${cat.color}` } : {}">
                      <component :is="cat.icon" :size="22" :stroke-width="2" />
                    </div>
                    <span class="tx-cat-text">{{ cat.label }}</span>
                  </button>
                </div>
              </div>

              <div v-if="activeType === 'event'" class="tx-section">
                <label class="tx-section-label">标签</label>
                <TagSelector v-model="formData.tagIds" :tags="eventUserTags.tags.value" />
              </div>

              <!-- Task/Event Toggle (events only) -->
              <div v-if="activeType === 'event'" class="tx-section">
                <label class="tx-section-label">{{ t('record.section.taskMode') }}</label>
                <div class="tx-toggle-row">
                  <button type="button" class="tx-toggle-option" :class="{ active: !formData.isCheckinTask }" @click="formData.isCheckinTask = false">
                    <ClipboardList :size="16" />
                    <span>{{ t('record.tab.event') }}</span>
                  </button>
                  <button type="button" class="tx-toggle-option" :class="{ active: formData.isCheckinTask }" @click="formData.isCheckinTask = true">
                    <Repeat :size="16" />
                    <span>{{ t('record.task.toggleCheckinTask') }}</span>
                  </button>
                </div>
              </div>

              <!-- Recurrence Settings (checkin task only) -->
              <template v-if="activeType === 'event' && formData.isCheckinTask">
                <div class="tx-section">
                  <label class="tx-label">{{ t('record.field.recurrence') }}</label>
                  <div class="tx-recurrence-grid">
                    <button v-for="opt in recurrenceOptions" :key="opt.value" type="button" class="tx-recurrence-btn" :class="{ active: formData.recurrenceType === opt.value }" @click="formData.recurrenceType = opt.value">
                      <component :is="opt.icon" :size="16" />
                      <span>{{ opt.label }}</span>
                    </button>
                  </div>
                </div>
                <div v-if="formData.recurrenceType !== 'none'" class="tx-section">
                  <label class="tx-label">{{ t('record.field.interval') }}</label>
                  <div class="tx-interval-row">
                    <span class="tx-interval-prefix">{{ t('record.task.intervalPrefix') }}</span>
                    <a-input-number v-model:value="formData.recurrenceInterval" :min="1" :max="365" class="tx-interval-input" />
                    <span class="tx-interval-suffix">{{ recurrenceUnitLabel }}</span>
                  </div>
                </div>
                <div v-if="formData.recurrenceType !== 'none'" class="tx-section">
                  <label class="tx-label">{{ t('record.field.reminderTime') }}</label>
                  <a-time-picker v-model:value="reminderTimeObj" format="HH:mm" :placeholder="t('record.placeholder.reminderPlaceholder')" class="tx-time-picker" />
                </div>
              </template>

              <!-- Weight info -->
              <div v-if="activeType === 'weight'" class="tx-section">
                <label class="tx-section-label">{{ t('record.section.recordInfo') }}</label>
                <div class="tx-info-chip"><Scale :size="14" /><span>{{ t('record.hint.recordWeight') }}</span></div>
              </div>

              <!-- Date -->
              <div class="tx-section">
                <label class="tx-label">{{ t('record.field.dateTime') }}</label>
                <DateTimePickerInput v-model="formData.date" />
              </div>

              <!-- Notes -->
              <div class="tx-section">
                <label class="tx-label">{{ t('record.field.notes') }}</label>
                <a-textarea v-model:value="formData.notes" :placeholder="t('record.placeholder.optional')" :rows="2" class="tx-input tx-textarea" />
              </div>

              <!-- Images -->
              <div class="tx-section">
                <label class="tx-label">{{ t('record.field.images') }}</label>
                <ImageUpload v-model="formData.images" :max-count="3" :disabled="saving" @busy="attachmentUploading = $event" />
              </div>
            </div>
          </div>
          <div class="tx-footer">
            <button class="tx-btn cancel" @click="handleCancel">{{ t('common.action.cancel') }}</button>
            <button class="tx-btn save" :disabled="saving || attachmentUploading" @click="handleSave">{{ isEditing ? t('common.action.update') : t('common.action.save') }}</button>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>

  <!-- ========== CUSTOM CATEGORY DIALOG (BeeCount CategoryPickerDialog style) ========== -->
  <Teleport to="body">
    <Transition name="modal">
      <div v-if="showCustomCatModal" class="tx-overlay" @click.self="showCustomCatModal = false">
        <div class="tx-dialog tx-dialog-sm">
          <div class="tx-header">
            <h3 class="tx-title">{{ t('record.modal.addCustomCategory') }}</h3>
            <button class="tx-close" @click="showCustomCatModal = false"><X :size="18" /></button>
          </div>
          <div class="tx-body">
            <div class="tx-section">
              <label class="tx-label">{{ t('record.field.name') }}</label>
              <a-input v-model:value="customCatName" :placeholder="t('record.placeholder.enterName')" class="tx-input" :maxlength="10" @press-enter="addCustomCategory" />
            </div>
            <div class="tx-section">
              <label class="tx-label">{{ t('record.field.icon') }}</label>
              <div class="icon-grid">
                <button v-for="icon in iconLibrary" :key="icon.name" type="button" class="icon-cell" :class="{ selected: customCatIcon === icon.name }" @click="customCatIcon = icon.name">
                  <component :is="icon.component" :size="20" :stroke-width="2" />
                </button>
              </div>
            </div>
          </div>
          <div class="tx-footer">
            <button class="tx-btn cancel" @click="showCustomCatModal = false">{{ t('common.action.cancel') }}</button>
            <button class="tx-btn save" @click="addCustomCategory">{{ t('common.action.add') }}</button>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
/* === All buttons reset global min-height === */
.tx-dialog button, .tx-dialog .tx-tab, .tx-dialog .tx-cat, .tx-dialog .tx-close,
.tx-dialog .tx-unit-btn, .tx-btn, .tx-dialog .tx-cat-add, .icon-cell {
  min-height: auto !important;
}

.tx-overlay { position: fixed; inset: 0; z-index: 1000; display: flex; align-items: center; justify-content: center; background: rgba(0,0,0,0.4); backdrop-filter: blur(2px); padding: 16px; }
.tx-dialog { width: 100%; max-width: 520px; max-height: 85vh; display: flex; flex-direction: column; background: var(--color-bg-elevated); border-radius: 16px; border: 1.5px solid var(--color-border); box-shadow: 0 20px 60px rgba(0,0,0,0.15); overflow: hidden; font-family: var(--font-handwrite); }
.tx-dialog-sm { max-width: 420px; }
.tx-header { display: flex; align-items: center; justify-content: space-between; padding: 16px 20px; border-bottom: 1px solid var(--color-border); flex-shrink: 0; }
.tx-title { margin: 0; font-size: 16px; font-weight: 700; color: var(--color-text); }
.tx-close { width: 32px; height: 32px; display: flex; align-items: center; justify-content: center; border-radius: 8px; border: none; background: transparent; color: var(--color-text-secondary); cursor: pointer; transition: all 0.15s; }
.tx-close:hover { background: var(--color-bg); color: var(--color-text); }
.tx-body { flex: 1; overflow-y: auto; padding: 0 20px 20px; }
.tx-tabs { display: flex; gap: 4px; padding: 12px 0 14px; border-bottom: 1px solid var(--color-border); margin-bottom: 16px; }
.tx-tab { flex: 1; display: flex; align-items: center; justify-content: center; gap: 6px; padding: 8px; border-radius: 10px; font-size: 13px; font-weight: 600; color: var(--color-text-secondary); background: transparent; border: 1.5px solid transparent; cursor: pointer; transition: all 0.15s; font-family: var(--font-handwrite); }
.tx-tab:hover:not(:disabled) { background: var(--color-bg); color: var(--color-text); }
.tx-tab.active { background: var(--color-primary-bg); color: var(--color-primary); border-color: var(--color-primary-border); }
.tx-tab:disabled { opacity: 0.4; cursor: not-allowed; }
.tx-form { display: flex; flex-direction: column; gap: 16px; }
.tx-value-section { display: flex; flex-direction: column; align-items: center; gap: 6px; padding: 8px 0; }
.tx-big-row { display: flex; align-items: center; justify-content: center; gap: 8px; }
.tx-big-num { max-width: 200px; }
:deep(.tx-big-num .ant-input-number-input) { font-size: 28px; font-weight: 800; text-align: center; height: 48px; line-height: 48px; font-family: var(--font-handwrite); }
.tx-currency { font-size: 28px; font-weight: 800; color: var(--color-primary); }
.tx-value-hint { font-size: 11px; color: var(--color-text-tertiary); font-weight: 600; }
.tx-unit-label { font-size: 18px; font-weight: 700; color: var(--color-text-secondary); font-family: var(--font-handwrite); }
.tx-section { display: flex; flex-direction: column; gap: 8px; }
.tx-section-label { font-size: 12px; font-weight: 600; color: var(--color-text-secondary); text-transform: uppercase; letter-spacing: 0.05em; }
.tx-info-chip { display: inline-flex; align-items: center; gap: 6px; padding: 8px 12px; border-radius: 10px; background: var(--color-bg); border: 1px solid var(--color-border); font-size: 12px; color: var(--color-text-secondary); width: fit-content; }

/* Category Grid */
.tx-cat-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
@media (min-width: 480px) { .tx-cat-grid { grid-template-columns: repeat(4, 1fr); } }

/* Task/Event Toggle */
.tx-toggle-row { display: flex; gap: 4px; background: var(--color-bg); border-radius: 10px; padding: 3px; border: 1px solid var(--color-border); }
.tx-toggle-option { flex: 1; display: flex; align-items: center; justify-content: center; gap: 6px; padding: 8px; border-radius: 8px; font-size: 13px; font-weight: 600; color: var(--color-text-secondary); background: transparent; border: none; cursor: pointer; transition: all 0.15s; font-family: var(--font-handwrite); }
.tx-toggle-option:hover:not(.active) { color: var(--color-text); }
.tx-toggle-option.active { background: var(--color-bg-elevated); color: var(--color-primary); box-shadow: 0 1px 3px rgba(0,0,0,0.08); }

/* Recurrence Grid */
.tx-recurrence-grid { display: grid; grid-template-columns: repeat(5, 1fr); gap: 6px; }
.tx-recurrence-btn { display: flex; flex-direction: column; align-items: center; gap: 3px; padding: 8px 2px; border-radius: 8px; font-size: 11px; font-weight: 600; color: var(--color-text-secondary); background: var(--color-bg); border: 1.5px solid var(--color-border); cursor: pointer; transition: all 0.15s; font-family: var(--font-handwrite); }
.tx-recurrence-btn:hover { border-color: var(--color-primary); color: var(--color-primary); }
.tx-recurrence-btn.active { background: var(--color-primary-bg); color: var(--color-primary); border-color: var(--color-primary); }

/* Interval Row */
.tx-interval-row { display: flex; align-items: center; gap: 8px; }
.tx-interval-prefix, .tx-interval-suffix { font-size: 14px; font-weight: 600; color: var(--color-text-secondary); font-family: var(--font-handwrite); }
.tx-interval-input { width: 70px; }
:deep(.tx-interval-input .ant-input-number-input) { text-align: center; font-family: var(--font-handwrite); }

/* Time Picker */
.tx-time-picker { width: 100%; }
:deep(.tx-time-picker .ant-picker-input) { border-radius: 10px; font-family: var(--font-handwrite); }
.tx-cat { display: flex; flex-direction: column; align-items: center; gap: 5px; padding: 8px 2px; border-radius: 12px; border: none; background: transparent; cursor: pointer; transition: all 0.15s; }
.tx-cat:hover { background: var(--color-bg); }
.tx-cat-icon { width: 52px; height: 52px; min-width: 52px; min-height: 52px; border-radius: 50%; display: flex; align-items: center; justify-content: center; background: var(--color-bg); color: var(--color-text-secondary); transition: all 0.2s; flex-shrink: 0; }
.tx-cat-text { font-size: 11px; font-weight: 600; color: var(--color-text-secondary); transition: color 0.15s; }
.tx-cat.selected .tx-cat-text { color: var(--color-text); }
.tx-cat-add .tx-cat-icon-add { border: 2px dashed var(--color-border); background: transparent; color: var(--color-text-tertiary); }
.tx-cat-add:hover .tx-cat-icon-add { border-color: var(--color-primary); color: var(--color-primary); }

.tx-label { font-size: 12px; font-weight: 600; color: var(--color-text-secondary); }
.tx-input { width: 100%; height: 40px; border-radius: 10px; font-family: var(--font-handwrite); }
.tx-textarea { height: auto; }
:deep(.tx-input.ant-input), :deep(.tx-input textarea) { border-radius: 10px; border: 1.5px solid var(--color-border); font-family: var(--font-handwrite); }
:deep(.tx-input:focus) { border-color: var(--color-primary); }

/* Icon Picker Grid (BeeCount CategorySelector style) */
.icon-grid { display: grid; grid-template-columns: repeat(7, 1fr); gap: 6px; }
@media (min-width: 480px) { .icon-grid { grid-template-columns: repeat(7, 1fr); } }
.icon-cell {
  width: 100%; aspect-ratio: 1; display: flex; align-items: center; justify-content: center;
  border-radius: 10px; border: 1.5px solid var(--color-border); background: var(--color-bg);
  color: var(--color-text-secondary); cursor: pointer; transition: all 0.15s;
}
.icon-cell:hover { border-color: var(--color-primary); color: var(--color-primary); background: var(--color-primary-bg); }
.icon-cell.selected { border-color: var(--color-primary); color: var(--color-primary); background: var(--color-primary-bg); box-shadow: 0 0 0 2px var(--color-primary); }

.tx-footer { display: flex; justify-content: flex-end; gap: 8px; padding: 14px 20px; border-top: 1px solid var(--color-border); flex-shrink: 0; }
.tx-btn { padding: 8px 20px; border-radius: 10px; font-size: 14px; font-weight: 600; cursor: pointer; transition: all 0.15s; border: 1.5px solid var(--color-border); font-family: var(--font-handwrite); }
.tx-btn.cancel { background: transparent; color: var(--color-text-secondary); }
.tx-btn.cancel:hover { background: var(--color-bg); color: var(--color-text); }
.tx-btn.save { background: var(--color-primary); color: white; border-color: var(--color-primary); }
.tx-btn.save:hover { opacity: 0.9; transform: translateY(-1px); }

.modal-enter-active, .modal-leave-active { transition: opacity 0.2s; }
.modal-enter-active .tx-dialog, .modal-leave-active .tx-dialog { transition: transform 0.2s, opacity 0.2s; }
.modal-enter-from, .modal-leave-to { opacity: 0; }
.modal-enter-from .tx-dialog { transform: scale(0.95) translateY(10px); opacity: 0; }
.modal-leave-to .tx-dialog { transform: scale(0.95) translateY(10px); opacity: 0; }
</style>
