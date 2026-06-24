<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { usePetStore } from '@/stores/pet'
import { MOCK_PET_PROFILES, type PetProfile } from '@/mock/data'
import {
  Pencil,
  Plus,
  Check,
  Mars,
  Venus,
  Cake,
  Heart,
  Star,
} from 'lucide-vue-next'
import { message } from 'ant-design-vue'
import StatsCard from '@/components/common/StatsCard.vue'
import StatsGrid from '@/components/common/StatsGrid.vue'
import AvatarUpload from '@/components/common/AvatarUpload.vue'

const petStore = usePetStore()
const currentPet = computed(() => petStore.currentPet)

// 编辑模式
const isEditing = ref(false)

// 编辑表单
const editForm = ref({
  name: '',
  type: '',
  species: '',
  gender: 'unknown' as 'male' | 'female' | 'unknown',
  birth_date: '',
  notes: '',
})

// 标签数据
const tags = ref<string[]>([])
const showTagInput = ref(false)
const newTagValue = ref('')

const tagColors = [
  '#ff8c42', '#10b981', '#3b82f6', '#8b5cf6', '#f59e0b',
  '#ec4899', '#14b8a6', '#6366f1', '#ef4444', '#06b6d4',
]

// 宠物类型选项
const petTypes = [
  { value: 'cat', label: '猫', emoji: '🐱' },
  { value: 'dog', label: '狗', emoji: '🐶' },
  { value: 'bird', label: '鸟', emoji: '🐦' },
  { value: 'fish', label: '鱼', emoji: '🐟' },
  { value: 'rabbit', label: '兔', emoji: '🐰' },
  { value: 'hamster', label: '仓鼠', emoji: '🐹' },
  { value: 'other', label: '其他', emoji: '🐾' },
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

function getPetEmoji(type: string) {
  return petTypes.find(t => t.value === type)?.emoji || '🐾'
}

// 统计卡片数据
const stats = computed(() => [
  { icon: Cake, label: '年龄', value: age.value || '未知', color: '#f59e0b' },
  { icon: Heart, label: '已陪伴', value: contractDuration.value || '未知', color: '#ec4899' },
  { icon: Star, label: '星座', value: zodiac.value || '未知', color: '#8b5cf6' },
])

// 进入编辑模式
function startEdit() {
  if (!currentPet.value) return
  editForm.value = {
    name: currentPet.value.name,
    type: currentPet.value.type,
    species: currentPet.value.species || '',
    gender: currentPet.value.gender || 'unknown',
    birth_date: currentPet.value.birth_date || '',
    notes: currentPet.value.notes || '',
  }
  isEditing.value = true
}

// 取消编辑
function cancelEdit() {
  isEditing.value = false
}

// 保存编辑
async function saveEdit() {
  if (!editForm.value.name.trim()) {
    message.error('请输入宠物名称')
    return
  }
  await petStore.updatePet(currentPet.value!.id, editForm.value)
  isEditing.value = false
  message.success('已保存')
}

// 标签操作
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
  // TODO: 保存到后端
}

function removeTag(tag: string) {
  tags.value = tags.value.filter(t => t !== tag)
  // TODO: 保存到后端
}

// 头像上传
const avatarUrl = ref('')
const coverUrl = ref('')
const coverFileInputRef = ref<HTMLInputElement>()
const activeCover = computed(() => coverUrl.value || avatarUrl.value || '')

function handleAvatarChange(file: File, url: string) {
  avatarUrl.value = url
  message.success('头像已更新')
}

function triggerCoverUpload() {
  coverFileInputRef.value?.click()
}

function handleCoverChange(event: Event) {
  const target = event.target as HTMLInputElement
  const file = target.files?.[0]
  if (!file) return
  if (!file.type.startsWith('image/')) {
    message.warning('只能上传图片文件')
    target.value = ''
    return
  }
  if (file.size > 10 * 1024 * 1024) {
    message.warning('封面图片不能超过 10MB')
    target.value = ''
    return
  }
  if (coverUrl.value && coverUrl.value.startsWith('blob:')) {
    URL.revokeObjectURL(coverUrl.value)
  }
  coverUrl.value = URL.createObjectURL(file)
  message.success('封面已更新')
  target.value = ''
}

function removeCover() {
  if (coverUrl.value && coverUrl.value.startsWith('blob:')) {
    URL.revokeObjectURL(coverUrl.value)
  }
  coverUrl.value = ''
}

// 封面调节
const coverBlur = ref(12)
const coverOpacity = ref(0.75)
const showCoverSettings = ref(false)

// 健康信息编辑
const showHealthEdit = ref(false)
const healthForm = ref({
  neutered: null as boolean | null,
  allergies: '',
  medical_history: '',
})

function startHealthEdit() {
  healthForm.value = {
    neutered: profile.value.neutered,
    allergies: profile.value.allergies,
    medical_history: profile.value.medical_history,
  }
  showHealthEdit.value = true
}

