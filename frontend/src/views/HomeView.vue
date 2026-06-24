<script setup lang="ts">
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import { MOCK_PET_PROFILES } from '@/mock/data'
import {
  Scale,
  ClipboardList,
  DollarSign,
  Bell,
  Ruler,
  FilePlus,
  Wallet,
  Clock,
  Syringe,
  Stethoscope,
  Pill,
  ShowerHead,
  Scissors,
  Hospital,
  ArrowRight,
  PawPrint,
  Cat,
  Dog,
  Bird,
  Fish,
  Rabbit,
  Mouse,
} from 'lucide-vue-next'
import { type Component } from 'vue'
import StatsCard from '@/components/common/StatsCard.vue'
import StatsGrid from '@/components/common/StatsGrid.vue'

const router = useRouter()
const petStore = usePetStore()
const currentPet = computed(() => petStore.currentPet)

const profile = computed(() => {
  return MOCK_PET_PROFILES[petStore.activePetId || ''] || null
})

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

const contractDuration = computed(() => {
  if (!profile.value?.contract_date) return null
  const start = new Date(profile.value.contract_date)
  const now = new Date()
  const years = now.getFullYear() - start.getFullYear()
  const months = now.getMonth() - start.getMonth()
  if (years > 0) return `${years}年${months > 0 ? months + '个月' : ''}`
  if (months > 0) return `${months}个月`
  return '不到1个月'
})

const petIcons: Record<string, Component> = {
  cat: Cat,
  dog: Dog,
  bird: Bird,
  fish: Fish,
  rabbit: Rabbit,
  hamster: Mouse,
  other: PawPrint,
}

function getPetIcon(type: string): Component {
  return petIcons[type] || PawPrint
}

const petMockData: Record<string, any> = {
  'pet-001': {
    weight: '4.2 kg', weightChange: '+0.2', weightUp: true,
    events: 3, expenses: 520, reminders: 2,
    recentEvents: [
      { id: '1', title: '狂犬疫苗', date: '01-10', icon: Syringe },
      { id: '2', title: '年度体检', date: '01-05', icon: Stethoscope },
    ],
    upcomingReminders: [
      { id: '1', title: '驱虫', date: '01-20', priority: 'high', icon: Pill },
      { id: '2', title: '洗澡', date: '01-25', priority: 'medium', icon: ShowerHead },
    ],
  },
  'pet-002': {
    weight: '28.5 kg', weightChange: '+1.0', weightUp: true,
    events: 5, expenses: 880, reminders: 3,
    recentEvents: [
      { id: '1', title: '细小疫苗', date: '01-12', icon: Syringe },
      { id: '2', title: '洗牙', date: '01-08', icon: Stethoscope },
    ],
    upcomingReminders: [
      { id: '1', title: '打疫苗', date: '01-22', priority: 'high', icon: Syringe },
      { id: '2', title: '修毛', date: '01-28', priority: 'low', icon: Scissors },
    ],
  },
  'pet-003': {
    weight: '3.8 kg', weightChange: '-0.1', weightUp: false,
    events: 2, expenses: 350, reminders: 1,
    recentEvents: [
      { id: '1', title: '绝育手术', date: '01-15', icon: Hospital },
    ],
    upcomingReminders: [
      { id: '1', title: '复查', date: '01-30', priority: 'high', icon: Stethoscope },
    ],
  },
}

const mockData = computed(() => {
  return petMockData[currentPet.value?.id || ''] || petMockData['pet-001']
})

const stats = computed(() => [
  { icon: Scale, label: '体重', value: mockData.value.weight, color: '#10b981', change: mockData.value.weightChange, changeUp: mockData.value.weightUp },
  { icon: ClipboardList, label: '本月事件', value: `${mockData.value.events} 件`, color: '#3b82f6' },
  { icon: DollarSign, label: '本月花费', value: `¥${mockData.value.expenses}`, color: '#8b5cf6' },
  { icon: Bell, label: '待办提醒', value: `${mockData.value.reminders} 条`, color: '#f59e0b' },
])

const quickActions = [
  { icon: Ruler, label: '记录体重', path: '/details' },
  { icon: FilePlus, label: '添加事件', path: '/details' },
  { icon: Wallet, label: '记花费', path: '/details' },
  { icon: Clock, label: '设提醒', path: '/reminders' },
]
</script>

