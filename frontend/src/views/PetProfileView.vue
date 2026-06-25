<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { usePetStore } from '@/stores/pet'
import { useEventsStore } from '@/stores/events'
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
} from 'lucide-vue-next'
import { message } from 'ant-design-vue'
import StatsCard from '@/components/common/StatsCard.vue'
import StatsGrid from '@/components/common/StatsGrid.vue'
import AvatarUpload from '@/components/common/AvatarUpload.vue'
import DatePickerInput from '@/components/common/DatePickerInput.vue'
import DatabaseStatsPanel from '@/components/common/DatabaseStatsPanel.vue'

const petStore = usePetStore()
const eventsStore = useEventsStore()
const currentPet = computed(() => petStore.currentPet)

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
  const val = editValue.value
  const oldVal = (currentPet.value as any)[field]

  // 验证
  if (field === 'name' && (!val || !val.trim())) {
    message.warning('昵称不能为空')
    return
  }

  // 更新宠物信息
  await petStore.updatePet(currentPet.value.id, { [field]: val })

  // 记录事件审计
  const fieldLabels: Record<string, string> = {
    name: '昵称',
    type: '类型',
    species: '品种',
    gender: '性别',
    birth_date: '出生日期',
    contract_date: '开始饲养日期',
    notes: '备注',
  }
  const label = fieldLabels[field] || field
  if (oldVal !== val) {
    await eventsStore.addRecord({
      date: new Date().toISOString().slice(0, 16),
      record_type: 'profile_change',
      description: `修改了${label}`,
      notes: `${label}: ${oldVal || '(空)'} → ${val || '(空)'}`,
    })
  }

  editingField.value = null
  editValue.value = null
  message.success('已保存')
}

// ========= 标签数据 =========
const tags = ref<string[]>([])
const showTagInput = ref(false)
const newTagValue = ref('')

const tagColors = [
  '#ff8c42', '#10b981', '#3b82f6', '#8b5cf6', '#f59e0b',
  '#ec4899', '#14b8a6', '#6366f1', '#ef4444', '#06b6d4',
]

// 宠物类型选项
const petTypes = [
  { value: 'cat', label: '猫' },
  { value: 'dog', label: '狗' },
  { value: 'bird', label: '鸟' },
  { value: 'fish', label: '鱼' },
  { value: 'rabbit', label: '兔' },
  { value: 'hamster', label: '仓鼠' },
  { value: 'other', label: '其他' },
]

// 当前宠物的档案数据
const profile = computed<PetProfile>(() => {
  const petId = petStore.activePetId
  return MOCK_PET_PROFILES[petId || ''] || {
    neutered: null,
    allergies: '',
    medical_history: '',
    personality_tags: [],
    habit_tags: [],
    contract_date: '',
  }
})

// 初始化标签（合并性格和习惯）
watch(() => petStore.activePetId, () => {
  const p = profile.value
  tags.value = [...new Set([...p.personality_tags, ...p.habit_tags])]
}, { immediate: true })

// 计算年龄
const age = computed(() => {
  if (!currentPet.value?.birth_date) return null
  const birth = new Date(currentPet.value.birth_date)
  const now = new Date()
  const years = now.getFullYear() - birth.getFullYear()
  const months = now.getMonth() - birth.getMonth()
  if (years > 0) return `${years}岁${months > 0 ? months + '个月' : ''}`
  if (months > 0) return `${months}个月`
  const days = Math.floor((now.getTime() - birth.getTime()) / (1000 * 60 * 60 * 24))
  return `${days}天`
})

// 计算契约时长
const contractDuration = computed(() => {
  if (!profile.value.contract_date) return null
  const start = new Date(profile.value.contract_date)
  const now = new Date()
  const years = now.getFullYear() - start.getFullYear()
  const months = now.getMonth() - start.getMonth()
  if (years > 0) return `${years}年${months > 0 ? months + '个月' : ''}`
  if (months > 0) return `${months}个月`
  return '不到1个月'
})

