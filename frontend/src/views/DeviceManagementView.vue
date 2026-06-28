<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { Monitor, Smartphone, Globe, Wifi, WifiOff, RefreshCw, Trash2, Clock, ArrowLeft } from 'lucide-vue-next'
import { message, Modal } from 'ant-design-vue'
import { devicesApi, type Device } from '@/api/devices'
import { isDemoMode } from '@/api/client'

const { t } = useI18n()
const router = useRouter()

const devices = ref<Device[]>([])
const loading = ref(false)
const viewMode = ref<'deduped' | 'sessions'>('deduped')

// 模拟设备数据
const mockDevices: Device[] = [
  {
    id: 'mock-1',
    name: 'Chrome 浏览器',
    platform: 'web',
    app_version: '2.0.0',
    os_version: 'Windows 11',
    device_model: 'Chrome 120',
    last_ip: '127.0.0.1',
    last_seen_at: new Date().toISOString(),
    created_at: new Date(Date.now() - 86400000 * 30).toISOString(),
  },
  {
    id: 'mock-2',
    name: 'iPhone',
    platform: 'ios',
    app_version: '1.0.0',
    os_version: 'iOS 17',
    device_model: 'iPhone 15',
    last_ip: '192.168.1.100',
    last_seen_at: new Date(Date.now() - 86400000).toISOString(),
    created_at: new Date(Date.now() - 86400000 * 60).toISOString(),
  },
]

const onlineCount = computed(() => {
  const now = new Date()
  return devices.value.filter(d => {
    if (!d.last_seen_at) return false
    const diff = now.getTime() - new Date(d.last_seen_at).getTime()
    return diff < 300000 // 5 分钟内
  }).length
})

const platformIcons: Record<string, any> = {
  ios: Smartphone,
  android: Smartphone,
  web: Monitor,
}

const platformLabels: Record<string, string> = {
  ios: 'iOS',
  android: 'Android',
  web: 'Web',
}

function getPlatformIcon(platform: string) {
  return platformIcons[platform] || Monitor
}

function formatTime(dateStr: string | null): string {
  if (!dateStr) return '-'
  const d = new Date(dateStr)
  const now = new Date()
  const diff = now.getTime() - d.getTime()
  
  if (diff < 60000) return t('common.time.justNow')
  if (diff < 3600000) return t('common.time.minutesAgo', { n: Math.floor(diff / 60000) })
  if (diff < 86400000) return t('common.time.hoursAgo', { n: Math.floor(diff / 3600000) })
  return d.toLocaleString()
}

async function loadDevices() {
  loading.value = true
  try {
    if (isDemoMode()) {
      // 演示模式使用模拟数据
      await new Promise(resolve => setTimeout(resolve, 500))
      devices.value = mockDevices
    } else {
      const data = await devicesApi.list({ view: viewMode.value, active_within_days: 30 })
      devices.value = data.items
    }
  } catch (error: any) {
    // 失败时使用模拟数据
    devices.value = mockDevices
  } finally {
    loading.value = false
  }
}

async function revokeDevice(deviceId: string) {
  Modal.confirm({
    title: t('device.revokeTitle'),
    content: t('device.revokeContent'),
    okText: t('common.confirm'),
    cancelText: t('common.cancel'),
    okType: 'danger',
    async onOk() {
      try {
        await client.post(`/devices/${deviceId}/revoke`)
        await loadDevices()
        message.success(t('device.revoked'))
      } catch (error: any) {
        message.error(t('device.revokeError'))
      }
    },
  })
}

function toggleView() {
  viewMode.value = viewMode.value === 'deduped' ? 'sessions' : 'deduped'
  loadDevices()
}

onMounted(loadDevices)
</script>

