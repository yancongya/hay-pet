<script setup lang="ts">
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import { MOCK_PET_PROFILES } from '@/mock/data'
import {
  PlusOutlined,
  ArrowUpOutlined,
  ArrowDownOutlined,
  RightOutlined,
  UserOutlined,
} from '@ant-design/icons-vue'

const router = useRouter()
const petStore = usePetStore()
const currentPet = computed(() => petStore.currentPet)

// 当前宠物的档案
const profile = computed(() => {
  return MOCK_PET_PROFILES[petStore.activePetId || ''] || null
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
  return null
})

function getPetEmoji(type: string) {
  const emojis: Record<string, string> = { cat: '🐱', dog: '🐶', bird: '🐦', fish: '🐟', rabbit: '🐰', hamster: '🐹', other: '🐾' }
  return emojis[type] || '🐾'
}

// 按宠物 ID 返回不同的 Mock 数据
const petMockData: Record<string, any> = {
  'pet-001': {
    weight: '4.2 kg', weightChange: '+0.2', weightUp: true,
    events: 3, expenses: 520, reminders: 2,
    recentEvents: [
      { id: '1', title: '狂犬疫苗', date: '2024-01-10' },
      { id: '2', title: '年度体检', date: '2024-01-05' },
    ],
    upcomingReminders: [
      { id: '1', title: '驱虫', date: '2024-01-20', priority: 'high' },
      { id: '2', title: '洗澡', date: '2024-01-25', priority: 'medium' },
    ],
  },
  'pet-002': {
    weight: '28.5 kg', weightChange: '+1.0', weightUp: true,
    events: 5, expenses: 880, reminders: 3,
    recentEvents: [
      { id: '1', title: '细小疫苗', date: '2024-01-12' },
      { id: '2', title: '洗牙', date: '2024-01-08' },
    ],
    upcomingReminders: [
      { id: '1', title: '打疫苗', date: '2024-01-22', priority: 'high' },
      { id: '2', title: '修毛', date: '2024-01-28', priority: 'low' },
    ],
  },
  'pet-003': {
    weight: '3.8 kg', weightChange: '-0.1', weightUp: false,
    events: 2, expenses: 350, reminders: 1,
    recentEvents: [
      { id: '1', title: '绝育手术', date: '2024-01-15' },
    ],
    upcomingReminders: [
      { id: '1', title: '复查', date: '2024-01-30', priority: 'high' },
    ],
  },
}

const mockData = computed(() => {
  return petMockData[currentPet.value?.id || ''] || petMockData['pet-001']
})

const stats = computed(() => [
  { label: '体重', value: mockData.value.weight, change: mockData.value.weightChange, up: mockData.value.weightUp, color: '#10b981' },
  { label: '本月事件', value: `${mockData.value.events} 件`, color: '#3b82f6' },
  { label: '本月花费', value: `¥${mockData.value.expenses}`, color: '#8b5cf6' },
  { label: '待办提醒', value: `${mockData.value.reminders} 条`, color: '#f59e0b' },
])
</script>

<template>
  <div class="home-page">
    <!-- 欢迎区域 -->
    <div class="welcome-section">
      <div class="welcome-text">
        <h1>{{ currentPet ? `${currentPet.name}的主页` : '欢迎使用 Hay!Pet' }}</h1>
        <p>{{ currentPet ? `${currentPet.species || currentPet.type}` : '选择一只宠物开始' }}</p>
      </div>
      <div class="welcome-avatar" v-if="currentPet">
        <span class="emoji">{{ getPetEmoji(currentPet.type) }}</span>
      </div>
    </div>

    <!-- 宠物档案摘要 -->
    <a-card v-if="currentPet && profile" class="profile-summary-card" hoverable @click="router.push('/profile')">
      <div class="profile-summary">
        <div class="profile-avatar">
          <span class="emoji">{{ getPetEmoji(currentPet.type) }}</span>
        </div>
        <div class="profile-info">
          <div class="profile-header">
            <h3 class="profile-name">{{ currentPet.name }}</h3>
            <a-tag v-if="currentPet.gender === 'male'" color="blue">公</a-tag>
            <a-tag v-else-if="currentPet.gender === 'female'" color="pink">母</a-tag>
          </div>
          <p class="profile-meta">
            {{ currentPet.species || currentPet.type }}
            <span v-if="age"> · {{ age }}</span>
          </p>
          <div class="profile-tags" v-if="profile.personality_tags.length > 0">
            <a-tag v-for="tag in profile.personality_tags.slice(0, 3)" :key="tag" size="small" color="blue">
              {{ tag }}
            </a-tag>
            <span v-if="profile.personality_tags.length > 3" class="more-tags">
              +{{ profile.personality_tags.length - 3 }}
            </span>
          </div>
        </div>
        <RightOutlined class="profile-arrow" />
      </div>
    </a-card>

    <!-- 统计卡片 -->
    <div class="stats-grid">
      <div v-for="stat in stats" :key="stat.label" class="stat-card">
        <div class="stat-icon" :style="{ background: stat.color + '15', color: stat.color }">
          <span v-if="stat.label === '体重'">⚖️</span>
          <span v-else-if="stat.label === '本月事件'">📋</span>
          <span v-else-if="stat.label === '本月花费'">💰</span>
          <span v-else>🔔</span>
        </div>
        <div class="stat-content">
          <span class="stat-value">{{ stat.value }}</span>
          <span class="stat-label">{{ stat.label }}</span>
        </div>
        <div v-if="stat.change" class="stat-change" :class="{ up: stat.up, down: !stat.up }">
          <ArrowUpOutlined v-if="stat.up" />
          <ArrowDownOutlined v-else />
          {{ stat.change }}
        </div>
      </div>
    </div>

    <!-- 快速操作 -->
    <div class="section">
      <h2 class="section-title">快速操作</h2>
      <div class="actions-grid">
        <a-button size="large" @click="router.push('/weight')">
          <PlusOutlined /> 记录体重
        </a-button>
        <a-button size="large" @click="router.push('/events')">
          <PlusOutlined /> 添加事件
        </a-button>
        <a-button size="large" @click="router.push('/expenses')">
          <PlusOutlined /> 记花费
        </a-button>
        <a-button size="large" @click="router.push('/reminders')">
          <PlusOutlined /> 设提醒
        </a-button>
      </div>
    </div>

    <!-- 最近事件 -->
    <div class="section">
      <div class="section-header">
        <h2 class="section-title">最近事件</h2>
        <a-button type="link" @click="router.push('/events')">查看全部</a-button>
      </div>
      <a-card>
        <div class="event-list">
          <div v-for="event in mockData.recentEvents" :key="event.id" class="event-item">
            <span class="event-date">{{ event.date }}</span>
            <span class="event-title">{{ event.title }}</span>
          </div>
        </div>
      </a-card>
    </div>

    <!-- 待办提醒 -->
    <div class="section">
      <div class="section-header">
        <h2 class="section-title">待办提醒</h2>
        <a-button type="link" @click="router.push('/reminders')">查看全部</a-button>
      </div>
      <a-card>
        <div class="reminder-list">
          <div v-for="reminder in mockData.upcomingReminders" :key="reminder.id" class="reminder-item">
            <div class="reminder-dot" :class="reminder.priority"></div>
            <span class="reminder-title">{{ reminder.title }}</span>
            <span class="reminder-date">{{ reminder.date }}</span>
          </div>
        </div>
      </a-card>
    </div>
  </div>
