<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { usePetStore } from '@/stores/pet'
import { useAuthStore } from '@/stores/auth'
import { useEventsStore } from '@/stores/events'
import { useI18n } from 'vue-i18n'
import { MOCK_PET_PROFILES, type PetProfile } from '@/mock/data'
import {
  Pencil,
  Plus,
  Mars,
  Venus,
  Cake,
  Heart,
  Star,
  Check,
  X,
  PawPrint,
} from 'lucide-vue-next'
import { message } from 'ant-design-vue'
import StatsCard from '@/components/common/StatsCard.vue'
import StatsGrid from '@/components/common/StatsGrid.vue'
import AvatarUpload from '@/components/common/AvatarUpload.vue'
import DatePickerInput from '@/components/common/DatePickerInput.vue'
import DatabaseStatsPanel from '@/components/common/DatabaseStatsPanel.vue'
import EmptyState from '@/components/common/EmptyState.vue'
import { usePetConfig } from '@/composables/usePetConfig'
import { formatCalendarDuration } from '@/utils/calendarDuration'
import { mediaApi } from '@/api/media'
import MediaDisplay from '@/components/common/MediaDisplay.vue'
import PetLessonTool from '@/components/common/PetLessonTool.vue'

const petStore = usePetStore()
const authStore = useAuthStore()
const eventsStore = useEventsStore()
const { t } = useI18n()
const currentPet = computed(() => petStore.currentPet)
const {
  typeOptions,
  loadPetConfig,
  breedOptionsForType,
  colorOptionsForBreed,
  getTypeLabel: configTypeLabel,
  getBreedLabel: configBreedLabel,
  getColorLabel: configColorLabel,
} = usePetConfig()

onMounted(() => {
  loadPetConfig()
})

// ========= 内联编辑状态 =========
// 每个字段独立控制编辑状态，value 存储编辑中的临时值
const editingField = ref<string | null>(null)
const editValue = ref<any>(null)

function startEdit(field: string, currentValue: any) {
  editingField.value = field
  editValue.value = currentValue ?? ''
}

function cancelEdit() {
  editingField.value = null
  editValue.value = null
}

async function saveField(field: string) {
  if (!currentPet.value) return
  const petId = currentPet.value.id
  const val = editValue.value
  const oldVal = (currentPet.value as any)[field]

  // 验证
  if (field === 'name' && (!val || !val.trim())) {
    message.warning(t('profile.warning.nameRequired'))
    return
  }

  const nullableFields = new Set(['color', 'birth_date', 'contract_date', 'band_number', 'birthplace', 'breeder', 'notes', 'allergies', 'medical_history'])
  if (field === 'acquisition_price' && val !== '' && val !== null && (!Number.isFinite(Number(val)) || Number(val) < 0)) {
    message.warning(t('common.error.operationFailed'))
    return
  }
  const normalizedValue = field === 'acquisition_price' ? (val === '' || val == null ? null : Number(val)) : field === 'species' && val == null ? '' : val
  const payload: Record<string, any> = { [field]: nullableFields.has(field) && (val === '' || val == null) ? null : normalizedValue }
  if (field === 'type' && val !== oldVal) {
    payload.species = ''
    payload.color = null
  }
  if (field === 'species' && normalizedValue !== oldVal) {
    payload.color = null
  }

  // 更新宠物信息
  try {
    const result = await petStore.updatePet(petId, payload)
    if (!result) throw new Error('Pet update was not applied')
  } catch {
    message.error(t('common.error.operationFailed'))
    return
  }
  if (currentPet.value?.id !== petId) return

  // 记录事件审计
  const fieldLabels = (): Record<string, string> => ({
    name: t('profile.field.name'),
    type: t('profile.field.type'),
    species: t('profile.field.species'),
    color: t('profile.field.color'),
    gender: t('profile.field.gender'),
    birth_date: t('profile.field.birthDate'),
    contract_date: t('profile.field.contractDate'),
    acquisition_price: t('profile.field.acquisitionPrice'),
    notes: t('profile.field.notes'),
  })
  const labels = fieldLabels()
  const label = labels[field] || field
  if (oldVal !== val) {
    await eventsStore.addRecord({
      date: new Date().toISOString().slice(0, 16),
      record_type: 'profile_change',
      description: t('profile.event.changedLabel', { label }),
      notes: `${label}: ${oldVal || t('common.value.empty')} → ${val || t('common.value.empty')}`,
      event_category: 'system',
    })
  }

  editingField.value = null
  editValue.value = null
  message.success(t('profile.success.saved'))
}