// 星座
const zodiac = computed(() => {
  if (!currentPet.value?.birth_date) return ''
  const date = new Date(currentPet.value.birth_date)
  const month = date.getMonth() + 1
  const day = date.getDate()
  const signs = ['摩羯座', '水瓶座', '双鱼座', '白羊座', '金牛座', '双子座', '巨蟹座', '狮子座', '处女座', '天秤座', '天蝎座', '射手座']
  const dates = [20, 19, 21, 20, 21, 22, 23, 23, 23, 24, 22, 22]
  return signs[month - (day < dates[month - 1] ? 1 : 0)] || ''
})

function getPetTypeLabel(type: string) {
  return petTypes.find(t => t.value === type)?.label || type
}

// 统计卡片数据
const stats = computed(() => [
  { icon: Cake, label: '年龄', value: age.value || '未知', color: '#f59e0b' },
  { icon: Heart, label: '已陪伴', value: contractDuration.value || '未知', color: '#ec4899' },
  { icon: Star, label: '星座', value: zodiac.value || '未知', color: '#8b5cf6' },
])

// ========= 标签操作 =========
function addTag() {
  const tag = newTagValue.value.trim()
  if (!tag) return
  if (tags.value.includes(tag)) {
    message.warning('标签已存在')
    return
  }
  tags.value.push(tag)
  newTagValue.value = ''
  showTagInput.value = false
}

function removeTag(tag: string) {
  tags.value = tags.value.filter(t => t !== tag)
}

// ========= 头像/封面 =========
const avatarUrl = ref('')
const coverUrl = ref('')

watch(() => currentPet.value, (pet) => {
  if (pet) {
    avatarUrl.value = pet.avatar_url || ''
    coverUrl.value = (pet as any).cover_url || ''
  }
}, { immediate: true })

watch(avatarUrl, async (val) => {
  if (currentPet.value && val !== currentPet.value.avatar_url) {
    await petStore.updatePet(currentPet.value.id, { avatar_url: val })
  }
})

watch(coverUrl, async (val) => {
  if (currentPet.value && val !== (currentPet.value as any).cover_url) {
    await petStore.updatePet(currentPet.value.id, { cover_url: val } as any)
  }
})

const coverBlur = ref(12)
const coverOpacity = ref(0.75)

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

async function saveHealthField(_field: string) {
  // TODO: 保存到后端
  healthEditingField.value = null
  healthEditValue.value = null
  message.success('健康信息已更新')
}
</script>

