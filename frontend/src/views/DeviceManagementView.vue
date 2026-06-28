<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { Monitor, Smartphone, Wifi, WifiOff, RefreshCw, Trash2, Clock } from 'lucide-vue-next'
import { message, Modal } from 'ant-design-vue'
import { devicesApi, type Device } from '@/api/devices'
import { isDemoMode } from '@/api/client'
import SettingsPageLayout from '@/components/layout/SettingsPageLayout.vue'

const { t } = useI18n()

const devices = ref<Device[]>([])
const loading = ref(false)
const viewMode = ref<'deduped' | 'sessions'>('deduped')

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
    return (now.getTime() - new Date(d.last_seen_at).getTime()) < 300000
  }).length
})

const platformIcons: Record<string, any> = {
  ios: Smartphone,
  android: Smartphone,
  web: Monitor,
}

function getPlatformIcon(platform: string) {
  return platformIcons[platform] || Monitor
}

function formatTime(dateStr: string | null): string {
  if (!dateStr) return '-'
  const diff = Date.now() - new Date(dateStr).getTime()
  if (diff < 60000) return t('common.time.justNow')
  if (diff < 3600000) return t('common.time.minutesAgo', { n: Math.floor(diff / 60000) })
  if (diff < 86400000) return t('common.time.hoursAgo', { n: Math.floor(diff / 3600000) })
  return new Date(dateStr).toLocaleString()
}

function isOnline(device: Device): boolean {
  if (!device.last_seen_at) return false
  return (Date.now() - new Date(device.last_seen_at).getTime()) < 300000
}

async function loadDevices() {
  loading.value = true
  try {
    if (isDemoMode()) {
      await new Promise(resolve => setTimeout(resolve, 500))
      devices.value = mockDevices
    } else {
      const data = await devicesApi.list({ view: viewMode.value, active_within_days: 30 })
      devices.value = data.items
    }
  } catch {
    devices.value = mockDevices
  } finally {
    loading.value = false
  }
}

function toggleView() {
  viewMode.value = viewMode.value === 'deduped' ? 'sessions' : 'deduped'
  loadDevices()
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
        if (isDemoMode()) {
          devices.value = devices.value.filter(d => d.id !== deviceId)
        } else {
          await devicesApi.revoke(deviceId)
          await loadDevices()
        }
        message.success(t('device.revoked'))
      } catch {
        message.error(t('device.revokeError'))
      }
    },
  })
}

onMounted(loadDevices)
</script>

<template>
  <SettingsPageLayout
    :title="t('device.title')"
    :description="t('device.description')"
    :icon="Monitor"
  >
    <template #actions>
      <button class="btn-action" @click="toggleView">
        {{ viewMode === 'deduped' ? t('device.viewSessions') : t('device.viewDeduped') }}
      </button>
      <button class="btn-action" @click="loadDevices">
        <RefreshCw :size="14" />
        {{ t('common.refresh') }}
      </button>
    </template>

    <!-- 统计卡片 -->
    <div class="stats-row">
      <div class="stat-card">
        <div class="stat-icon online">
          <Wifi :size="16" />
        </div>
        <div class="stat-content">
          <span class="stat-value">{{ onlineCount }}</span>
          <span class="stat-label">{{ t('device.online') }}</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon total">
          <Monitor :size="16" />
        </div>
        <div class="stat-content">
          <span class="stat-value">{{ devices.length }}</span>
          <span class="stat-label">{{ t('device.total') }}</span>
        </div>
      </div>
    </div>

    <!-- 设备列表 -->
    <div class="device-list">
      <div v-if="loading" class="list-loading">
        <RefreshCw :size="16" class="spinning" />
        <span>{{ t('common.status.loading') }}</span>
      </div>

      <div v-else-if="devices.length === 0" class="list-empty">
        <Monitor :size="24" />
        <span>{{ t('device.empty') }}</span>
      </div>

      <div v-else class="list-items">
        <div
          v-for="device in devices"
          :key="device.id"
          class="list-item"
        >
          <div class="item-icon" :class="device.platform">
            <component :is="getPlatformIcon(device.platform)" :size="16" />
          </div>

          <div class="item-info">
            <div class="item-header">
              <span class="item-name">{{ device.name }}</span>
              <span class="item-badge" :class="{ online: isOnline(device) }">
                <Wifi v-if="isOnline(device)" :size="10" />
                <WifiOff v-else :size="10" />
                {{ isOnline(device) ? t('device.online') : t('device.offline') }}
              </span>
            </div>
            <div class="item-meta">
              <span v-if="device.device_model">{{ device.device_model }}</span>
              <span v-if="device.os_version">{{ device.os_version }}</span>
              <span v-if="device.last_seen_at" class="meta-time">
                <Clock :size="12" />
                {{ formatTime(device.last_seen_at) }}
              </span>
            </div>
          </div>

          <button class="btn-icon danger" @click="revokeDevice(device.id)" :title="t('device.revoke')">
            <Trash2 :size="14" />
          </button>
        </div>
      </div>
    </div>
  </SettingsPageLayout>
