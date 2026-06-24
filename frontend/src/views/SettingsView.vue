<script setup lang="ts">
import { useSettingsStore } from '@/stores/settings'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import { useRouter } from 'vue-router'
import { message, Modal } from 'ant-design-vue'
import {
  LogOut,
  Plus,
  Trash2,
  Mars,
  Venus,
  ChevronRight,
} from 'lucide-vue-next'

const settingsStore = useSettingsStore()
const authStore = useAuthStore()
const petStore = usePetStore()
const router = useRouter()

function getPetEmoji(type: string) {
  const emojis: Record<string, string> = { cat: '🐱', dog: '🐶', bird: '🐦', fish: '🐟', rabbit: '🐰', hamster: '🐹', other: '🐾' }
  return emojis[type] || '🐾'
}

// 计算年龄
function getAge(birthDate?: string) {
  if (!birthDate) return null
  const birth = new Date(birthDate)
  const now = new Date()
  const years = now.getFullYear() - birth.getFullYear()
  const months = now.getMonth() - birth.getMonth()
  if (years > 0) return `${years}岁${months > 0 ? months + '个月' : ''}`
  if (months > 0) return `${months}个月`
  return null
}

// 添加宠物 - 创建空宠物后跳转到档案页
async function handleAddPet() {
  const newPet = await petStore.addPet({
    name: '新宠物',
    type: 'cat',
    species: '',
    gender: 'unknown',
    birth_date: '',
    notes: '',
    avatar_url: '',
  })
  if (newPet) {
    petStore.setActivePet(newPet.id)
    router.push('/profile')
    message.success('请在档案页完善宠物信息')
  }
}

// 点击宠物 - 跳转到档案页
function handlePetClick(petId: string) {
  petStore.setActivePet(petId)
  router.push('/profile')
}

// 删除宠物
function handleDeletePet(pet: any, event: Event) {
  event.stopPropagation()
  Modal.confirm({
    title: '确认删除',
    content: `确定要删除 ${pet.name} 吗？删除后无法恢复。`,
    okText: '删除',
    okType: 'danger',
    cancelText: '取消',
    async onOk() {
      await petStore.deletePet(pet.id)
      message.success('已删除')
    },
  })
}

function handleLogout() {
  authStore.logout()
  message.success('已退出登录')
  router.push('/login')
}
</script>

<template>
  <div class="settings-page">
    <div class="page-header">
      <h1>设置</h1>
      <p>管理应用设置和宠物信息</p>
    </div>

    <!-- 通用设置 -->
    <a-card title="通用设置" class="section-card">
      <a-form layout="vertical">
        <a-form-item label="体重单位">
          <a-select v-model:value="settingsStore.weightUnit">
            <a-select-option value="kg">千克 (kg)</a-select-option>
            <a-select-option value="g">克 (g)</a-select-option>
            <a-select-option value="lb">磅 (lb)</a-select-option>
          </a-select>
        </a-form-item>
        <a-form-item label="日期格式">
          <a-select v-model:value="settingsStore.dateFormat">
            <a-select-option value="YYYY-MM-DD">YYYY-MM-DD</a-select-option>
            <a-select-option value="DD/MM/YYYY">DD/MM/YYYY</a-select-option>
            <a-select-option value="MM/DD/YYYY">MM/DD/YYYY</a-select-option>
          </a-select>
        </a-form-item>
      </a-form>
    </a-card>

    <!-- 宠物管理 -->
    <a-card title="宠物管理" class="section-card">
      <template #extra>
        <a-button type="primary" size="small" @click="handleAddPet">
          <Plus :size="14" /> 添加宠物
        </a-button>
      </template>

      <div class="pet-list">
        <div
          v-for="pet in petStore.pets"
          :key="pet.id"
          class="pet-item al-icon-wrapper"
          :class="{ active: pet.id === petStore.activePetId }"
          @click="handlePetClick(pet.id)"
        >
          <div class="pet-avatar">
            <img v-if="pet.avatar_url" :src="pet.avatar_url" class="pet-avatar-img" />
            <span v-else class="emoji">{{ getPetEmoji(pet.type) }}</span>
          </div>
          <div class="pet-info">
            <div class="pet-header">
              <span class="pet-name">{{ pet.name }}</span>
              <a-tag v-if="pet.gender === 'male'" color="blue" size="small">
                <Mars :size="12" /> 公
              </a-tag>
              <a-tag v-else-if="pet.gender === 'female'" color="pink" size="small">
                <Venus :size="12" /> 母
              </a-tag>
            </div>
            <p class="pet-meta">
              {{ pet.species || pet.type }}
              <span v-if="getAge(pet.birth_date)"> · {{ getAge(pet.birth_date) }}</span>
            </p>
          </div>
          <div class="pet-actions">
            <ChevronRight :size="16" class="arrow-icon" />
            <a-button type="text" size="small" danger @click="(e) => handleDeletePet(pet, e)">
              <Trash2 :size="16" />
            </a-button>
          </div>
        </div>

        <a-empty v-if="!petStore.hasPets" description="暂无宠物">
          <a-button type="primary" @click="handleAddPet">
            <Plus :size="14" /> 添加第一只宠物
          </a-button>
        </a-empty>
      </div>
    </a-card>

    <!-- 账号管理 -->
    <a-card title="账号管理" class="section-card">
      <a-button type="primary" danger block @click="handleLogout">
        <LogOut :size="16" /> 退出登录
      </a-button>
    </a-card>
  </div>
</template>

<style scoped>
.settings-page {
  display: flex;
  flex-direction: column;
  gap: var(--space-lg);
  max-width: 800px;
  margin: 0 auto;
}

.page-header h1 {
  font-size: var(--font-size-xl);
  font-weight: 600;
  color: var(--color-text);
  margin: 0 0 var(--space-xs) 0;
}

.page-header p {
  font-size: var(--font-size-sm);
  color: var(--color-text-secondary);
  margin: 0;
}

.section-card {
  border-radius: var(--radius-md);
}

/* 宠物列表 */
.pet-list {
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
}

.pet-item {
  display: flex;
  align-items: center;
  gap: var(--space-md);
  padding: var(--space-md);
  border-radius: var(--radius-md);
  border: 1px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-normal) var(--ease-out);
}

.pet-item:hover {
  background: var(--color-primary-bg);
}

.pet-item.active {
  background: var(--color-primary-bg);
  border-color: var(--color-primary);
}

.pet-avatar {
  width: 48px;
  height: 48px;
  border-radius: 12px;
  background: var(--color-primary-bg);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  overflow: hidden;
}

.pet-avatar-img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.pet-avatar .emoji {
  font-size: 28px;
}

.pet-info {
  flex: 1;
  min-width: 0;
}

.pet-header {
  display: flex;
  align-items: center;
  gap: var(--space-sm);
  margin-bottom: var(--space-xs);
}

.pet-name {
  font-size: var(--font-size-md);
  font-weight: 600;
  color: var(--color-text);
}

.pet-meta {
  font-size: var(--font-size-sm);
  color: var(--color-text-secondary);
  margin: 0;
}

.pet-actions {
  display: flex;
  align-items: center;
  gap: var(--space-sm);
}

.arrow-icon {
  color: var(--color-text-tertiary);
}
</style>
