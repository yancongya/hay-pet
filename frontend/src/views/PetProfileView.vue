<script setup lang="ts">
import { computed, ref, watch } from 'vue'
import { usePetStore } from '@/stores/pet'
import { MOCK_PET_PROFILES, type PetProfile } from '@/mock/data'
import {
  EditOutlined,
  CameraOutlined,
  PlusOutlined,
  CloseOutlined,
  CheckOutlined,
  ManOutlined,
  WomanOutlined,
} from '@ant-design/icons-vue'
import { message } from 'ant-design-vue'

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
function handleAvatarClick() {
  // TODO: 打开文件选择器
  message.info('头像上传功能开发中')
}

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
    <div class="avatar-section">
      <div class="avatar-wrapper" @click="handleAvatarClick">
        <div class="avatar">
          <span class="emoji">{{ getPetEmoji(currentPet.type) }}</span>
        </div>
        <div class="avatar-overlay">
          <CameraOutlined />
        </div>
      </div>
      <h1 class="pet-name">{{ currentPet.name }}</h1>
      <p class="pet-species">{{ currentPet.species || currentPet.type }}</p>
    </div>

    <!-- 统计卡片 -->
    <div class="stats-grid">
      <div class="stat-card">
        <div class="stat-icon">🎂</div>
        <div class="stat-content">
          <span class="stat-value">{{ age || '未知' }}</span>
          <span class="stat-label">年龄</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon">📝</div>
        <div class="stat-content">
          <span class="stat-value">{{ contractDuration || '未知' }}</span>
          <span class="stat-label">已陪伴</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon">⭐</div>
        <div class="stat-content">
          <span class="stat-value">{{ zodiac || '未知' }}</span>
          <span class="stat-label">星座</span>
        </div>
      </div>
    </div>

    <!-- 基本信息 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title">
          <span>基本信息</span>
          <a-button v-if="!isEditing" type="link" size="small" @click="startEdit">
            <EditOutlined /> 编辑
          </a-button>
          <div v-else class="edit-actions">
            <a-button size="small" @click="cancelEdit">取消</a-button>
            <a-button type="primary" size="small" @click="saveEdit">
              <CheckOutlined /> 保存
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
              <ManOutlined v-if="currentPet.gender === 'male'" />
              <WomanOutlined v-else-if="currentPet.gender === 'female'" />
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
          <a-tag
            v-for="tag in tags"
            :key="tag"
            closable
            color="blue"
            @close="removeTag(tag)"
          >
            {{ tag }}
          </a-tag>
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
          <a-tag v-else class="add-tag" @click="showTagInput = true">
            <PlusOutlined /> 添加标签
          </a-tag>
        </div>
      </div>
    </a-card>

    <!-- 健康信息 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title">
          <span>健康信息</span>
          <a-button v-if="!showHealthEdit" type="link" size="small" @click="startHealthEdit">
            <EditOutlined /> 编辑
          </a-button>
          <div v-else class="edit-actions">
            <a-button size="small" @click="showHealthEdit = false">取消</a-button>
            <a-button type="primary" size="small" @click="saveHealth">
              <CheckOutlined /> 保存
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
  max-width: 800px;
  margin: 0 auto;
}

/* 头像区域 */
.avatar-section {
  display: flex;
  flex-direction: column;
  align-items: center;
  padding: var(--space-xl);
  background: linear-gradient(135deg, var(--color-primary-bg) 0%, #fef3c7 100%);
  border-radius: var(--radius-lg);
}

.avatar-wrapper {
  position: relative;
  cursor: pointer;
  margin-bottom: var(--space-md);
}

.avatar {
  width: 100px;
  height: 100px;
  border-radius: var(--radius-full);
  background: var(--color-bg-elevated);
  display: flex;
  align-items: center;
  justify-content: center;
  box-shadow: var(--shadow-md);
}

.avatar .emoji {
  font-size: 56px;
}

.avatar-overlay {
  position: absolute;
  inset: 0;
  border-radius: var(--radius-full);
  background: rgba(0, 0, 0, 0.4);
  display: flex;
  align-items: center;
  justify-content: center;
  opacity: 0;
  transition: opacity var(--duration-normal);
  color: #fff;
  font-size: 24px;
}

.avatar-wrapper:hover .avatar-overlay {
  opacity: 1;
}

.pet-name {
  font-size: var(--font-size-xl);
  font-weight: 700;
  color: var(--color-text);
  margin: 0 0 var(--space-xs) 0;
}

.pet-species {
  font-size: var(--font-size-sm);
  color: var(--color-text-secondary);
  margin: 0;
}

/* 统计卡片 */
.stats-grid {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: var(--space-md);
}

.stat-card {
  display: flex;
  align-items: center;
  gap: var(--space-md);
  padding: var(--space-md);
  background: var(--color-bg-elevated);
  border-radius: var(--radius-md);
  border: 1px solid var(--color-border);
}

.stat-icon {
  font-size: 28px;
}

.stat-content {
  display: flex;
  flex-direction: column;
}

.stat-value {
  font-size: var(--font-size-md);
  font-weight: 600;
  color: var(--color-text);
}

.stat-label {
  font-size: var(--font-size-xs);
  color: var(--color-text-tertiary);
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
}

.edit-actions {
  display: flex;
  gap: var(--space-sm);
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
  gap: var(--space-sm);
  align-items: center;
}

.tag-input-wrapper {
  display: inline-flex;
}

.add-tag {
  cursor: pointer;
  border-style: dashed;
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
  .stats-grid {
    grid-template-columns: 1fr;
  }

  .info-grid {
    grid-template-columns: 1fr;
  }

  .info-item.full-width {
    grid-column: span 1;
  }
}
</style>