</template>

<style scoped>
.home-page {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

/* 欢迎区域 */
.welcome-section {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 24px;
  background: linear-gradient(135deg, #fff7ed 0%, #fef3c7 100%);
  border-radius: 16px;
}

.welcome-text h1 {
  font-size: 24px;
  font-weight: 700;
  color: #1c1917;
  margin: 0 0 4px 0;
}

.welcome-text p {
  font-size: 14px;
  color: #78716c;
  margin: 0;
}

.welcome-avatar .emoji {
  font-size: 56px;
}

/* 宠物档案摘要 */
.profile-summary-card {
  cursor: pointer;
  transition: all 0.2s ease;
  border-radius: 12px;
}

.profile-summary-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.1);
}

.profile-summary {
  display: flex;
  align-items: center;
  gap: 16px;
}

.profile-avatar {
  width: 60px;
  height: 60px;
  border-radius: 12px;
  background: #fff7ed;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.profile-avatar .emoji {
  font-size: 36px;
}

.profile-info {
  flex: 1;
  min-width: 0;
}

.profile-header {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 4px;
}

.profile-name {
  font-size: 18px;
  font-weight: 600;
  color: #1c1917;
  margin: 0;
}

.profile-meta {
  font-size: 14px;
  color: #78716c;
  margin: 0 0 8px 0;
}

.profile-tags {
  display: flex;
  align-items: center;
  gap: 4px;
  flex-wrap: wrap;
}

.more-tags {
  font-size: 12px;
  color: #a8a29e;
}

.profile-arrow {
  color: #a8a29e;
  font-size: 16px;
}

/* 统计网格 */
.stats-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 16px;
}

.stat-card {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 16px;
  background: #fff;
  border-radius: 12px;
  border: 1px solid #f0f0f0;
}

.stat-icon {
  width: 44px;
  height: 44px;
  border-radius: 12px;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 20px;
}

.stat-content {
  flex: 1;
  display: flex;
  flex-direction: column;
}

.stat-value {
  font-size: 18px;
  font-weight: 600;
  color: #1c1917;
}

.stat-label {
  font-size: 12px;
  color: #a8a29e;
}

.stat-change {
  font-size: 12px;
  font-weight: 500;
}

.stat-change.up {
  color: #ef4444;
}

.stat-change.down {
  color: #10b981;
}

/* 区块 */
.section {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.section-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.section-title {
  font-size: 18px;
  font-weight: 600;
  color: #1c1917;
  margin: 0;
}

/* 快速操作 */
.actions-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 12px;
}

.actions-grid .ant-btn {
  height: 48px;
  border-radius: 12px;
}

/* 事件列表 */
.event-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.event-item {
  display: flex;
  gap: 12px;
  font-size: 14px;
}

.event-date {
  color: #a8a29e;
  white-space: nowrap;
}

.event-title {
  color: #1c1917;
}

/* 提醒列表 */
.reminder-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.reminder-item {
  display: flex;
  align-items: center;
  gap: 12px;
}

.reminder-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
}

.reminder-dot.high {
  background: #ef4444;
}

.reminder-dot.medium {
  background: #f59e0b;
}

.reminder-dot.low {
  background: #10b981;
}

.reminder-title {
  flex: 1;
  font-size: 14px;
  color: #1c1917;
}

.reminder-date {
  font-size: 12px;
  color: #a8a29e;
}

/* 响应式 */
@media (max-width: 768px) {
  .stats-grid {
    grid-template-columns: repeat(2, 1fr);
  }

  .actions-grid {
    grid-template-columns: repeat(2, 1fr);
  }

  .welcome-avatar {
    display: none;
  }
}
</style>
