<script setup lang="ts">
import { computed, ref, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import {
  LineChartOutlined,
  CalendarOutlined,
  DollarOutlined,
  BellOutlined,
  PictureOutlined,
  EditOutlined,
  DeleteOutlined,
  PlusOutlined,
  ArrowUpOutlined,
  ArrowDownOutlined,
} from '@ant-design/icons-vue'

const route = useRoute()
const router = useRouter()
const petStore = usePetStore()
const activeTab = ref('overview')

const petId = computed(() => route.params.id as string)
const pet = computed(() => petStore.pets.find(p => p.id === petId.value))

onMounted(() => {
  if (petId.value) {
    petStore.setCurrentPet(petId.value)
  }
})

function getPetEmoji(type: string) {
  const emojis: Record<string, string> = {
    cat: '🐱', dog: '🐶', bird: '🐦', fish: '🐟',
    rabbit: '🐰', hamster: '🐹', other: '🐾'
  }
  return emojis[type] || '🐾'
}

// Mock 数据
const recentWeights = [
  { date: '2024-01-15', weight: 4.2 },
  { date: '2024-01-10', weight: 4.1 },
  { date: '2024-01-05', weight: 4.0 },
]

const upcomingReminders = [
  { id: '1', title: '打疫苗', due_date: '2024-01-20', priority: 'high' },
  { id: '2', title: '驱虫', due_date: '2024-01-25', priority: 'medium' },
]

const recentEvents = [
  { id: '1', type: 'vaccination', description: '狂犬疫苗', date: '2024-01-10' },
  { id: '2', type: 'checkup', description: '年度体检', date: '2024-01-05' },
]
</script>

<template>
  <div class="pet-dashboard" v-if="pet">
    <!-- 宠物头部信息 -->
    <div class="pet-header">
      <div class="pet-header-content">
        <div class="pet-avatar">
          <span class="emoji">{{ getPetEmoji(pet.type) }}</span>
        </div>
        <div class="pet-info">
          <h1 class="pet-name">{{ pet.name }}</h1>
          <p class="pet-meta">
            {{ pet.species || pet.type }}
            <span v-if="pet.birth_date"> · {{ pet.birth_date }}</span>
          </p>
        </div>
        <div class="pet-actions">
          <a-button type="text" size="small">
            <EditOutlined />
          </a-button>
          <a-button type="text" size="small" danger>
            <DeleteOutlined />
          </a-button>
        </div>
      </div>
    </div>

    <!-- Tab 导航 -->
    <div class="tab-nav">
      <button
        v-for="tab in [
          { key: 'overview', label: '概览', icon: '📊' },
          { key: 'weight', label: '体重', icon: '⚖️' },
          { key: 'events', label: '事件', icon: '📋' },
          { key: 'expenses', label: '花费', icon: '💰' },
          { key: 'reminders', label: '提醒', icon: '🔔' },
          { key: 'photos', label: '相册', icon: '📷' },
        ]"
        :key="tab.key"
        class="tab-btn"
        :class="{ active: activeTab === tab.key }"
        @click="activeTab = tab.key"
      >
        <span class="tab-icon">{{ tab.icon }}</span>
        <span class="tab-label">{{ tab.label }}</span>
      </button>
    </div>

    <!-- 内容区域 -->
    <div class="content-area">
      <!-- 概览 -->
      <div v-if="activeTab === 'overview'" class="overview-grid">
        <!-- 体重趋势卡片 -->
        <a-card class="overview-card weight-card">
          <template #title>
            <div class="card-title">
              <LineChartOutlined style="color: #10b981" />
              <span>体重趋势</span>
            </div>
          </template>
          <div class="weight-stats">
            <div class="stat">
              <span class="stat-value">4.2</span>
              <span class="stat-unit">kg</span>
              <span class="stat-label">当前</span>
            </div>
            <div class="stat">
              <span class="stat-change up">
                <ArrowUpOutlined /> +0.2
              </span>
              <span class="stat-label">较上次</span>
            </div>
          </div>
          <div class="mini-chart">
            <div v-for="(w, i) in recentWeights" :key="i" class="chart-bar-wrapper">
              <div class="chart-bar" :style="{ height: `${(w.weight / 5) * 100}%` }"></div>
              <span class="chart-label">{{ w.date.slice(5) }}</span>
            </div>
          </div>
          <a-button type="link" block @click="activeTab = 'weight'">
            查看详情 →
          </a-button>
        </a-card>

        <!-- 提醒卡片 -->
        <a-card class="overview-card reminder-card">
          <template #title>
            <div class="card-title">
              <BellOutlined style="color: #f59e0b" />
              <span>待办提醒</span>
            </div>
          </template>
          <div class="reminder-list">
            <div v-for="r in upcomingReminders" :key="r.id" class="reminder-item">
              <div class="reminder-dot" :class="r.priority"></div>
              <div class="reminder-content">
                <span class="reminder-title">{{ r.title }}</span>
                <span class="reminder-date">{{ r.due_date }}</span>
              </div>
            </div>
          </div>
          <a-button type="link" block @click="activeTab = 'reminders'">
            查看全部 →
          </a-button>
        </a-card>

        <!-- 最近事件卡片 -->
        <a-card class="overview-card event-card">
          <template #title>
            <div class="card-title">
              <CalendarOutlined style="color: #3b82f6" />
              <span>最近事件</span>
            </div>
          </template>
          <div class="event-list">
            <div v-for="e in recentEvents" :key="e.id" class="event-item">
              <span class="event-date">{{ e.date.slice(5) }}</span>
              <span class="event-desc">{{ e.description }}</span>
            </div>
          </div>
          <a-button type="link" block @click="activeTab = 'events'">
            查看全部 →
          </a-button>
        </a-card>

        <!-- 快速操作 -->
        <a-card class="overview-card actions-card">
          <template #title>
            <span>快速操作</span>
          </template>
          <div class="quick-actions">
            <a-button block @click="activeTab = 'weight'">
              <PlusOutlined /> 记录体重
            </a-button>
            <a-button block @click="activeTab = 'events'">
              <PlusOutlined /> 添加事件
            </a-button>
            <a-button block @click="activeTab = 'expenses'">
              <PlusOutlined /> 记花费
            </a-button>
            <a-button block @click="activeTab = 'reminders'">
              <PlusOutlined /> 设提醒
            </a-button>
          </div>
        </a-card>
      </div>

      <!-- 体重记录 -->
      <div v-else-if="activeTab === 'weight'" class="tab-content">
        <div class="content-header">
          <h2>体重记录</h2>
          <a-button type="primary"><PlusOutlined /> 记录体重</a-button>
        </div>
        <a-card>
          <a-empty description="暂无体重记录">
            <a-button type="primary">开始记录</a-button>
          </a-empty>
        </a-card>
      </div>

      <!-- 健康事件 -->
      <div v-else-if="activeTab === 'events'" class="tab-content">
        <div class="content-header">
          <h2>健康事件</h2>
          <a-button type="primary"><PlusOutlined /> 添加事件</a-button>
        </div>
        <a-card>
          <a-empty description="暂无健康事件" />
        </a-card>
      </div>

      <!-- 花费记录 -->
      <div v-else-if="activeTab === 'expenses'" class="tab-content">
        <div class="content-header">
          <h2>花费记录</h2>
          <a-button type="primary"><PlusOutlined /> 记花费</a-button>
        </div>
        <a-card>
          <a-empty description="暂无花费记录" />
        </a-card>
      </div>

      <!-- 提醒事项 -->
      <div v-else-if="activeTab === 'reminders'" class="tab-content">
        <div class="content-header">
          <h2>提醒事项</h2>
          <a-button type="primary"><PlusOutlined /> 添加提醒</a-button>
        </div>
        <a-card>
          <a-empty description="暂无提醒事项" />
        </a-card>
      </div>

      <!-- 照片相册 -->
      <div v-else-if="activeTab === 'photos'" class="tab-content">
        <div class="content-header">
          <h2>照片相册</h2>
          <a-button type="primary"><PlusOutlined /> 上传照片</a-button>
        </div>
        <a-card>
          <a-empty description="暂无照片" />
        </a-card>
      </div>
    </div>
  </div>

  <!-- 未选择宠物 -->
  <div v-else class="empty-state">
    <div class="empty-content">
      <span class="empty-icon">🐾</span>
      <h2>选择一只宠物</h2>
      <p>从左侧选择一只宠物，或添加一只新宠物</p>
    </div>
  </div>