// ========= 标签数据 =========
type PetTagGroup = 'personality_tags' | 'habit_tags'
const tags = ref<Array<{ value: string; group: PetTagGroup }>>([])
const showTagInput = ref(false)
const newTagGroup = ref<PetTagGroup>('personality_tags')
const newTagValue = ref('')

const tagColors = [
  '#ff8c42', '#10b981', '#3b82f6', '#8b5cf6', '#f59e0b',
  '#ec4899', '#14b8a6', '#6366f1', '#ef4444', '#06b6d4',
]

// 获取品种显示名称
function getSpeciesLabel(type: string, species: string): string {
  if (!species) return t('profile.value.notFilled')
  return configBreedLabel(type, species)
}

// 获取颜色显示名称
function getColorLabel(type: string, species: string, color: string): string {
  if (!color) return t('profile.value.notFilled')
  return configColorLabel(type, species, color)
}

// 获取完整的宠物描述
function getPetDescription(pet: any): string {
  if (!pet) return ''
  const parts = []
  parts.push(getPetTypeLabel(pet.type))
  if (pet.species) {
    parts.push(getSpeciesLabel(pet.type, pet.species))
  }
  if (pet.color) {
    parts.push(getColorLabel(pet.type, pet.species, pet.color))
  }
  return parts.join(' · ')
}

// 获取品种选项列表
const currentSpeciesOptions = computed(() => {
  if (!currentPet.value) return []
  return breedOptionsForType(currentPet.value.type)
})

// 获取颜色选项列表
const currentColorOptions = computed(() => {
  if (!currentPet.value) return []
  return colorOptionsForBreed(currentPet.value.type, currentPet.value.species || '')
})

// 当前宠物的档案数据
const profile = computed<PetProfile>(() => {
  const petId = petStore.activePetId
  const fallback = MOCK_PET_PROFILES[petId || ''] || {
    neutered: null,
    allergies: '',
    medical_history: '',
    personality_tags: [],
    habit_tags: [],
    contract_date: '',
  }
  const pet = currentPet.value
  if (!pet) return fallback
  return {
    ...fallback,
    personality_tags: pet.personality_tags || [],
    habit_tags: pet.habit_tags || [],
    contract_date: pet.contract_date || '',
    neutered: pet.neutered ?? null,
    allergies: pet.allergies || '',
    medical_history: pet.medical_history || '',
  }
})

// 展示时保留各标签的原分组
watch(profile, (p) => {
  tags.value = [
    ...p.personality_tags.map(value => ({ value, group: 'personality_tags' as const })),
    ...p.habit_tags.map(value => ({ value, group: 'habit_tags' as const })),
  ]
}, { immediate: true })

let tagRevision = 0
watch(() => currentPet.value?.id, () => {
  tagRevision++
  editingField.value = null
  editValue.value = null
  healthEditingField.value = null
  healthEditValue.value = null
  showTagInput.value = false
  newTagValue.value = ''
})

// 计算年龄
const age = computed(() => formatCalendarDuration(currentPet.value?.birth_date, {
  year: t('common.unit.years'), month: t('common.unit.months'),
  lessThanMonth: t('common.duration.lessThanMonth'),
}))

// 计算契约时长
const contractDuration = computed(() => formatCalendarDuration(profile.value.contract_date, {
  year: t('common.unit.year'), month: t('common.unit.months'),
  lessThanMonth: t('common.duration.lessThanMonth'),
}))

// 星座
const zodiac = computed(() => {
  if (!currentPet.value?.birth_date) return ''
  const date = new Date(currentPet.value.birth_date)
  const month = date.getMonth() + 1
  const day = date.getDate()
  const signs = [t('zodiac.capricorn'), t('zodiac.aquarius'), t('zodiac.pisces'), t('zodiac.aries'), t('zodiac.taurus'), t('zodiac.gemini'), t('zodiac.cancer'), t('zodiac.leo'), t('zodiac.virgo'), t('zodiac.libra'), t('zodiac.scorpio'), t('zodiac.sagittarius')]
  const dates = [20, 19, 21, 20, 21, 22, 23, 23, 23, 24, 22, 22]
  return signs[month - (day < dates[month - 1] ? 1 : 0)] || ''
})