<template>
  <div class="home-page">
    <!-- 欢迎横幅 -->
    <div class="welcome-banner">
      <div class="welcome-content">
        <h2 class="welcome-title">你好，铲屎官！</h2>
        <p class="welcome-subtitle">今天 {{ currentPet?.name || '你的宝贝' }} 一切安好~</p>
      </div>
      <div class="welcome-decoration">
        <PawPrint :size="80" :stroke-width="1" />
      </div>
    </div>

    <!-- 宠物档案摘要 -->
    <div v-if="currentPet && profile" class="profile-card al-icon-wrapper" @click="router.push('/profile')">
      <div class="profile-avatar">
        <component :is="getPetIcon(currentPet.type)" :size="40" :stroke-width="1.5" class="avatar-icon" />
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
          <span v-if="contractDuration"> · 陪伴 {{ contractDuration }}</span>
        </p>
        <div class="profile-tags" v-if="profile.personality_tags.length > 0">
          <a-tag v-for="tag in profile.personality_tags.slice(0, 3)" :key="tag" size="small" color="orange">
            {{ tag }}
          </a-tag>
          <span v-if="profile.personality_tags.length > 3" class="more-tags">
            +{{ profile.personality_tags.length - 3 }}
          </span>
        </div>
      </div>
      <ArrowRight class="profile-arrow" :size="20" />
    </div>

    <!-- 统计卡片 -->
    <StatsGrid :columns="4">
      <StatsCard
        v-for="stat in stats"
        :key="stat.label"
        :icon="stat.icon"
        :label="stat.label"
        :value="stat.value"
        :color="stat.color"
        :change="stat.change"
        :change-up="stat.changeUp"
      />
    </StatsGrid>

    <!-- 快速操作 -->
    <div class="section">
      <h2 class="section-title">快速操作</h2>
      <div class="actions-grid">
        <div
          v-for="action in quickActions"
          :key="action.label"
          class="action-card"
          @click="router.push(action.path)"
        >
          <component :is="action.icon" :size="28" :stroke-width="1.5" class="action-icon icon-hover" />
          <span class="action-label">{{ action.label }}</span>
        </div>
      </div>
    </div>

    <!-- 最近事件 -->
    <div class="section">
      <div class="section-header">
        <h2 class="section-title">最近事件</h2>
        <a-button type="link" class="view-all-btn" @click="router.push('/details')">
          查看全部
          <ArrowRight :size="14" />
        </a-button>
      </div>
      <div class="event-list">
        <div v-for="event in mockData.recentEvents" :key="event.id" class="event-item">
          <component :is="event.icon" :size="18" :stroke-width="2" class="event-icon icon-hover" />
          <span class="event-title">{{ event.title }}</span>
          <span class="event-date">{{ event.date }}</span>
        </div>
      </div>
    </div>

    <!-- 待办提醒 -->
    <div class="section">
      <div class="section-header">
        <h2 class="section-title">待办提醒</h2>
        <a-button type="link" class="view-all-btn" @click="router.push('/reminders')">
          查看全部
          <ArrowRight :size="14" />
        </a-button>
      </div>
      <div class="reminder-list">
        <div v-for="reminder in mockData.upcomingReminders" :key="reminder.id" class="reminder-item">
          <component :is="reminder.icon" :size="18" :stroke-width="2" class="reminder-icon icon-hover" />
          <span class="reminder-title">{{ reminder.title }}</span>
          <span class="reminder-date">{{ reminder.date }}</span>
          <span class="reminder-priority" :class="reminder.priority">
            {{ reminder.priority === 'high' ? '紧急' : reminder.priority === 'medium' ? '一般' : '低' }}
          </span>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.home-page {
  display: flex;
  flex-direction: column;
  gap: 24px;
  padding-bottom: 24px;
}

