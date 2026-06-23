<script setup lang="ts">
import { computed, ref } from 'vue'
import { usePetStore } from '@/stores/pet'
import { MOCK_PET_PROFILES, PERSONALITY_TAGS, HABIT_TAGS, type PetProfile } from '@/mock/data'
import {
  EditOutlined,
  ManOutlined,
  WomanOutlined,
} from '@ant-design/icons-vue'
import { message } from 'ant-design-vue'
import PetEditDialog from '@/components/pet/PetEditDialog.vue'
import type { Pet } from '@/api/pets'

const petStore = usePetStore()
const currentPet = computed(() => petStore.currentPet)

// 宠物编辑弹窗
const showEditDialog = ref(false)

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

// 宠物类型 emoji
function getPetEmoji(type: string) {
  const emojis: Record<string, string> = { cat: '🐱', dog: '🐶', bird: '🐦', fish: '🐟', rabbit: '🐰', hamster: '🐹', other: '🐾' }
  return emojis[type] || '🐾'
}

// 打开编辑弹窗
function handleEdit() {
  showEditDialog.value = true
}

// 保存成功后刷新
function handleSaved(pet: Pet) {
  petStore.refreshPets()
  message.success('宠物信息已更新')
}

// 标签管理
const showTagModal = ref(false)
const tagType = ref<'personality' | 'habit'>('personality')
const selectedTags = ref<string[]>([])

function openTagModal(type: 'personality' | 'habit') {
  tagType.value = type
  selectedTags.value = type === 'personality' ? [...profile.value.personality_tags] : [...profile.value.habit_tags]
  showTagModal.value = true
}

function saveTags() {
  // TODO: 保存到 store/API
  message.success('标签已更新')
  showTagModal.value = false
}
</script>

<template>
  <div class="pet-profile" v-if="currentPet">
    <!-- 头像区域 -->
    <div class="avatar-section">
      <div class="avatar-wrapper">
        <div class="avatar">
          <span class="emoji">{{ getPetEmoji(currentPet.type) }}</span>
        </div>
      </div>
      <h1 class="pet-name">{{ currentPet.name }}</h1>
      <p class="pet-species">{{ currentPet.species || currentPet.type }}</p>
      <a-button type="primary" size="small" @click="handleEdit">
        <EditOutlined /> 编辑资料
      </a-button>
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
    <a-card title="基本信息" class="section-card">
      <template #extra>
        <a-button type="link" size="small" @click="handleEdit">
          <EditOutlined /> 编辑
        </a-button>
      </template>
      <div class="info-grid">
        <div class="info-item">
          <span class="info-label">昵称</span>
          <span class="info-value">{{ currentPet.name }}</span>
        </div>
        <div class="info-item">
          <span class="info-label">类型</span>
          <span class="info-value">{{ currentPet.type === 'cat' ? '猫' : currentPet.type === 'dog' ? '狗' : currentPet.type }}</span>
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
          <span class="info-label">饲养开始日期</span>
          <span class="info-value">{{ profile.contract_date || '未填写' }}</span>
        </div>
      </div>
    </a-card>

    <!-- 健康信息 -->
    <a-card title="健康信息" class="section-card">
      <div class="info-grid">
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
    </a-card>

    <!-- 性格标签 -->
    <a-card title="性格标签" class="section-card">
      <div class="tags-section">
        <div class="tags-list">
          <a-tag v-for="tag in profile.personality_tags" :key="tag" color="blue">{{ tag }}</a-tag>
          <a-tag class="add-tag" @click="openTagModal('personality')">
            <EditOutlined /> 编辑
          </a-tag>
        </div>
      </div>
    </a-card>

    <!-- 习惯标签 -->
    <a-card title="习惯标签" class="section-card">
      <div class="tags-section">
        <div class="tags-list">
          <a-tag v-for="tag in profile.habit_tags" :key="tag" color="green">{{ tag }}</a-tag>
          <a-tag class="add-tag" @click="openTagModal('habit')">
            <EditOutlined /> 编辑
          </a-tag>
        </div>
      </div>
    </a-card>

    <!-- 备注 -->
    <a-card title="备注" class="section-card">
      <a-textarea
        :value="currentPet.notes || ''"
        placeholder="添加备注..."
        :autoSize="{ minRows: 3, maxRows: 6 }"
      />
    </a-card>

    <!-- 标签编辑弹窗 -->
    <a-modal v-model:open="showTagModal" :title="tagType === 'personality' ? '编辑性格标签' : '编辑习惯标签'" @ok="saveTags">
      <a-checkbox-group v-model:value="selectedTags" style="width: 100%">
        <div style="display: flex; flex-wrap: wrap; gap: 8px;">
          <a-checkbox v-for="tag in (tagType === 'personality' ? PERSONALITY_TAGS : HABIT_TAGS)" :key="tag" :value="tag">
            {{ tag }}
          </a-checkbox>
        </div>
      </a-checkbox-group>
    </a-modal>

    <!-- 宠物编辑弹窗 -->
    <PetEditDialog
      v-model:visible="showEditDialog"
      mode="edit"
      :pet="currentPet"
      @saved="handleSaved"
    />
  </div>

  <!-- 未选择宠物 -->
  <div v-else class="empty-state">
    <a-empty description="请先选择一只宠物" />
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

.pet-name {
  font-size: var(--font-size-xl);
  font-weight: 700;
  color: var(--color-text);
  margin: 0 0 var(--space-xs) 0;
}

.pet-species {
  font-size: var(--font-size-sm);
  color: var(--color-text-secondary);
  margin: 0 0 var(--space-md) 0;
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
