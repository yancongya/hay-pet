<script setup lang="ts">
import { ref, computed, onMounted, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { useSyncSocket } from '@/composables/useSyncSocket'
import { syncApi } from '@/api/sync'
import { devicesApi, type Device } from '@/api/devices'
import { isDemoMode } from '@/api/client'
import {
  Monitor,
  Smartphone,
  RefreshCw,
  Wifi,
  WifiOff,
  CheckCircle,
  AlertCircle,
  Clock,
  ArrowLeft,
} from 'lucide-vue-next'

const { t } = useI18n()
const router = useRouter()
const authStore = useAuthStore()
const { isConnected, lastMessage, connect, disconnect } = useSyncSocket()

const isSyncing = ref(false)
const isLoadingDevices = ref(false)
const lastSyncTime = ref<string | null>(null)
const syncStatus = ref<'idle' | 'syncing' | 'success' | 'error'>('idle')
const devices = ref<Device[]>([])
const onlineCount = ref(0)

// 模拟设备数据
const mockDevices: Device[] = [
  {
    id: 'mock-1',
    name: '当前设备',
    platform: 'web',
    app_version: '2.0.0',
    os_version: 'Windows 11',
    device_model: 'Chrome',
    last_ip: '127.0.0.1',
    last_seen_at: new Date().toISOString(),
    created_at: new Date().toISOString(),
  },
]

// 加载设备列表
async function loadDevices() {
  isLoadingDevices.value = true
  try {
    if (isDemoMode()) {
      // 演示模式使用模拟数据
      await new Promise(resolve => setTimeout(resolve, 500))
      devices.value = mockDevices
      onlineCount.value = 1
    } else {
      const response = await devicesApi.list({ view: 'deduped', active_within_days: 30 })
      devices.value = response.items
      onlineCount.value = response.online_count
    }
  } catch (error) {
    console.error('Failed to load devices:', error)
    // 失败时使用模拟数据
    devices.value = mockDevices
    onlineCount.value = 1
  } finally {
    isLoadingDevices.value = false
  }
}

// 获取设备图标
function getDeviceIcon(platform: string) {
  switch (platform) {
    case 'ios':
    case 'android':
      return Smartphone
    case 'web':
    default:
      return Monitor
  }
}

// 连接 WebSocket 并加载设备
onMounted(() => {
  loadDevices()
  if (authStore.isLoggedIn && !isDemoMode()) {
    connect()
  }
})

// 同步数据
async function handleSync() {
  if (isSyncing.value) return
  
  isSyncing.value = true
  syncStatus.value = 'syncing'
  
  try {
    if (isDemoMode()) {
      // 演示模式模拟同步
      await new Promise(resolve => setTimeout(resolve, 1000))
    } else {
      const response = await syncApi.pull()
      if (response.changes.length > 0) {
        console.log('Received changes:', response.changes)
      }
    }
    
    lastSyncTime.value = new Date().toISOString()
    syncStatus.value = 'success'
    await loadDevices()
  } catch (error) {
    console.error('Sync failed:', error)
    syncStatus.value = 'error'
  } finally {
    isSyncing.value = false
  }
}

// 监听 WebSocket 消息
watch(lastMessage, (message) => {
  if (message?.type === 'sync_change') {
    handleSync()
  }
})

const connectionStatus = computed(() => ({
  icon: isConnected.value ? Wifi : WifiOff,
  text: isConnected.value ? t('sync.connected') : t('sync.disconnected'),
  color: isConnected.value ? 'var(--color-success)' : 'var(--color-error)',
}))
</script>

<template>
  <div class="sync-page">
    <div class="page-header">
      <button class="back-btn" @click="router.back()">
        <ArrowLeft :size="20" />
      </button>
      <div class="header-content">
        <h1 class="page-title">{{ t('sync.title') }}</h1>
        <p class="page-subtitle">{{ t('sync.subtitle') }}</p>
      </div>
    </div>

    <!-- 连接状态 -->
    <div class="status-card">
      <div class="status-icon" :style="{ color: connectionStatus.color }">
        <component :is="connectionStatus.icon" :size="24" />
      </div>
      <div class="status-info">
        <div class="status-label">{{ t('sync.connectionStatus') }}</div>
        <div class="status-value" :style="{ color: connectionStatus.color }">
          {{ connectionStatus.text }}
        </div>
      </div>
      <button class="sync-btn" @click="handleSync" :disabled="isSyncing">
        <RefreshCw :size="18" :class="{ spinning: isSyncing }" />
        <span>{{ isSyncing ? t('sync.syncing') : t('sync.syncNow') }}</span>
      </button>
    </div>

    <!-- 同步状态 -->
    <div v-if="syncStatus !== 'idle'" class="sync-status">
      <div v-if="syncStatus === 'syncing'" class="status-item">
        <RefreshCw :size="16" class="spinning" />
        <span>{{ t('sync.syncing') }}</span>
      </div>
      <div v-else-if="syncStatus === 'success'" class="status-item success">
        <CheckCircle :size="16" />
        <span>{{ t('sync.syncSuccess') }}</span>
      </div>
      <div v-else-if="syncStatus === 'error'" class="status-item error">
        <AlertCircle :size="16" />
        <span>{{ t('sync.syncError') }}</span>
      </div>
    </div>

    <!-- 设备列表 -->
    <div class="section">
      <h2 class="section-title">{{ t('sync.devices') }} ({{ devices.length }})</h2>
      <div v-if="isLoadingDevices" class="loading-devices">
        <RefreshCw :size="16" class="spinning" />
        <span>{{ t('common.status.loading') }}</span>
      </div>
      <div v-else-if="devices.length === 0" class="empty-devices">
        <Monitor :size="32" />
        <span>{{ t('sync.noDevices') }}</span>
      </div>
      <div v-else class="device-list">
        <div v-for="device in devices" :key="device.id" class="device-item">
          <div class="device-icon">
            <component :is="getDeviceIcon(device.platform)" :size="20" />
          </div>
          <div class="device-info">
            <div class="device-name">{{ device.device_model || device.platform }}</div>
            <div class="device-meta">
              <span class="device-platform">{{ device.platform }} {{ device.os_version }}</span>
              <span v-if="device.last_seen_at" class="last-seen">
                <Clock :size="12" />
                {{ new Date(device.last_seen_at).toLocaleDateString() }}
              </span>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 同步说明 -->
    <div class="section">
      <h2 class="section-title">{{ t('sync.howItWorks') }}</h2>
      <div class="info-cards">
        <div class="info-card">
          <div class="info-icon">1</div>
          <div class="info-content">
            <div class="info-title">{{ t('sync.step1Title') }}</div>
            <div class="info-desc">{{ t('sync.step1Desc') }}</div>
          </div>
        </div>
        <div class="info-card">
          <div class="info-icon">2</div>
          <div class="info-content">
            <div class="info-title">{{ t('sync.step2Title') }}</div>
            <div class="info-desc">{{ t('sync.step2Desc') }}</div>
          </div>
        </div>
        <div class="info-card">
          <div class="info-icon">3</div>
          <div class="info-content">
            <div class="info-title">{{ t('sync.step3Title') }}</div>
            <div class="info-desc">{{ t('sync.step3Desc') }}</div>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.sync-page {
  display: flex;
  flex-direction: column;
  gap: 24px;
  padding: 24px;
  max-width: 640px;
  margin: 0 auto;
}

.page-header {
  display: flex;
  align-items: center;
  gap: 16px;
}

.back-btn {
  width: 40px;
  height: 40px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
  flex-shrink: 0;
}

.back-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.header-content {
  flex: 1;
}

.page-title {
  font-size: 20px;
  font-weight: 700;
  margin: 0;
  font-family: var(--font-handwrite);
}

.page-subtitle {
  font-size: 13px;
  color: var(--color-text-secondary);
  margin: 4px 0 0 0;
}

/* 状态卡片 */
.status-card {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 20px;
  background: var(--color-bg-elevated);
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius);
}