function getPetTypeLabel(type: string) {
  return configTypeLabel(type)
}

// 统计卡片数据
const stats = computed(() => [
  { icon: Cake, label: t('profile.stats.age'), value: age.value || t('common.value.unknown'), color: '#f59e0b' },
  { icon: Heart, label: t('profile.stats.companionDuration'), value: contractDuration.value || t('common.value.unknown'), color: '#ec4899' },
  { icon: Star, label: t('profile.stats.zodiac'), value: zodiac.value || t('common.value.unknown'), color: '#8b5cf6' },
])

// ========= 标签操作 =========
async function addTag(group: PetTagGroup) {
  const tag = newTagValue.value.trim()
  if (!tag) return
  if (tags.value.some(item => item.group === group && item.value === tag)) {
    message.warning(t('profile.warning.tagExists'))
    return
  }
  const previousTags = [...tags.value]
  const petId = currentPet.value?.id
  if (!petId) return
  const revision = ++tagRevision
  tags.value.push({ value: tag, group })
  const payload = { [group]: tags.value.filter(item => item.group === group).map(item => item.value) }
  try {
    const result = await petStore.updatePet(petId, payload)
    if (!result) throw new Error('Pet tag update was not applied')
  } catch {
    if (revision !== tagRevision || currentPet.value?.id !== petId) return
    tags.value = previousTags
    message.error(t('common.error.operationFailed'))
    return
  }
  if (revision !== tagRevision || currentPet.value?.id !== petId || newTagValue.value.trim() !== tag) return
  newTagValue.value = ''
  showTagInput.value = false
}

async function removeTag(tag: string, group: PetTagGroup) {
  const previousTags = [...tags.value]
  const petId = currentPet.value?.id
  if (!petId) return
  const revision = ++tagRevision
  tags.value = tags.value.filter(item => !(item.value === tag && item.group === group))
  const payload = { [group]: tags.value.filter(item => item.group === group).map(item => item.value) }
  try {
    const result = await petStore.updatePet(petId, payload)
    if (!result) throw new Error('Pet tag update was not applied')
  } catch {
    if (revision !== tagRevision || currentPet.value?.id !== petId) return
    tags.value = previousTags
    message.error(t('common.error.operationFailed'))
    return
  }
}

// ========= 头像/封面 =========
const avatarUrl = ref('')
const coverUrl = ref('')
type PetMediaTarget = 'avatar' | 'cover'
const mediaOperation = { avatar: 0, cover: 0 }
let mediaDisposed = false

function mediaField(target: PetMediaTarget) {
  return target === 'avatar' ? 'avatar_url' : 'cover_url'
}

function petMediaValue(target: PetMediaTarget) {
  const pet = currentPet.value
  return target === 'avatar' ? pet?.avatar_url || '' : pet?.cover_url || ''
}

function setMediaPreview(target: PetMediaTarget, value: string) {
  if (target === 'avatar') avatarUrl.value = value
  else coverUrl.value = value
}

function invalidateMediaOperations() {
  mediaOperation.avatar++
  mediaOperation.cover++
}

function beginMediaOperation(target: PetMediaTarget) {
  const petId = currentPet.value?.id
  const userId = authStore.user?.id
  const token = authStore.token
  const operation = ++mediaOperation[target]
  return {
    petId,
    isCurrent: () => !mediaDisposed &&
      mediaOperation[target] === operation &&
      currentPet.value?.id === petId &&
      authStore.user?.id === userId &&
      authStore.token === token,
  }
}

function isDurableMediaUrl(value: string) {
  return /^(\/uploads\/|https?:\/\/)/i.test(value)
}

watch([() => currentPet.value?.id, () => authStore.user?.id, () => authStore.token], () => {
  invalidateMediaOperations()
  avatarUrl.value = currentPet.value?.avatar_url || ''
  coverUrl.value = currentPet.value?.cover_url || ''
}, { immediate: true })

watch(() => currentPet.value, (pet) => {
  if (!pet) return
  if (!avatarUrl.value.startsWith('blob:')) avatarUrl.value = pet.avatar_url || ''
  if (!coverUrl.value.startsWith('blob:')) coverUrl.value = pet.cover_url || ''
})