function saveHealth() {
  // TODO: 保存到后端
  showHealthEdit.value = false
  message.success('健康信息已更新')
}
</script>

<template>
  <div class="pet-profile" v-if="currentPet">
    <!-- 头像区域 -->
    <div
      class="avatar-section"
      :style="{
        '--cover-bg': activeCover ? `url(${activeCover})` : 'none',
        '--cover-blur': coverBlur + 'px',
        '--cover-opacity': coverOpacity,
      }"
    >
      <input
        ref="coverFileInputRef"
        type="file"
        accept="image/jpeg,image/jpg,image/png,image/webp"
        style="display: none"
        @change="handleCoverChange"
      />
      <div class="cover-actions">
        <span class="cover-btn" @click="triggerCoverUpload">更换封面</span>
        <span v-if="activeCover" class="cover-btn" @click="showCoverSettings = !showCoverSettings">调节</span>
        <span v-if="coverUrl" class="cover-btn cover-btn-remove" @click="removeCover">移除封面</span>
      </div>
      <!-- 封面设置面板 -->
      <div v-if="showCoverSettings && activeCover" class="cover-settings">
        <div class="cover-setting-row">
          <span class="cover-setting-label">模糊</span>
          <a-slider v-model:value="coverBlur" :min="0" :max="30" :step="1" class="cover-slider" />
        </div>
        <div class="cover-setting-row">
          <span class="cover-setting-label">透明度</span>
          <a-slider v-model:value="coverOpacity" :min="0.3" :max="1" :step="0.05" class="cover-slider" />
        </div>
      </div>
      <AvatarUpload
        v-model="avatarUrl"
        :size="100"
        @change="handleAvatarChange"
        style="margin-bottom: 12px;"
      />
      <h1 class="pet-name">{{ currentPet.name }}</h1>
      <p class="pet-species">{{ currentPet.species || currentPet.type }}</p>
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

    <!-- 基本信息 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title">
          <span>基本信息</span>
          <span v-if="!isEditing" class="edit-link" @click="startEdit">
            <Pencil :size="14" /> 编辑
          </span>
          <div v-else class="edit-actions">
            <a-button size="small" @click="cancelEdit">取消</a-button>
            <a-button type="primary" size="small" @click="saveEdit">
              <Check :size="14" /> 保存
            </a-button>
          </div>
        </div>
      </template>

      <!-- 显示模式 -->
      <div v-if="!isEditing" class="info-grid">
        <div class="info-item">
          <span class="info-label">昵称</span>
          <span class="info-value">{{ currentPet.name }}</span>
        </div>
        <div class="info-item">
          <span class="info-label">类型</span>
          <span class="info-value">{{ getPetEmoji(currentPet.type) }} {{ petTypes.find(t => t.value === currentPet.type)?.label || currentPet.type }}</span>
        </div>
        <div class="info-item">
          <span class="info-label">品种</span>
          <span class="info-value">{{ currentPet.species || '未填写' }}</span>
        </div>
        <div class="info-item">
          <span class="info-label">性别</span>
          <div class="info-value">
            <a-tag :color="currentPet.gender === 'male' ? 'blue' : currentPet.gender === 'female' ? 'pink' : 'default'">
              <Mars v-if="currentPet.gender === 'male'" :size="14" />
              <Venus v-else-if="currentPet.gender === 'female'" :size="14" />
              {{ currentPet.gender === 'male' ? '公' : currentPet.gender === 'female' ? '母' : '未知' }}
            </a-tag>
          </div>
        </div>
        <div class="info-item">
          <span class="info-label">出生日期</span>
          <span class="info-value">{{ currentPet.birth_date || '未填写' }}</span>
        </div>
        <div class="info-item">
          <span class="info-label">备注</span>
          <span class="info-value">{{ currentPet.notes || '无' }}</span>
        </div>
      </div>

      <!-- 编辑模式 -->
      <a-form v-else layout="vertical" class="edit-form">
        <a-form-item label="昵称" required>
          <a-input v-model:value="editForm.name" placeholder="请输入宠物名称" />
        </a-form-item>
        <a-form-item label="类型">
          <a-select v-model:value="editForm.type">
            <a-select-option v-for="t in petTypes" :key="t.value" :value="t.value">
              {{ t.emoji }} {{ t.label }}
            </a-select-option>
          </a-select>
        </a-form-item>
        <a-form-item label="品种">
          <a-input v-model:value="editForm.species" placeholder="如：英短蓝猫" />
        </a-form-item>
        <a-form-item label="性别">
          <a-radio-group v-model:value="editForm.gender">
            <a-radio-button value="male">公</a-radio-button>
            <a-radio-button value="female">母</a-radio-button>
            <a-radio-button value="unknown">未知</a-radio-button>
          </a-radio-group>
        </a-form-item>
        <a-form-item label="出生日期">
          <a-date-picker v-model:value="editForm.birth_date" style="width: 100%" format="YYYY-MM-DD" value-format="YYYY-MM-DD" />
        </a-form-item>
        <a-form-item label="备注">
          <a-textarea v-model:value="editForm.notes" :auto-size="{ minRows: 2, maxRows: 4 }" />
        </a-form-item>
      </a-form>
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

    <!-- 健康信息 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title">
          <span>健康信息</span>
          <span v-if="!showHealthEdit" class="edit-link" @click="startHealthEdit">
            <Pencil :size="14" /> 编辑
          </span>
          <div v-else class="edit-actions">
            <a-button size="small" @click="showHealthEdit = false">取消</a-button>
            <a-button type="primary" size="small" @click="saveHealth">
              <Check :size="14" /> 保存
            </a-button>
          </div>
        </div>
      </template>

      <!-- 显示模式 -->
      <div v-if="!showHealthEdit" class="info-grid">
        <div class="info-item">
          <span class="info-label">绝育状态</span>
          <div class="info-value">
            <a-tag :color="profile.neutered === true ? 'green' : profile.neutered === false ? 'orange' : 'default'">
              {{ profile.neutered === true ? '已绝育' : profile.neutered === false ? '未绝育' : '未知' }}
            </a-tag>
          </div>
        </div>
        <div class="info-item full-width">
          <span class="info-label">过敏信息</span>
          <span class="info-value">{{ profile.allergies || '无' }}</span>
        </div>
        <div class="info-item full-width">
          <span class="info-label">病史</span>
          <span class="info-value">{{ profile.medical_history || '无' }}</span>
        </div>
      </div>

      <!-- 编辑模式 -->
      <a-form v-else layout="vertical" class="edit-form">
        <a-form-item label="绝育状态">
          <a-radio-group v-model:value="healthForm.neutered">
            <a-radio-button :value="true">已绝育</a-radio-button>
            <a-radio-button :value="false">未绝育</a-radio-button>
            <a-radio-button :value="null">未知</a-radio-button>
          </a-radio-group>
        </a-form-item>
        <a-form-item label="过敏信息">
          <a-input v-model:value="healthForm.allergies" placeholder="如：对鸡肉过敏" />
        </a-form-item>
        <a-form-item label="病史">
          <a-textarea v-model:value="healthForm.medical_history" :auto-size="{ minRows: 2, maxRows: 4 }" placeholder="记录重要病史" />
        </a-form-item>
      </a-form>
    </a-card>
  </div>

  <!-- 未选择宠物 -->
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
  background: linear-gradient(135deg, rgba(255, 248, 240, calc(1 - var(--cover-opacity) * 0.6)) 0%, rgba(255, 237, 213, calc(1 - var(--cover-opacity) * 0.5)) 100%);
  z-index: 1;
}

