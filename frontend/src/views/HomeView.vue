<script setup lang="ts">
import { computed } from 'vue'
import { useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { usePetStore } from '@/stores/pet'
import { useEventsStore } from '@/stores/events'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useSettingsStore } from '@/stores/settings'
import { MOCK_PET_PROFILES } from '@/mock/data'
import { isDemoMode } from '@/api/client'
import {
  Scale,
  ClipboardList,
  DollarSign,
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
  CalendarCheck,
  Clock,
  BarChart3,
} from 'lucide-vue-next'
import { type Component } from 'vue'
import { Modal, message } from 'ant-design-vue'
import StatsCard from '@/components/common/StatsCard.vue'
import StatsGrid from '@/components/common/StatsGrid.vue'
import EmptyState from '@/components/common/EmptyState.vue'

const { t } = useI18n()
const router = useRouter()
const petStore = usePetStore()
const eventsStore = useEventsStore()
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const settingsStore = useSettingsStore()
const currentPet = computed(() => petStore.currentPet)

// 体重单位转换
function convertWeight(weightInGrams: number, targetUnit: string): { value: number; unit: string } {
  switch (targetUnit) {
    case 'kg':
      return { value: weightInGrams / 1000, unit: 'kg' }
    case 'lb':
      return { value: weightInGrams / 453.592, unit: 'lb' }
    case 'g':
    default:
      return { value: weightInGrams, unit: 'g' }
  }
}

// 格式化体重显示
function formatWeight(weightInGrams: number): string {
  const converted = convertWeight(weightInGrams, settingsStore.weightUnit)
  if (converted.value < 1 && converted.unit === 'kg') {
    return `${(converted.value * 1000).toFixed(0)}g`
  }
  return converted.value < 10
    ? `${converted.value.toFixed(1)}${converted.unit}`
    : `${converted.value.toFixed(0)}${converted.unit}`
}

// 获取宠物类型翻译
function getPetTypeLabel(type: string): string {
  const key = `pet.type.${type}`
  const translated = t(key)
  return translated !== key ? translated : type
}

// 获取品种翻译
function getSpeciesLabel(type: string, species: string): string {
  if (!species) return ''
  if (type === 'parrot') {
    const key = `parrot.breed.${species}`
    const translated = t(key)
    return translated !== key ? translated : species
  }
  return species
}