</template>

<style scoped>
.btn-action {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 14px;
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: transparent;
  color: var(--color-text-secondary);
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-action:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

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
  box-shadow: var(--sketch-shadow-lg);
}

.stat-icon {
  width: 40px;
  height: 40px;
  border-radius: var(--sketch-radius-sm);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.stat-icon.online {
  background: var(--color-success-bg);
  color: var(--color-success);
}

.stat-icon.total {
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.stat-content {
  display: flex;
  flex-direction: column;
}

.stat-value {
  font-size: 20px;
  font-weight: 700;
  font-family: var(--font-handwrite);
}

.stat-label {
  font-size: 11px;
  color: var(--color-text-secondary);
}

.device-list {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
  overflow: hidden;
}

.list-loading,
.list-empty {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 32px;
  color: var(--color-text-secondary);
  font-size: 13px;
}

.spinning {
  animation: spin 1s linear infinite;
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

.list-items {
  display: flex;
  flex-direction: column;
}

.list-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px 16px;
  border-bottom: 1px solid var(--color-border);
  transition: background var(--duration-fast);
}

.list-item:last-child {
  border-bottom: none;
}

.list-item:hover {
  background: var(--color-bg);
}

.item-icon {
  width: 40px;
  height: 40px;
  border-radius: var(--sketch-radius-sm);
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  background: var(--color-bg-secondary);
  color: var(--color-text-secondary);
}

.item-icon.web {
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.item-icon.ios {
  background: var(--color-info-bg, var(--color-primary-bg));
  color: var(--color-info, var(--color-primary));
}

.item-icon.android {
  background: var(--color-success-bg);
  color: var(--color-success);
}

.item-info {
  flex: 1;
  min-width: 0;
}

.item-header {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 4px;
}

.item-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.item-badge {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 10px;
  font-weight: 600;
  padding: 2px 8px;
  border-radius: var(--radius-full);
  background: var(--color-bg-secondary);
  color: var(--color-text-secondary);
}

.item-badge.online {
  background: var(--color-success-bg);
  color: var(--color-success);
}

.item-meta {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
  font-size: 12px;
  color: var(--color-text-secondary);
}

.meta-time {
  display: flex;
  align-items: center;
  gap: 4px;
}

.btn-icon {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: none;
  background: transparent;
  color: var(--color-text-secondary);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
  flex-shrink: 0;
}

.btn-icon.danger:hover {
  background: var(--color-error-bg);
  color: var(--color-error);
}

@media (max-width: 768px) {
  .stats-row {
    grid-template-columns: 1fr;
  }

  .list-item {
    flex-wrap: wrap;
  }

  .item-header {
    width: 100%;
  }
}
</style>