.status-icon {
  width: 48px;
  height: 48px;
  background: var(--color-bg-secondary);
  border-radius: var(--sketch-radius-sm);
  display: flex;
  align-items: center;
  justify-content: center;
}

.status-info {
  flex: 1;
}

.status-label {
  font-size: 12px;
  color: var(--color-text-secondary);
}

.status-value {
  font-size: 16px;
  font-weight: 600;
}

.sync-btn {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 10px 20px;
  background: var(--color-primary);
  color: white;
  border: none;
  border-radius: var(--sketch-radius-sm);
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
}

.sync-btn:hover:not(:disabled) {
  background: var(--color-primary-hover);
}

.sync-btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.spinning {
  animation: spin 1s linear infinite;
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

/* 同步状态 */
.sync-status {
  padding: 12px 16px;
  background: var(--color-bg-secondary);
  border-radius: var(--sketch-radius-sm);
}

.status-item {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 14px;
}

.status-item.success {
  color: var(--color-success);
}

.status-item.error {
  color: var(--color-error);
}

/* 区块 */
.section {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.section-title {
  font-size: 18px;
  font-weight: 700;
  margin: 0;
}

/* 设备列表 */
.device-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.loading-devices,
.empty-devices {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 12px;
  padding: 32px;
  color: var(--color-text-secondary);
  font-size: 14px;
}

.device-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 16px;
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
}

.device-icon {
  width: 40px;
  height: 40px;
  background: var(--color-primary-bg);
  border-radius: var(--sketch-radius-sm);
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-primary);
}

.device-info {
  flex: 1;
}

.device-name {
  font-size: 14px;
  font-weight: 600;
}

.device-meta {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-top: 4px;
  font-size: 12px;
  color: var(--color-text-secondary);
}

.online-badge {
  color: var(--color-success);
  font-weight: 600;
}

.offline-badge {
  color: var(--color-text-secondary);
}

.last-seen {
  display: flex;
  align-items: center;
  gap: 4px;
}

/* 说明卡片 */
.info-cards {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.info-card {
  display: flex;
  gap: 16px;
  padding: 16px;
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
}

.info-icon {
  width: 32px;
  height: 32px;
  background: var(--color-primary-bg);
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 14px;
  font-weight: 700;
  color: var(--color-primary);
  flex-shrink: 0;
}

.info-content {
  flex: 1;
}

.info-title {
  font-size: 14px;
  font-weight: 600;
  margin-bottom: 4px;
}

.info-desc {
  font-size: 12px;
  color: var(--color-text-secondary);
  line-height: 1.5;
}

@media (max-width: 768px) {
  .sync-page {
    padding: 16px;
  }

  .status-card {
    flex-direction: column;
    text-align: center;
  }

  .sync-btn {
    width: 100%;
    justify-content: center;
  }
}
</style>