// 获取颜色翻译
function getColorLabel(type: string, species: string, color: string): string {
  if (!color) return ''
  if (type === 'parrot') {
    const key = `parrot.color.${color}`
    const translated = t(key)
    return translated !== key ? translated : color
  }
  return color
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

const profile = computed(() => {
  // Demo 模式使用 mock profiles
  if (isDemoMode()) {
    return MOCK_PET_PROFILES[petStore.activePetId || ''] || null
  }
  // 真实模式使用宠物数据构建 profile
  const pet = currentPet.value
  if (!pet) return null
  return {
    name: pet.name,
    type: pet.type,
    species: pet.species,
    gender: pet.gender,
    birth_date: pet.birth_date,
    contract_date: pet.created_at,
    avatar_url: pet.avatar_url,
  }
})

const age = computed(() => {
  if (!currentPet.value?.birth_date) return null
  const birth = new Date(currentPet.value.birth_date)
  const now = new Date()
  const years = now.getFullYear() - birth.getFullYear()
  const months = now.getMonth() - birth.getMonth()
  if (years > 0) return `${years}${t('common.unit.years')}${months > 0 ? months + t('common.unit.months') : ''}`
  if (months > 0) return `${months}${t('common.unit.months')}`
  return null
})

const contractDuration = computed(() => {
  if (!profile.value?.contract_date) return null
  const start = new Date(profile.value.contract_date)
  const now = new Date()
  const years = now.getFullYear() - start.getFullYear()
  const months = now.getMonth() - start.getMonth()
  if (years > 0) return `${years}${t('common.unit.year')}${months > 0 ? months + t('common.unit.months') : ''}`
  if (months > 0) return `${months}${t('common.unit.months')}`
  return t('common.duration.lessThanMonth')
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
    weight: '35g', weightChange: '+2', weightUp: true,
    events: 3, expenses: 520, reminders: 2,
    recentEvents: [
      { id: '1', title: '体检', date: '01-10', icon: Stethoscope },
      { id: '2', title: '驱虫', date: '01-05', icon: Syringe },
    ],
    upcomingReminders: [
      { id: '1', title: '剪羽', date: '01-20', priority: 'medium', icon: Scissors },
      { id: '2', title: '洗澡', date: '01-25', priority: 'low', icon: ShowerHead },
    ],
  },
  'pet-002': {
    weight: '120g', weightChange: '+5', weightUp: true,
    events: 5, expenses: 880, reminders: 3,
    recentEvents: [
      { id: '1', title: '体检', date: '01-12', icon: Stethoscope },
      { id: '2', title: '驱虫', date: '01-08', icon: Syringe },
    ],
    upcomingReminders: [
      { id: '1', title: '剪羽', date: '01-22', priority: 'medium', icon: Scissors },
      { id: '2', title: '洗澡', date: '01-28', priority: 'low', icon: ShowerHead },
    ],
  },
  'pet-003': {
    weight: '450g', weightChange: '-10', weightUp: false,
    events: 2, expenses: 350, reminders: 1,
    recentEvents: [
      { id: '1', title: '体检', date: '01-15', icon: Stethoscope },
    ],
    upcomingReminders: [
      { id: '1', title: '驱虫', date: '01-30', priority: 'medium', icon: Syringe },
    ],
  },
}

const mockData = computed(() => {
  return petMockData[currentPet.value?.id || ''] || petMockData['pet-001']
})

const stats = computed(() => {
  const now = new Date()
  const monthStart = new Date(now.getFullYear(), now.getMonth(), 1)
  const completedThisMonth = eventsStore.currentRecords.value.filter(r =>
    r.event_category === 'checkin_record' && new Date(r.date) >= monthStart
  ).length

  if (isDemoMode()) {
    const mock = petMockData[currentPet.value?.id || ''] || petMockData['pet-001']
    return [
      { icon: Scale, label: t('home.stats.weight'), value: mock.weight, color: '#10b981', change: mock.weightChange, changeUp: mock.weightUp, path: '/details', query: { type: 'weight' } },
      { icon: ClipboardList, label: t('home.stats.events'), value: `${mock.events} ${t('home.stats.pieces')}`, color: '#3b82f6', change: t('home.stats.thisMonth'), changeUp: true, path: '/details', query: { type: 'event' } },
      { icon: DollarSign, label: t('home.stats.expenses'), value: `¥${mock.expenses}`, color: '#8b5cf6', change: t('home.stats.thisMonth'), changeUp: true, path: '/details', query: { type: 'expense' } },
      { icon: CalendarCheck, label: t('home.stats.checkin'), value: `${completedThisMonth} ${t('common.unit.times')}`, color: '#f59e0b', change: t('home.stats.thisMonth'), changeUp: true, path: '/details', query: { type: 'event' } },
    ]
  }

  // 真实模式：从 stores 获取数据
  const latestWeight = weightStore.latestWeight.value
  const weightChange = weightStore.weightChange.value
  const totalExpenses = expensesStore.totalAmount.value
  const eventCount = eventsStore.currentRecords.value.length

  return [
    { icon: Scale, label: t('home.stats.weight'), value: latestWeight ? formatWeight(latestWeight) : '-', color: '#10b981', change: weightChange ? `${weightChange.value > 0 ? '+' : ''}${weightChange.value.toFixed(1)}` : null, changeUp: weightChange?.isUp, path: '/details', query: { type: 'weight' } },
    { icon: ClipboardList, label: t('home.stats.events'), value: `${eventCount} ${t('home.stats.pieces')}`, color: '#3b82f6', change: t('home.stats.thisMonth'), changeUp: true, path: '/details', query: { type: 'event' } },
    { icon: DollarSign, label: t('home.stats.expenses'), value: `¥${totalExpenses}`, color: '#8b5cf6', change: t('home.stats.thisMonth'), changeUp: true, path: '/details', query: { type: 'expense' } },
    { icon: CalendarCheck, label: t('home.stats.checkin'), value: `${completedThisMonth} ${t('common.unit.times')}`, color: '#f59e0b', change: t('home.stats.thisMonth'), changeUp: true, path: '/details', query: { type: 'event' } },
  ]
})

function confirmCheckin(task: any) {
  const countdown = eventsStore.getCountdown(task)
  const countdownText = countdown < 0
    ? t('record.task.overdue', { days: Math.abs(countdown) })
    : countdown === 0
      ? t('record.task.today')
      : t('record.task.upcoming', { days: countdown })

  Modal.confirm({
    title: task.description,
    content: countdownText,
    okText: countdown < 0 ? t('home.task.makeCheckin') : t('home.task.checkin'),
    cancelText: t('common.action.cancel'),
    async onOk() {
      const success = await eventsStore.completeCheckin(task.id)
      if (success) {
        message.success(t('details.task.checkinSuccess'))
      }
    },
  })
}
</script>

<template>
  <div class="home-page">
    <!-- 欢迎横幅 -->
    <div class="welcome-banner">
      <div class="welcome-content">
        <h2 class="welcome-title">{{ t('home.welcome.greeting') }}</h2>
        <p class="welcome-subtitle">{{ t('home.welcome.subtitle', { pet: currentPet?.name || t('home.welcome.defaultPet') }) }}</p>
      </div>
      <div class="welcome-decoration">
        <PawPrint :size="80" :stroke-width="1" />
      </div>
    </div>

    <!-- 无宠物时显示空状态 -->
    <template v-if="!petStore.hasPets">
      <EmptyState
        :icon="PawPrint"
        :text="t('common.empty.noPet')"
        :description="t('common.empty.noPetDesc')"
        :action-text="t('common.empty.addPet')"
        action-path="/settings"
      />
    </template>

    <template v-else>
    <div v-if="currentPet && profile" class="profile-card al-icon-wrapper" @click="router.push('/profile')">
      <div class="profile-avatar">
        <img v-if="currentPet.avatar_url" :src="currentPet.avatar_url" class="profile-avatar-img" />
        <component v-else :is="getPetIcon(currentPet.type)" :size="40" :stroke-width="1.5" class="avatar-icon" />
      </div>
      <div class="profile-info">
        <div class="profile-header">
          <h3 class="profile-name">{{ currentPet.name }}</h3>
          <a-tag v-if="currentPet.gender === 'male'" color="blue">{{ t('common.gender.male') }}</a-tag>
          <a-tag v-else-if="currentPet.gender === 'female'" color="pink">{{ t('common.gender.female') }}</a-tag>
        </div>
        <p class="profile-meta">
          {{ getPetDescription(currentPet) }}
          <span v-if="age"> · {{ age }}</span>
          <span v-if="contractDuration"> · {{ t('home.profile.companionDuration') }} {{ contractDuration }}</span>
        </p>
        <div class="profile-tags" v-if="profile.personality_tags?.length > 0">
          <a-tag v-for="tag in (profile.personality_tags || []).slice(0, 3)" :key="tag" size="small" color="orange">
            {{ tag }}
          </a-tag>
          <span v-if="(profile.personality_tags || []).length > 3" class="more-tags">
            +{{ (profile.personality_tags || []).length - 3 }}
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
        :path="stat.path"
        :query="stat.query"
      />
    </StatsGrid>

    <!-- 年度报告入口 -->
    <div class="annual-report-entry" @click="router.push('/annual-report')">
      <div class="entry-icon">
        <BarChart3 :size="24" />
      </div>
      <div class="entry-content">
        <h3 class="entry-title">{{ t('home.annualReport.title') }}</h3>
        <p class="entry-desc">{{ t('home.annualReport.desc') }}</p>
      </div>
      <ArrowRight class="entry-arrow" :size="20" />
    </div>

    <!-- 最近事件 -->
    <div class="section">
      <div class="section-header">
        <h2 class="section-title">{{ t('home.section.recentEvents') }}</h2>
        <a-button type="link" class="view-all-btn" @click="router.push('/details')">
          {{ t('common.action.viewAll') }}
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

    <!-- 待办事项 (倒计时) -->
    <div v-if="eventsStore.pendingTasks.value.length > 0" class="section">
      <div class="section-header">
        <h2 class="section-title">{{ t('home.section.pendingTasks') }}</h2>
        <a-button type="link" class="view-all-btn" @click="router.push('/details')">
          {{ t('common.action.viewAll') }}
          <ArrowRight :size="14" />
        </a-button>
      </div>
      <div class="task-list">
        <div v-for="task in eventsStore.pendingTasks.value" :key="task.id" class="task-item" @click="confirmCheckin(task)">
          <CalendarCheck :size="18" :stroke-width="2" class="task-icon" />
          <div class="task-info">
            <span class="task-name">{{ task.description }}</span>
            <span class="task-meta">
              <Clock :size="12" />
              <span :class="eventsStore.getCountdown(task) < 0 ? 'overdue' : eventsStore.getCountdown(task) === 0 ? 'today' : ''">
                {{ eventsStore.getCountdown(task) < 0 ? t('record.task.overdue', { days: Math.abs(eventsStore.getCountdown(task)) }) : eventsStore.getCountdown(task) === 0 ? t('record.task.today') : t('record.task.upcoming', { days: eventsStore.getCountdown(task) }) }}
              </span>
            </span>
          </div>
          <span class="task-action" :class="{ overdue: eventsStore.getCountdown(task) < 0 }">{{ eventsStore.getCountdown(task) < 0 ? t('home.task.makeCheckin') : t('home.task.checkin') }}</span>
        </div>
      </div>
    </div>
    </template>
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
  background: linear-gradient(135deg, var(--color-primary-bg, #fff5eb) 0%, var(--color-bg-warm, #fff8f0) 100%);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  overflow: hidden;
  transition: transform var(--duration-fast, 0.2s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
}

.profile-avatar-img {
  width: 100%;
  height: 100%;
  object-fit: cover;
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

/* 年度报告入口 */
.annual-report-entry {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 20px;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  color: white;
  cursor: pointer;
  transition: all var(--duration-normal, 0.3s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
}

.annual-report-entry:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 24px rgba(102, 126, 234, 0.4);
}

.entry-icon {
  width: 48px;
  height: 48px;
  background: rgba(255, 255, 255, 0.2);
  border-radius: 12px;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.entry-content {
  flex: 1;
}

.entry-title {
  font-size: 16px;
  font-weight: 700;
  margin: 0 0 4px 0;
}

.entry-desc {
  font-size: 13px;
  opacity: 0.8;
  margin: 0;
}

.entry-arrow {
  opacity: 0.6;
  transition: transform var(--duration-fast, 0.2s);
}

.annual-report-entry:hover .entry-arrow {
  transform: translateX(4px);
  opacity: 1;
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
  background: var(--color-bg-elevated);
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
.task-list {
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

.task-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  background: var(--color-bg-elevated);
  border-radius: var(--radius-md, 14px);
  cursor: pointer;
  transition: all var(--duration-fast, 0.2s);
}

.task-item:hover {
  background: var(--color-primary-bg, #fff5eb);
}

.task-action {
  font-size: 12px;
  font-weight: 700;
  color: var(--color-primary);
  padding: 4px 10px;
  border-radius: var(--radius-full, 9999px);
  background: var(--color-primary-bg, #fff5eb);
  margin-left: auto;
  white-space: nowrap;
}
.task-action.overdue {
  color: var(--color-error, #ef4444);
  background: var(--color-error-bg, #fff0f0);
}

.task-icon {
  color: var(--color-primary, #ff8c42);
  flex-shrink: 0;
}

.task-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.task-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text, #2d3436);
}

.task-meta {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 12px;
  color: var(--color-text-tertiary, #b2bec3);
}

.task-meta .overdue { color: var(--color-error, #ef4444); font-weight: 600; }
.task-meta .today { color: var(--color-primary); font-weight: 600; }

/* 响应式 */
@media (max-width: 768px) {
  .welcome-decoration {
    opacity: 0.2;
  }
}
</style>