<template>
  <div class="pet-profile" v-if="currentPet">
    <!-- 头像区域 -->
    <div
      class="avatar-section"
      :style="{
        '--cover-bg': `url(${coverUrl || avatarUrl})`,
        '--cover-blur': coverBlur + 'px',
        '--cover-opacity': coverOpacity,
      }"
    >
      <div class="cover-settings">
        <div class="cover-settings-top">
          <AvatarUpload v-model="coverUrl" mode="cover" :size="48" />
          <span class="cover-settings-label">点击更换封面</span>
        </div>
        <div class="cover-setting-row">
          <span class="cover-setting-label">模糊</span>
          <a-slider v-model:value="coverBlur" :min="0" :max="30" :step="1" class="cover-slider" />
        </div>
        <div class="cover-setting-row">
          <span class="cover-setting-label">透明度</span>
          <a-slider v-model:value="coverOpacity" :min="0.3" :max="1" :step="0.05" class="cover-slider" />
        </div>
      </div>
      <AvatarUpload v-model="avatarUrl" :size="100" style="margin-bottom: 12px;" />
      <h1 class="pet-name">{{ currentPet.name }}</h1>
      <p class="pet-species">{{ currentPet.species || getPetTypeLabel(currentPet.type) }}</p>
    </div>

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

    <!-- 基本信息 - 内联编辑 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title">
          <span>基本信息</span>
        </div>
      </template>

      <div class="info-grid">
        <!-- 昵称 -->
        <div class="info-item">
          <span class="info-label">昵称</span>
          <div v-if="editingField === 'name'" class="inline-edit">
            <a-input v-model:value="editValue" placeholder="宠物名称" size="small" @press-enter="saveField('name')" />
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
          <span class="info-label">类型</span>
          <div v-if="editingField === 'type'" class="inline-edit">
            <a-select v-model:value="editValue" size="small" style="width: 100%;">
              <a-select-option v-for="t in petTypes" :key="t.value" :value="t.value">{{ t.label }}</a-select-option>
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
          <span class="info-label">品种</span>
          <div v-if="editingField === 'species'" class="inline-edit">
            <a-input v-model:value="editValue" placeholder="如：英短蓝猫" size="small" @press-enter="saveField('species')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('species')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('species', currentPet.species)">
            <span class="info-value">{{ currentPet.species || '未填写' }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 性别 -->
        <div class="info-item">
          <span class="info-label">性别</span>
          <div v-if="editingField === 'gender'" class="inline-edit">
            <a-radio-group v-model:value="editValue" size="small">
              <a-radio-button value="male">公</a-radio-button>
              <a-radio-button value="female">母</a-radio-button>
              <a-radio-button value="unknown">未知</a-radio-button>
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
              {{ currentPet.gender === 'male' ? '公' : currentPet.gender === 'female' ? '母' : '未知' }}
            </a-tag>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 出生日期 -->
        <div class="info-item">
          <span class="info-label">出生日期</span>
          <div v-if="editingField === 'birth_date'" class="inline-edit">
            <DatePickerInput v-model="editValue" placeholder="选择出生日期" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('birth_date')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('birth_date', currentPet.birth_date)">
            <span class="info-value">{{ currentPet.birth_date || '未填写' }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 开始饲养 -->
        <div class="info-item">
          <span class="info-label">开始饲养</span>
          <div v-if="editingField === 'contract_date'" class="inline-edit">
            <DatePickerInput v-model="editValue" placeholder="选择饲养日期" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('contract_date')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('contract_date', (currentPet as any).contract_date)">
            <span class="info-value">{{ (currentPet as any).contract_date || '未填写' }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 备注 -->
        <div class="info-item full-width">
          <span class="info-label">备注</span>
          <div v-if="editingField === 'notes'" class="inline-edit">
            <a-textarea v-model:value="editValue" :auto-size="{ minRows: 2, maxRows: 4 }" placeholder="添加备注" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveField('notes')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startEdit('notes', currentPet.notes)">
            <span class="info-value">{{ currentPet.notes || '无' }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>
      </div>
    </a-card>

    <!-- 标签 -->
    <a-card title="标签" class="section-card">
      <div class="tags-section">
        <div class="tags-list">
          <span
            v-for="(tag, i) in tags"
            :key="tag"
            class="tag-item"
            :style="{ '--tag-color': tagColors[i % tagColors.length] }"
            @click="removeTag(tag)"
          >
            {{ tag }}
            <span class="tag-close">&times;</span>
          </span>
          <div v-if="showTagInput" class="tag-input-wrapper">
            <a-input
              v-model:value="newTagValue"
              size="small"
              placeholder="新标签"
              @press-enter="addTag"
              @blur="addTag"
              style="width: 100px"
            />
          </div>
          <span v-else class="tag-item tag-add" @click="showTagInput = true">
            <Plus :size="12" /> 添加标签
          </span>
        </div>
      </div>
    </a-card>

    <!-- 健康信息 - 内联编辑 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title">
          <span>健康信息</span>
        </div>
      </template>

      <div class="info-grid">
        <!-- 绝育状态 -->
        <div class="info-item">
          <span class="info-label">绝育状态</span>
          <div v-if="healthEditingField === 'neutered'" class="inline-edit">
            <a-radio-group v-model:value="healthEditValue" size="small">
              <a-radio-button :value="true">已绝育</a-radio-button>
              <a-radio-button :value="false">未绝育</a-radio-button>
              <a-radio-button :value="null">未知</a-radio-button>
            </a-radio-group>
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveHealthField('neutered')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelHealthEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startHealthEdit('neutered', profile.neutered)">
            <a-tag :color="profile.neutered === true ? 'green' : profile.neutered === false ? 'orange' : 'default'">
              {{ profile.neutered === true ? '已绝育' : profile.neutered === false ? '未绝育' : '未知' }}
            </a-tag>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 过敏信息 -->
        <div class="info-item full-width">
          <span class="info-label">过敏信息</span>
          <div v-if="healthEditingField === 'allergies'" class="inline-edit">
            <a-input v-model:value="healthEditValue" placeholder="如：对鸡肉过敏" size="small" @press-enter="saveHealthField('allergies')" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveHealthField('allergies')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelHealthEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startHealthEdit('allergies', profile.allergies)">
            <span class="info-value">{{ profile.allergies || '无' }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>

        <!-- 病史 -->
        <div class="info-item full-width">
          <span class="info-label">病史</span>
          <div v-if="healthEditingField === 'medical_history'" class="inline-edit">
            <a-textarea v-model:value="healthEditValue" :auto-size="{ minRows: 2, maxRows: 4 }" placeholder="记录重要病史" />
            <div class="inline-edit-actions">
              <button type="button" class="inline-btn save" @click="saveHealthField('medical_history')"><Check :size="14" /></button>
              <button type="button" class="inline-btn cancel" @click="cancelHealthEdit"><X :size="14" /></button>
            </div>
          </div>
          <div v-else class="info-value-row" @click="startHealthEdit('medical_history', profile.medical_history)">
            <span class="info-value">{{ profile.medical_history || '无' }}</span>
            <Pencil :size="12" class="edit-dot" />
          </div>
        </div>
      </div>
    </a-card>

    <!-- 数据存储统计 -->
    <DatabaseStatsPanel />
  </div>
  <div v-else class="empty-state">
    <a-empty description="请先在设置中添加一只宠物" />
  </div>
</template>

<style scoped>
.pet-profile {
  display: flex;
  flex-direction: column;
  gap: var(--space-lg);
}

/* 头像区域 */
.avatar-section {
  --cover-bg: none;
  --cover-blur: 12px;
  --cover-opacity: 0.75;
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  padding: 40px 20px 24px;
  border-radius: 16px;
  border: 2px solid var(--color-border, #f0ebe3);
  overflow: hidden;
  transition: all 0.3s ease;
}

.avatar-section::before {
  content: '';
  position: absolute;
  inset: 0;
  background-image: var(--cover-bg);
  background-size: cover;
  background-position: center;
  filter: blur(var(--cover-blur)) brightness(1.05);
  transform: scale(1.15);
  z-index: 0;
}

.avatar-section::after {
  content: '';
  position: absolute;
  inset: 0;
  background: rgba(0, 0, 0, calc(0.15 * (1 - var(--cover-opacity))));
  z-index: 1;
}

.avatar-section > * {
  position: relative;
  z-index: 2;
}

.cover-settings {
  position: absolute;
  top: 10px;
  right: 10px;
  z-index: 3;
  width: 220px;
  background: rgba(255, 255, 255, 0.92);
  backdrop-filter: blur(12px);
  border-radius: 12px;
  padding: 12px;
  border: 1px solid rgba(0, 0, 0, 0.06);
  box-shadow: 0 4px 16px rgba(0, 0, 0, 0.1);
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
  border-bottom: 1px solid rgba(0, 0, 0, 0.06);
}

.cover-settings-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary, #636e72);
}

.cover-setting-row {
  display: flex;
  align-items: center;
  gap: 8px;
}

.cover-setting-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary, #636e72);
  width: 40px;
  flex-shrink: 0;
}

.cover-slider {
  flex: 1;
}

.pet-name {
  font-size: var(--font-size-xl);
  font-weight: 700;
  color: var(--color-text);
  margin: 0;
}

.pet-species {
  font-size: var(--font-size-sm);
  color: var(--color-text-secondary);
  margin: 4px 0 0 0;
}

/* 信息网格 */
.section-card {
  border-radius: var(--radius-md);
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
  background: var(--color-primary-bg, #fff5eb);
  border-color: var(--color-border, #f0ebe3);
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
  color: var(--color-success, #10b981);
  border-color: var(--color-success, #10b981);
}

.inline-btn.save:hover {
  background: var(--color-success-bg, #f0faf4);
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
  color: var(--color-text-tertiary, #b2bec3);
  background: var(--color-bg-warm, #fff8f0);
  border: 1.5px solid var(--color-border, #f0ebe3);
}

.tag-add:hover {
  color: var(--color-primary, #ff8c42);
  border-color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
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

  .cover-settings {
    width: 180px;
  }
}
</style>