async function handleMediaChange(target: PetMediaTarget, file: File, _previewUrl: string) {
  const originalUrl = petMediaValue(target)
  const operation = beginMediaOperation(target)
  if (!operation.petId) {
    setMediaPreview(target, originalUrl)
    return
  }
  try {
    const uploaded = await mediaApi.upload(operation.petId, file)
    if (!operation.isCurrent()) return
    if (!isDurableMediaUrl(uploaded.url)) throw new Error('Invalid media URL')
    const result = await petStore.updatePet(operation.petId, {
      [mediaField(target)]: uploaded.url,
    })
    if (!operation.isCurrent()) return
    if (!result) throw new Error('Pet media update was not applied')
    setMediaPreview(target, uploaded.url)
  } catch {
    if (!operation.isCurrent()) return
    setMediaPreview(target, originalUrl)
    message.error(t('common.error.operationFailed'))
  }
}

async function handleMediaRemove(target: PetMediaTarget) {
  const originalUrl = petMediaValue(target)
  const operation = beginMediaOperation(target)
  if (!operation.petId) {
    setMediaPreview(target, originalUrl)
    return
  }
  try {
    const result = await petStore.updatePet(operation.petId, {
      [mediaField(target)]: '',
    })
    if (!operation.isCurrent()) return
    if (!result) throw new Error('Pet media removal was not applied')
    setMediaPreview(target, '')
  } catch {
    if (!operation.isCurrent()) return
    setMediaPreview(target, originalUrl)
    message.error(t('common.error.operationFailed'))
  }
}


onBeforeUnmount(() => {
  mediaDisposed = true
  invalidateMediaOperations()
})

const coverBlur = ref(12)
const coverOffset = ref(0)

// ========= 健康信息内联编辑 =========
const healthEditingField = ref<string | null>(null)
const healthEditValue = ref<any>(null)

function startHealthEdit(field: string, currentValue: any) {
  healthEditingField.value = field
  healthEditValue.value = currentValue ?? ''
}

function cancelHealthEdit() {
  healthEditingField.value = null
  healthEditValue.value = null
}

async function saveHealthField(field: 'neutered' | 'allergies' | 'medical_history') {
  if (!currentPet.value) return
  const petId = currentPet.value.id
  const value = field !== 'neutered' && (healthEditValue.value === '' || healthEditValue.value == null)
    ? null
    : healthEditValue.value
  try {
    const result = await petStore.updatePet(petId, { [field]: value })
    if (!result) throw new Error('Pet health update was not applied')
  } catch {
    message.error(t('common.error.operationFailed'))
    return
  }
  if (currentPet.value?.id !== petId) return
  healthEditingField.value = null
  healthEditValue.value = null
  message.success(t('profile.success.healthUpdated'))
}
</script>