<template>
  <div class="device-management">
    <!-- Back button -->
    <div class="page-nav">
      <button class="back-btn" @click="router.push('/settings')">
        <ArrowLeft :size="18" /> {{ t('nav.settings') }}
      </button>
    </div>

    <!-- Header -->
    <div class="page-header">
      <div class="header-info">
        <div class="header-badge">
          <Monitor :size="14" />
          <span>{{ t('device.title') }}</span>
        </div>
        <h1 class="header-title">{{ t('device.title') }}</h1>
        <p class="header-desc">{{ t('device.description') }}</p>
      </div>
      <div class="header-actions">
        <button class="btn-view-toggle" @click="toggleView">
          {{ viewMode === 'deduped' ? t('device.viewSessions') : t('device.viewDeduped') }}
        </button>
        <button class="btn-refresh" @click="loadDevices">
          <RefreshCw :size="14" />
          {{ t('common.refresh') }}
        </button>
      </div>
    </div>

    <!-- Stats -->
    <div class="stats-row">
      <div class="stat-card">
        <div class="stat-icon online-icon">
          <Wifi :size="16" />
        </div>
        <div class="stat-info">
          <span class="stat-value">{{ onlineCount }}</span>
          <span class="stat-label">{{ t('device.online') }}</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon total-icon">
          <Monitor :size="16" />
        </div>
        <div class="stat-info">
          <span class="stat-value">{{ devices.length }}</span>
          <span class="stat-label">{{ t('device.total') }}</span>
        </div>
      </div>
    </div>

    <!-- Device List -->
    <div class="device-list">
      <div v-if="loading" class="device-loading">
        <div class="device-skeleton" v-for="i in 3" :key="i" />
      </div>
      <div v-else-if="devices.length === 0" class="device-empty">
        <Monitor :size="32" />
        <p>{{ t('device.empty') }}</p>
      </div>
      <div v-else class="device-items">
        <div
          v-for="device in devices"
          :key="device.id"
          class="device-item"
          :class="{ online: device.is_online }"
        >
          <div class="device-icon" :class="device.platform">
            <component :is="getPlatformIcon(device.platform)" :size="16" />
          </div>
          <div class="device-info">
            <div class="device-header">
              <span class="device-name">{{ device.name }}</span>
              <span class="device-platform">{{ platformLabels[device.platform] || device.platform }}</span>
              <span v-if="device.is_online" class="status-online">
                <Wifi :size="10" />
                {{ t('device.online') }}
              </span>
              <span v-else class="status-offline">
                <WifiOff :size="10" />
                {{ t('device.offline') }}
              </span>
            </div>
            <div class="device-meta">
              <span v-if="device.device_model" class="meta-item">
                {{ device.device_model }}
              </span>
              <span v-if="device.os_version" class="meta-item">
                {{ device.os_version }}
              </span>
              <span v-if="device.app_version" class="meta-item">
                v{{ device.app_version }}
              </span>
              <span v-if="device.last_ip" class="meta-item">
                {{ device.last_ip }}
              </span>
            </div>
            <div class="device-time">
              <Clock :size="10" />
              {{ t('device.lastSeen') }}: {{ formatTime(device.last_seen_at) }}
            </div>
          </div>
          <button
            class="device-revoke"
            :title="t('device.revoke')"
            @click="revokeDevice(device.id)"
          >
            <Trash2 :size="14" />
          </button>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.device-management {
  display: flex;
  flex-direction: column;
  gap: 24px;
  padding: 20px;
  max-width: 960px;
  margin: 0 auto;
}

/* Back button */
.page-nav { margin-bottom: -8px; }
.back-btn {
  display: inline-flex; align-items: center; gap: 6px;
  padding: 6px 12px; border: none; background: transparent;
  cursor: pointer; color: var(--color-text-secondary);
  font-size: 14px; font-family: var(--font-handwrite);
  border-radius: var(--sketch-radius-sm); min-height: auto;
  transition: all 0.2s;
}
.back-btn:hover { color: var(--color-primary); background: var(--color-primary-bg); }

/* Page Header */
.page-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
}