</template>

<style scoped>
.pet-dashboard {
  min-height: 100vh;
}

/* 宠物头部 */
.pet-header {
  background: linear-gradient(135deg, #fff7ed 0%, #fef3c7 100%);
  padding: 24px 32px;
  border-bottom: 1px solid #fde68a;
}

.pet-header-content {
  display: flex;
  align-items: center;
  gap: 16px;
  max-width: 1200px;
  margin: 0 auto;
}

.pet-avatar {
  width: 64px;
  height: 64px;
  border-radius: 16px;
  background: #fff;
  display: flex;
  align-items: center;
  justify-content: center;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
}

.pet-avatar .emoji {
  font-size: 36px;
}

.pet-info {
  flex: 1;
}

.pet-name {
  font-size: 24px;
  font-weight: 700;
  color: #1c1917;
  margin: 0 0 4px 0;
}

.pet-meta {
  font-size: 14px;
  color: #78716c;
  margin: 0;
}

.pet-actions {
  display: flex;
  gap: 4px;
}

/* Tab 导航 */
.tab-nav {
  display: flex;
  gap: 2px;
  background: #fff;
  padding: 8px 32px;
  border-bottom: 1px solid #f0f0f0;
  max-width: 1200px;
  margin: 0 auto;
}

.tab-btn {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 16px;
  border: none;
  background: none;
  border-radius: 8px;
  cursor: pointer;
  font-size: 14px;
  color: #78716c;
  transition: all 0.2s ease;
}

.tab-btn:hover {
  background: #fafafa;
  color: #1c1917;
}

.tab-btn.active {
  background: #fff7ed;
  color: #f59e0b;
  font-weight: 500;
}

.tab-icon {
  font-size: 16px;
}

/* 内容区域 */
.content-area {
  max-width: 1200px;
  margin: 0 auto;
  padding: 24px 32px;
}

/* 概览网格 */
.overview-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 16px;
}