.avatar-section > * {
  position: relative;
  z-index: 2;
}

.cover-actions {
  position: absolute;
  top: 10px;
  right: 10px;
  z-index: 3;
  display: flex;
  gap: 6px;
}

.cover-btn {
  font-size: 12px;
  padding: 4px 10px;
  border-radius: 6px;
  background: rgba(255, 255, 255, 0.8);
  color: var(--color-text-secondary, #636e72);
  cursor: pointer;
  transition: all 0.2s ease;
  border: 1px solid rgba(0, 0, 0, 0.08);
  backdrop-filter: blur(8px);
  font-weight: 600;
  white-space: nowrap;
}

.cover-btn:hover {
  background: white;
  color: var(--color-primary, #ff8c42);
  border-color: var(--color-primary, #ff8c42);
}

.cover-btn-remove:hover {
  color: #ff4d4f;
  border-color: #ff4d4f;
}

.cover-settings {
  width: 100%;
  max-width: 260px;
  background: rgba(255, 255, 255, 0.85);
  backdrop-filter: blur(12px);
  border-radius: 10px;
  padding: 10px 14px;
  border: 1px solid rgba(0, 0, 0, 0.06);
  margin-bottom: 12px;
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

.avatar-name {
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

.edit-actions {
  display: flex;
  gap: 4px;
  flex-shrink: 0;
}

.edit-link {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 13px;
  color: var(--color-primary, #ff8c42);
  cursor: pointer;
  flex-shrink: 0;
  white-space: nowrap;
  padding: 2px 6px;
  border-radius: 6px;
  transition: all 0.2s ease;
}

.edit-link:hover {
  background: var(--color-primary-bg, #fff5eb);
  color: var(--color-primary-hover, #ffa366);
}

.edit-actions {
  display: flex;
  gap: 4px;
  flex-shrink: 0;
}

.edit-actions :deep(.ant-btn) {
  padding: 0 8px;
  height: 28px;
  font-size: 12px;
}

.edit-link:hover {
  opacity: 0.8;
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

/* 编辑表单 */
.edit-form {
  margin-top: var(--space-sm);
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
  border: 1.5px dashed var(--color-border, #f0ebe3);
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
}
</style>