/* 欢迎横幅 */
.welcome-banner {
  background: linear-gradient(135deg, var(--color-primary, #ff8c42) 0%, var(--color-primary-hover, #ffa366) 100%);
  border-radius: var(--radius-xl, 28px);
  padding: 24px 28px;
  color: white;
  position: relative;
  overflow: hidden;
}

.welcome-content {
  position: relative;
  z-index: 1;
}

.welcome-title {
  font-size: 24px;
  font-weight: 800;
  margin: 0 0 8px 0;
}

.welcome-subtitle {
  font-size: 15px;
  opacity: 0.9;
  margin: 0;
}

.welcome-decoration {
  position: absolute;
  right: 24px;
  top: 50%;
  transform: translateY(-50%);
  opacity: 0.3;
  color: white;
}

/* 宠物档案卡片 */
.profile-card {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 20px;
  background: var(--color-bg-elevated, #ffffff);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border, #f0ebe3);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  cursor: pointer;
  transition: all var(--duration-normal, 0.3s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.profile-card:hover {
  border-color: var(--color-primary, #ff8c42);
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg, 2px 3px 0 rgba(255, 140, 66, 0.18));
}

.profile-avatar {
  width: 72px;
  height: 72px;
  border-radius: var(--radius-lg, 20px);
  background: linear-gradient(135deg, var(--color-primary-bg, #fff5eb) 0%, #fff7ed 100%);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  transition: transform var(--duration-fast, 0.2s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
}

.profile-card:hover .profile-avatar {
  transform: scale(1.1) rotate(-5deg);
}

.avatar-icon {
  color: var(--color-primary, #ff8c42);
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
  font-size: 20px;
  font-weight: 800;
  color: var(--color-text, #2d3436);
  margin: 0;
}

.profile-meta {
  font-size: 14px;
  color: var(--color-text-secondary, #636e72);
  margin: 0 0 10px 0;
}

.profile-tags {
  display: flex;
  align-items: center;
  gap: 6px;
  flex-wrap: wrap;
}

.more-tags {
  font-size: 12px;
  color: var(--color-text-tertiary, #b2bec3);
}

.profile-arrow {
  color: var(--color-text-tertiary, #b2bec3);
  transition: all var(--duration-fast, 0.2s) var(--ease-out, cubic-bezier(0.34, 1.56, 0.64, 1));
}

.profile-card:hover .profile-arrow {
  transform: translateX(4px);
  color: var(--color-primary, #ff8c42);
}

/* 区块 */
.section {
  display: flex;
  flex-direction: column;
  gap: 14px;
}

.section-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.section-title {
  font-size: 18px;
  font-weight: 700;
  color: var(--color-text, #2d3436);
  margin: 0;
}

.view-all-btn {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-primary, #ff8c42);
  display: flex;
  align-items: center;
  gap: 4px;
}

/* 快速操作 */
.actions-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 12px;
}

.action-card {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 20px 12px;
  background: var(--color-bg-elevated, #ffffff);
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  border: 2px solid var(--color-border, #f0ebe3);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  cursor: pointer;
  transition: all var(--duration-normal, 0.3s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.action-card:hover {
  border-color: var(--color-primary, #ff8c42);
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg, 2px 3px 0 rgba(255, 140, 66, 0.18));
}

.action-card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.action-icon {
  color: var(--color-primary, #ff8c42);
}

.action-label {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text, #2d3436);
}

/* 事件列表 */
.event-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
  background: var(--color-bg-elevated, #ffffff);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border, #f0ebe3);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  padding: 14px;
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.event-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  background: white;
  border-radius: var(--radius-md, 14px);
  transition: background var(--duration-fast, 0.2s);
}

.event-item:hover {
  background: var(--color-primary-bg, #fff5eb);
}

.event-icon {
  color: var(--color-primary, #ff8c42);
}

.event-title {
  flex: 1;
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text, #2d3436);
}

.event-date {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-tertiary, #b2bec3);
  padding: 4px 10px;
  background: var(--color-bg-warm, #fff8f0);
  border-radius: var(--radius-full, 9999px);
}

/* 提醒列表 */
.reminder-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
  background: var(--color-bg-elevated, #ffffff);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border, #f0ebe3);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  padding: 14px;
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.reminder-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  background: white;
  border-radius: var(--radius-md, 14px);
  transition: background var(--duration-fast, 0.2s);
}

.reminder-item:hover {
  background: var(--color-primary-bg, #fff5eb);
}

.reminder-icon {
  color: var(--color-primary, #ff8c42);
}

.reminder-title {
  flex: 1;
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text, #2d3436);
}

.reminder-date {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-tertiary, #b2bec3);
}

.reminder-priority {
  font-size: 11px;
  font-weight: 700;
  padding: 4px 10px;
  border-radius: var(--radius-full, 9999px);
}

.reminder-priority.high {
  background: var(--color-error-bg, #fff0f0);
  color: var(--color-error, #ff6b6b);
}

.reminder-priority.medium {
  background: var(--color-warning-bg, #fff9eb);
  color: var(--color-warning, #ffb347);
}

.reminder-priority.low {
  background: var(--color-success-bg, #f0faf4);
  color: var(--color-success, #7ec8a0);
}

/* 响应式 */
@media (max-width: 768px) {
  .actions-grid {
    grid-template-columns: repeat(2, 1fr);
  }

  .welcome-decoration {
    opacity: 0.2;
  }
}
</style>