.overview-card {
  border-radius: 12px;
}

.card-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 16px;
  font-weight: 600;
}

/* 体重统计 */
.weight-stats {
  display: flex;
  align-items: baseline;
  gap: 24px;
  margin-bottom: 16px;
}

.stat-value {
  font-size: 36px;
  font-weight: 700;
  color: #1c1917;
}

.stat-unit {
  font-size: 16px;
  color: #78716c;
}

.stat-label {
  font-size: 12px;
  color: #a8a29e;
  margin-top: 4px;
}

.stat-change {
  font-size: 18px;
  font-weight: 600;
}

.stat-change.up {
  color: #ef4444;
}

.stat-change.down {
  color: #10b981;
}

/* 迷你图表 */
.mini-chart {
  display: flex;
  align-items: flex-end;
  gap: 8px;
  height: 80px;
  margin-bottom: 12px;
}

.chart-bar-wrapper {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
}

.chart-bar {
  width: 100%;
  background: linear-gradient(to top, #10b981, #34d399);
  border-radius: 4px 4px 0 0;
  min-height: 4px;
}

.chart-label {
  font-size: 10px;
  color: #a8a29e;
}

/* 提醒列表 */
.reminder-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
  margin-bottom: 12px;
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

.reminder-content {
  display: flex;
  flex-direction: column;
}

.reminder-title {
  font-size: 14px;
  font-weight: 500;
  color: #1c1917;
}

.reminder-date {
  font-size: 12px;
  color: #a8a29e;
}

/* 事件列表 */
.event-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
  margin-bottom: 12px;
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

.event-desc {
  color: #1c1917;
}

/* 快速操作 */
.quick-actions {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

/* Tab 内容 */
.tab-content {
  /* ... */
}

.content-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 16px;
}

.content-header h2 {
  font-size: 20px;
  font-weight: 600;
  color: #1c1917;
  margin: 0;
}

/* 空状态 */
.empty-state {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 100vh;
  margin-left: -240px;
}

.empty-content {
  text-align: center;
}

.empty-icon {
  font-size: 64px;
  display: block;
  margin-bottom: 16px;
}

.empty-content h2 {
  font-size: 24px;
  font-weight: 600;
  color: #1c1917;
  margin: 0 0 8px 0;
}

.empty-content p {
  font-size: 16px;
  color: #78716c;
  margin: 0;
}
</style>