<template>
  <div class="pet-profile" v-if="currentPet">
    <!-- 头像区域 -->
    <div
      class="avatar-section"
      :style="{
        '--cover-blur': coverBlur + 'px',
        '--cover-offset': coverOffset + '%',
      }"
    >
      <MediaDisplay :src="coverUrl || avatarUrl" class="cover-background" alt="" />
      <div class="cover-settings">
        <div class="cover-settings-top">
          <AvatarUpload
            v-model="coverUrl"
            mode="cover"
            :size="48"
            @change="(file, preview) => handleMediaChange('cover', file, preview)"
            @remove="handleMediaRemove('cover')"
          />
          <span class="cover-settings-label">{{ t('profile.cover.clickToChange') }}</span>
        </div>
        <div class="cover-setting-row">
          <span class="cover-setting-label">{{ t('profile.cover.blur') }}</span>
          <a-slider v-model:value="coverBlur" :min="0" :max="30" :step="1" class="cover-slider" />
        </div>
        <div class="cover-setting-row">
          <span class="cover-setting-label">{{ t('profile.cover.position') }}</span>
          <a-slider v-model:value="coverOffset" :min="-50" :max="50" :step="1" class="cover-slider" />
        </div>
      </div>
      <AvatarUpload
        v-model="avatarUrl"
        :size="100"
        class="avatar-ring"
        @change="(file, preview) => handleMediaChange('avatar', file, preview)"
        @remove="handleMediaRemove('avatar')"
      />
      <h1 class="pet-name">{{ currentPet.name }}</h1>
      <p class="pet-species">{{ getPetDescription(currentPet) }}</p>
    </div>

    <!-- 统计卡片 -->
    <PetLessonTool placement="profile" />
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

    <!-- 基本信息 - 内联编辑 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title">
          <span>{{ t('profile.section.basicInfo') }}</span>
        </div>
      </template>

      <div class="info-grid">
        <!-- 昵称 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.name') }}</span>
          <div v-if="editingField === 'name'" class="inline-edit">
            <a-input v-model:value="editValue" :placeholder="t('profile.placeholder.petName')" size="small" @press-enter="saveField('name')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('name')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('name', currentPet.name)">
            <span class="info-value">{{ currentPet.name }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 类型 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.type') }}</span>
          <div v-if="editingField === 'type'" class="inline-edit">
            <a-select v-model:value="editValue" size="small" style="width: 100%;">
              <a-select-option v-for="t in typeOptions" :key="t.value" :value="t.value">{{ t.label }}</a-select-option>
            </a-select>
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('type')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('type', currentPet.type)">
            <span class="info-value">{{ getPetTypeLabel(currentPet.type) }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 品种 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.species') }}</span>
          <div v-if="editingField === 'species'" class="inline-edit">
            <a-select
              v-model:value="editValue"
              size="small"
              style="width: 100%;"
              show-search
              allow-clear
              :filter-option="(input: string, option: any) => option.label.toLowerCase().includes(input.toLowerCase())"
            >
              <a-select-option v-for="s in currentSpeciesOptions" :key="s.value" :value="s.value" :label="s.label">
                {{ s.label }}
              </a-select-option>
            </a-select>
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('species')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('species', currentPet.species)">
            <span class="info-value">{{ getSpeciesLabel(currentPet.type, currentPet.species || '') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 颜色/毛色 -->
        <div class="info-item" v-if="currentColorOptions.length > 0 || (currentPet as any).color">
          <span class="info-label">{{ t('profile.field.color') }}</span>
          <div v-if="editingField === 'color'" class="inline-edit">
            <a-select
              v-model:value="editValue"
              size="small"
              style="width: 100%;"
              show-search
              allow-clear
              :filter-option="(input: string, option: any) => option.label.toLowerCase().includes(input.toLowerCase())"
            >
              <a-select-option v-for="c in currentColorOptions" :key="c.value" :value="c.value" :label="c.label">
                {{ c.label }}
              </a-select-option>
            </a-select>
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('color')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('color', (currentPet as any).color)">
            <span class="info-value">{{ getColorLabel(currentPet.type, currentPet.species || '', (currentPet as any).color || '') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 性别 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.gender') }}</span>
          <div v-if="editingField === 'gender'" class="inline-edit">
            <a-radio-group v-model:value="editValue" size="small">
              <a-radio-button value="male">{{ t('common.gender.male') }}</a-radio-button>
              <a-radio-button value="female">{{ t('common.gender.female') }}</a-radio-button>
              <a-radio-button value="unknown">{{ t('common.gender.unknown') }}</a-radio-button>
            </a-radio-group>
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('gender')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('gender', currentPet.gender || 'unknown')">
            <a-tag :color="currentPet.gender === 'male' ? 'blue' : currentPet.gender === 'female' ? 'pink' : 'default'">
              <Mars v-if="currentPet.gender === 'male'" :size="14" />
              <Venus v-else-if="currentPet.gender === 'female'" :size="14" />
              {{ currentPet.gender === 'male' ? t('common.gender.male') : currentPet.gender === 'female' ? t('common.gender.female') : t('common.gender.unknown') }}
            </a-tag>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 出生日期 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.birthDate') }}</span>
          <div v-if="editingField === 'birth_date'" class="inline-edit">
            <DatePickerInput v-model="editValue" :placeholder="t('profile.placeholder.selectBirthDate')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('birth_date')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('birth_date', currentPet.birth_date)">
            <span class="info-value">{{ currentPet.birth_date || t('profile.value.notFilled') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 开始饲养 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.acquisitionPrice') }}</span>
          <div v-if="editingField === 'acquisition_price'" class="inline-edit">
            <a-input-number v-model:value="editValue" :min="0" :max="999999999" :precision="2" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('acquisition_price')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('acquisition_price', currentPet?.acquisition_price)">
            <span class="info-value">{{ currentPet?.acquisition_price ?? t('profile.value.notFilled') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>
        <div v-for="custom in currentPet?.custom_profile_fields || []" :key="custom.id" class="info-item">
          <span class="info-label">{{ custom.title }}</span>
          <span class="info-value">{{ custom.content || t('profile.value.notFilled') }}</span>
        </div>
        <details v-if="currentPet?.profile_field_order?.length || currentPet?.hidden_profile_fields?.length" class="info-item">
          <summary>{{ t('profile.field.customFields') }}</summary>
          <div><span class="info-label">{{ t('profile.field.fieldOrder') }}: </span>{{ currentPet?.profile_field_order?.join(' · ') || t('profile.field.defaultLayout') }}</div>
          <div><span class="info-label">{{ t('profile.field.hiddenFields') }}: </span>{{ currentPet?.hidden_profile_fields?.join(' · ') || t('profile.field.defaultLayout') }}</div>
        </details>
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.contractDate') }}</span>
          <div v-if="editingField === 'contract_date'" class="inline-edit">
            <DatePickerInput v-model="editValue" :placeholder="t('profile.placeholder.selectContractDate')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('contract_date')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('contract_date', (currentPet as any).contract_date)">
            <span class="info-value">{{ (currentPet as any).contract_date || t('profile.value.notFilled') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 脚环号 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.bandNumber') }}</span>
          <div v-if="editingField === 'band_number'" class="inline-edit">
            <a-input v-model:value="editValue" :placeholder="t('profile.placeholder.bandNumber')" size="small" @press-enter="saveField('band_number')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('band_number')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('band_number', (currentPet as any).band_number)">
            <span class="info-value">{{ (currentPet as any).band_number || t('profile.value.notFilled') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 出生地 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.birthplace') }}</span>
          <div v-if="editingField === 'birthplace'" class="inline-edit">
            <a-input v-model:value="editValue" :placeholder="t('profile.placeholder.birthplace')" size="small" @press-enter="saveField('birthplace')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('birthplace')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('birthplace', (currentPet as any).birthplace)">
            <span class="info-value">{{ (currentPet as any).birthplace || t('profile.value.notFilled') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 繁殖者 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.breeder') }}</span>
          <div v-if="editingField === 'breeder'" class="inline-edit">
            <a-input v-model:value="editValue" :placeholder="t('profile.placeholder.breeder')" size="small" @press-enter="saveField('breeder')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('breeder')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('breeder', (currentPet as any).breeder)">
            <span class="info-value">{{ (currentPet as any).breeder || t('profile.value.notFilled') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 备注 -->
        <div class="info-item full-width">
          <span class="info-label">{{ t('profile.field.notes') }}</span>
          <div v-if="editingField === 'notes'" class="inline-edit">
            <a-textarea v-model:value="editValue" :auto-size="{ minRows: 2, maxRows: 4 }" :placeholder="t('profile.placeholder.addNotes')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('notes')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('notes', currentPet.notes)">
            <span class="info-value">{{ currentPet.notes || t('common.value.none') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>
      </div>
    </a-card>

    <!-- 标签 -->
    <a-card :title="t('profile.section.tags')" class="section-card">
      <div class="tags-section">
        <div class="tags-list">
          <span
            v-for="(tag, i) in tags"
            :key="`${tag.group}:${tag.value}:${i}`"
            class="tag-item"
            :style="{ '--tag-color': tagColors[i % tagColors.length] }"
            @click="removeTag(tag.value, tag.group)"
          >
            <small>{{ tag.group === 'personality_tags' ? t('profile.tags.personality') : t('profile.tags.habits') }}</small>
            {{ tag.value }}
            <span class="tag-close">&times;</span>
          </span>
          <div v-if="showTagInput" class="tag-input-wrapper">
            <a-input
              v-model:value="newTagValue"
              size="small"
              :placeholder="t('profile.placeholder.newTag')"
              @press-enter="addTag(newTagGroup)"
              @blur="addTag(newTagGroup)"
              style="width: 100px"
            />
          </div>
          <template v-else>
            <span class="tag-item tag-add" @click="newTagGroup = 'personality_tags'; showTagInput = true">
              <Plus :size="12" /> {{ t('profile.tags.addPersonality') }}
            </span>
            <span class="tag-item tag-add" @click="newTagGroup = 'habit_tags'; showTagInput = true">
              <Plus :size="12" /> {{ t('profile.tags.addHabit') }}
            </span>
          </template>
        </div>
      </div>
    </a-card>

    <!-- 健康信息 - 内联编辑 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title">
          <span>{{ t('profile.section.healthInfo') }}</span>
        </div>
      </template>

      <div class="info-grid">
        <!-- 绝育状态 -->
        <div class="info-item">
          <span class="info-label">{{ t('profile.field.neutered') }}</span>
          <div v-if="healthEditingField === 'neutered'" class="inline-edit">
            <a-radio-group v-model:value="healthEditValue" size="small">
              <a-radio-button :value="true">{{ t('profile.neutered.yes') }}</a-radio-button>
              <a-radio-button :value="false">{{ t('profile.neutered.no') }}</a-radio-button>
              <a-radio-button :value="null">{{ t('profile.neutered.unknown') }}</a-radio-button>
            </a-radio-group>
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveHealthField('neutered')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelHealthEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startHealthEdit('neutered', profile.neutered)">
            <a-tag :color="profile.neutered === true ? 'green' : profile.neutered === false ? 'orange' : 'default'">
              {{ profile.neutered === true ? t('profile.neutered.yes') : profile.neutered === false ? t('profile.neutered.no') : t('profile.neutered.unknown') }}
            </a-tag>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 过敏信息 -->
        <div class="info-item full-width">
          <span class="info-label">{{ t('profile.field.allergies') }}</span>
          <div v-if="healthEditingField === 'allergies'" class="inline-edit">
            <a-input v-model:value="healthEditValue" :placeholder="t('profile.placeholder.allergies')" size="small" @press-enter="saveHealthField('allergies')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveHealthField('allergies')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelHealthEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startHealthEdit('allergies', profile.allergies)">
            <span class="info-value">{{ profile.allergies || t('common.value.none') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 病史 -->
        <div class="info-item full-width">
          <span class="info-label">{{ t('profile.field.medicalHistory') }}</span>
          <div v-if="healthEditingField === 'medical_history'" class="inline-edit">
            <a-textarea v-model:value="healthEditValue" :auto-size="{ minRows: 2, maxRows: 4 }" :placeholder="t('profile.placeholder.medicalHistory')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveHealthField('medical_history')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelHealthEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startHealthEdit('medical_history', profile.medical_history)">
            <span class="info-value">{{ profile.medical_history || t('common.value.none') }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>
      </div>
    </a-card>

    <!-- 数据存储统计 -->
    <DatabaseStatsPanel />
  </div>
  <EmptyState
    v-else
    :icon="PawPrint"
    :text="t('common.empty.noPet')"
    :description="t('common.empty.noPetDesc')"
    :action-text="t('common.empty.addPet')"
    action-path="/settings"
  />
</template>

<style scoped>
.pet-profile {
  display: flex;
  flex-direction: column;
  gap: var(--space-lg);
}

/* 头像区域 */
.avatar-section {
  --cover-blur: 12px;
  --cover-offset: 0%;
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  padding: 48px 20px 32px;
  border-radius: 16px;
  border: none;
  overflow: hidden;
  transition: all 0.3s ease;
}

.avatar-section > .cover-background {
  position: absolute;
  inset: 0;
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: center calc(50% + var(--cover-offset));
  filter: blur(var(--cover-blur)) brightness(1.05);
  transform: scale(1.15);
  z-index: 0;
}

.avatar-section::after {
  content: '';
  position: absolute;
  inset: 0;
  background:
    linear-gradient(to bottom, rgba(0,0,0,0.05) 0%, rgba(0,0,0,0.45) 100%);
  z-index: 1;
}

.avatar-section > :not(.cover-background) {
  position: relative;
  z-index: 2;
}

.cover-settings {
  position: absolute;
  top: 10px;
  right: 10px;
  z-index: 3;
  width: 220px;
  background: var(--color-bg-elevated);
  backdrop-filter: blur(12px);
  border-radius: 12px;
  padding: 12px;
  border: 1px solid var(--color-border);
  box-shadow: var(--shadow-md);
  opacity: 0;
  pointer-events: none;
  transform: translateY(-4px);
  transition: all 0.25s ease;
}

.avatar-section:hover .cover-settings {
  opacity: 1;
  pointer-events: auto;
  transform: translateY(0);
}

.cover-settings-top {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-bottom: 10px;
  padding-bottom: 10px;
  border-bottom: 1px solid var(--color-border);
}

.cover-settings-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
}

.cover-setting-row {
  display: flex;
  align-items: center;
  gap: 8px;
}

.cover-setting-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  width: 40px;
  flex-shrink: 0;
}

.cover-slider {
  flex: 1;
}

.pet-name {
  font-size: var(--font-size-xl);
  font-weight: 700;
  color: #fff;
  margin: 0;
  text-shadow: 0 1px 6px rgba(0, 0, 0, 0.4);
}

.pet-species {
  font-size: var(--font-size-sm);
  color: rgba(255, 255, 255, 0.85);
  margin: 4px 0 0 0;
  text-shadow: 0 1px 4px rgba(0, 0, 0, 0.35);
}

.avatar-ring {
  border: 3px solid rgba(255, 255, 255, 0.9);
  border-radius: 50%;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.2);
}

/* 信息网格 */
.section-card {
  border-radius: var(--sketch-radius);
}

.card-title {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
  min-width: 0;
  gap: 8px;
}

.card-title > span {
  flex-shrink: 0;
  font-weight: 700;
  color: var(--color-text);
}

.info-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: var(--space-md);
}

.info-item {
  display: flex;
  flex-direction: column;
  gap: var(--space-xs);
}

.info-item.full-width {
  grid-column: span 2;
}

.info-label {
  font-size: var(--font-size-xs);
  color: var(--color-text-tertiary);
}

.info-value {
  font-size: var(--font-size-sm);
  color: var(--color-text);
}

/* 内联编辑行 - 可点击 */
.info-value-row {
  display: flex;
  align-items: center;
  gap: 6px;
  cursor: pointer;
  padding: 4px 8px;
  border-radius: 8px;
  border: 1.5px solid transparent;
  transition: all 0.2s ease;
  min-height: 32px;
}

.info-value-row:hover {
  background: var(--color-primary-bg);
  border-color: var(--color-border);
}

.edit-dot {
  color: var(--color-text-tertiary);
  opacity: 0;
  transition: opacity 0.2s ease;
  flex-shrink: 0;
}

.info-value-row:hover .edit-dot {
  opacity: 1;
  color: var(--color-primary);
}

/* 内联编辑组件 */
.inline-edit {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.inline-edit-actions {
  display: flex;
  gap: 4px;
}

.inline-btn {
  width: 28px;
  height: 28px;
  min-height: 28px !important;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 8px;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  cursor: pointer;
  transition: all 0.15s ease;
}

.inline-btn.save {
  color: var(--color-success);
  border-color: var(--color-success);
}

.inline-btn.save:hover {
  background: var(--color-success-bg);
}

.inline-btn.cancel {
  color: var(--color-text-tertiary);
}

.inline-btn.cancel:hover {
  background: var(--color-bg-warm);
  color: var(--color-text);
}

/* 标签区域 */
.tags-section {
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
}

.tags-list {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  align-items: center;
}

.tag-item {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 4px 10px;
  border-radius: 8px;
  font-size: 13px;
  font-weight: 600;
  color: var(--tag-color, #ff8c42);
  background: color-mix(in srgb, var(--tag-color, #ff8c42) 10%, transparent);
  border: 1.5px solid color-mix(in srgb, var(--tag-color, #ff8c42) 30%, transparent);
  cursor: pointer;
  transition: all 0.2s ease;
  white-space: nowrap;
}

.tag-item:hover {
  background: color-mix(in srgb, var(--tag-color, #ff8c42) 20%, transparent);
  transform: translateY(-1px);
  box-shadow: 0 2px 8px color-mix(in srgb, var(--tag-color, #ff8c42) 20%, transparent);
}

.tag-item:active {
  transform: scale(0.95);
}

.tag-close {
  font-size: 14px;
  line-height: 1;
  opacity: 0.5;
  transition: opacity 0.2s;
}

.tag-item:hover .tag-close {
  opacity: 1;
}

.tag-add {
  color: var(--color-text-tertiary);
  background: var(--color-bg-warm);
  border: 1.5px solid var(--color-border);
}

.tag-add:hover {
  color: var(--color-primary);
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
  box-shadow: none;
}

.tag-input-wrapper {
  display: inline-flex;
}

/* 空状态 */
.empty-state {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 400px;
}

/* 响应式 */
@media (max-width: 768px) {
  .info-grid {
    grid-template-columns: 1fr;
  }

  .info-item.full-width {
    grid-column: span 1;
  }

  .avatar-section .cover-settings {
    position: relative;
    inset: auto;
    order: 1;
    width: min(100%, 320px);
    box-sizing: border-box;
    margin-top: 16px;
    opacity: 1;
    pointer-events: auto;
    transform: none;
  }
}
</style>