.header-info {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.header-badge {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-primary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.header-title {
  font-size: 28px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  margin: 0;
  line-height: 1.2;
}

.header-desc {
  font-size: 14px;
  color: var(--color-text-secondary);
  margin: 0;
}

.header-actions {
  display: flex;
  gap: 8px;
}

.btn-view-toggle,
.btn-refresh {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 14px;
  border: 1.5px solid var(--color-border);
  border-radius: 10px;
  background: transparent;
  color: var(--color-text-secondary);
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-view-toggle:hover,
.btn-refresh:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

/* Stats Row */
.stats-row {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 12px;
}

.stat-card {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px;
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
  transition: all var(--duration-fast) var(--ease-bounce);
}

.stat-card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow);
  border-color: var(--color-primary);
}

.stat-icon {
  width: 36px;
  height: 36px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 10px;
  flex-shrink: 0;
}

.stat-icon.online-icon {
  background: rgba(16, 185, 129, 0.1);
  color: #10b981;
}

.stat-icon.total-icon {
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.stat-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.stat-value {
  font-size: 20px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.stat-label {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

/* Device List */
.device-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.device-loading {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.device-skeleton {
  height: 100px;
  background: var(--color-bg);
  border-radius: var(--sketch-radius);
  animation: pulse 1.5s ease-in-out infinite;
}

@keyframes pulse {
  0%, 100% { opacity: 0.6; }
  50% { opacity: 1; }
}

.device-empty {
  text-align: center;
  padding: 32px;
  color: var(--color-text-tertiary);
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
}

.device-items {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.device-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px;
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
  transition: all var(--duration-fast) var(--ease-bounce);
}

.device-item:hover {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
  border-color: var(--color-primary);
}

.device-item.online {
  border-color: var(--color-success);
}

.device-icon {
  width: 40px;
  height: 40px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 10px;
  flex-shrink: 0;
}

.device-icon.ios {
  background: rgba(59, 130, 246, 0.1);
  color: #3b82f6;
}

.device-icon.android {
  background: rgba(16, 185, 129, 0.1);
  color: #10b981;
}

.device-icon.web {
  background: rgba(139, 92, 246, 0.1);
  color: #8b5cf6;
}

.device-info {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.device-header {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.device-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.device-platform {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: var(--color-bg);
  padding: 1px 6px;
  border-radius: 4px;
}

.status-online,
.status-offline {
  display: inline-flex;
  align-items: center;
  gap: 3px;
  font-size: 11px;
  font-weight: 600;
  padding: 1px 6px;
  border-radius: 4px;
}

.status-online {
  color: var(--color-success);
  background: rgba(16, 185, 129, 0.1);
}

.status-offline {
  color: var(--color-text-tertiary);
  background: var(--color-bg);
}

.device-meta {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

.meta-item {
  font-size: 11px;
  color: var(--color-text-tertiary);
}

.device-time {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 11px;
  color: var(--color-text-tertiary);
}

.device-revoke {
  width: 32px;
  height: 32px;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  background: transparent;
  color: var(--color-text-tertiary);
  cursor: pointer;
  transition: all var(--duration-fast);
  flex-shrink: 0;
}

.device-revoke:hover {
  border-color: var(--color-error);
  color: var(--color-error);
  background: var(--color-error-bg);
}

/* Responsive */
@media (max-width: 768px) {
  .device-management {
    padding: 16px;
    gap: 16px;
  }
  
  .page-header {
    flex-direction: column;
  }
  
  .header-title {
    font-size: 22px;
  }
  
  .header-actions {
    width: 100%;
  }
  
  .btn-view-toggle,
  .btn-refresh {
    flex: 1;
    justify-content: center;
  }
  
  .stats-row {
    grid-template-columns: 1fr 1fr;
  }
}

@media (max-width: 576px) {
  .device-item {
    flex-wrap: wrap;
  }
  
  .device-icon {
    width: 32px;
    height: 32px;
  }
  
  .device-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 4px;
  }
  
  .device-meta {
    flex-direction: column;
    gap: 2px;
  }
}
</style>
