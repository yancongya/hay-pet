<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import {
  ArrowLeft,
  Download,
  Upload,
  RefreshCw,
  CheckCircle,
  AlertCircle,
  Clock,
  HardDrive,
} from 'lucide-vue-next'
import { message } from 'ant-design-vue'
import client from '@/api/client'
import { isDemoMode } from '@/api/client'

const { t } = useI18n()
const router = useRouter()

interface BackupRun {
  id: string
  status: 'pending' | 'running' | 'completed' | 'failed'
  file_size: number
  error_message?: string
  started_at: string
  completed_at?: string
}

const backups = ref<BackupRun[]>([])
const loading = ref(false)
const isBackingUp = ref(false)

// 模拟备份数据
const mockBackups: BackupRun[] = [
  {
    id: 'mock-1',
    status: 'completed',
    file_size: 1024 * 1024 * 2.5,
    started_at: new Date(Date.now() - 86400000).toISOString(),
    completed_at: new Date(Date.now() - 86400000 + 5000).toISOString(),
  },
  {
    id: 'mock-2',
    status: 'completed',
    file_size: 1024 * 1024 * 1.8,
    started_at: new Date(Date.now() - 86400000 * 7).toISOString(),
    completed_at: new Date(Date.now() - 86400000 * 7 + 5000).toISOString(),
  },
]

async function loadBackups() {
  loading.value = true
  try {
    if (isDemoMode()) {
      await new Promise(resolve => setTimeout(resolve, 500))
      backups.value = mockBackups
    } else {
      const data = await client.get('/admin/backup/runs') as any
      backups.value = data
    }
  } catch (error: any) {
    console.error('Failed to load backups:', error)
    backups.value = mockBackups
  } finally {
    loading.value = false
  }
}

async function handleBackup() {
  isBackingUp.value = true
  try {
    if (isDemoMode()) {
      await new Promise(resolve => setTimeout(resolve, 2000))
      message.success(t('backup.success'))
    } else {
      await client.post('/admin/backup/run')
      message.success(t('backup.success'))
    }
    await loadBackups()
  } catch (error: any) {
    message.error(t('backup.error'))
  } finally {
    isBackingUp.value = false
  }
}

function formatSize(bytes: number): string {
  if (bytes < 1024) return bytes + ' B'
  if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + ' KB'
  return (bytes / (1024 * 1024)).toFixed(1) + ' MB'
}

function formatTime(dateStr: string): string {
  return new Date(dateStr).toLocaleString()
}

onMounted(loadBackups)
</script>

<template>
  <div class="backup-page">
    <div class="page-header">
      <button class="back-btn" @click="router.back()">
        <ArrowLeft :size="20" />
      </button>
      <div class="header-content">
        <h1 class="page-title">{{ t('backup.title') }}</h1>
        <p class="page-subtitle">{{ t('backup.subtitle') }}</p>
      </div>
      <button
        class="backup-btn"
        @click="handleBackup"
        :disabled="isBackingUp"
      >
        <RefreshCw v-if="isBackingUp" :size="16" class="spinning" />
        <Download v-else :size="16" />
        <span>{{ isBackingUp ? t('backup.backing_up') : t('backup.create') }}</span>
      </button>
    </div>

    <!-- 备份列表 -->
    <div class="backup-list">
      <div v-if="loading" class="loading-state">
        <RefreshCw :size="24" class="spinning" />
        <span>{{ t('common.status.loading') }}</span>
      </div>

      <div v-else-if="backups.length === 0" class="empty-state">
        <HardDrive :size="48" />
        <p>{{ t('backup.empty') }}</p>
      </div>

      <div v-else class="backup-items">
        <div v-for="backup in backups" :key="backup.id" class="backup-item">
          <div class="backup-icon" :class="backup.status">
            <CheckCircle v-if="backup.status === 'completed'" :size="20" />
            <AlertCircle v-else-if="backup.status === 'failed'" :size="20" />
            <RefreshCw v-else :size="20" class="spinning" />
          </div>
          <div class="backup-info">
            <div class="backup-status">
              {{ t(`backup.status.${backup.status}`) }}
            </div>
            <div class="backup-meta">
              <span class="backup-time">
                <Clock :size="12" />
                {{ formatTime(backup.started_at) }}
              </span>
              <span v-if="backup.file_size" class="backup-size">
                {{ formatSize(backup.file_size) }}
              </span>
            </div>
            <div v-if="backup.error_message" class="backup-error">
              {{ backup.error_message }}
            </div>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.backup-page {
  display: flex;
  flex-direction: column;
  gap: 24px;
  padding: 24px;
  max-width: 800px;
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
}

.page-subtitle {
  font-size: 13px;
  color: var(--color-text-secondary);
  margin: 4px 0 0 0;
}

.backup-btn {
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

.backup-btn:hover:not(:disabled) {
  background: var(--color-primary-hover);
}

.backup-btn:disabled {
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

/* 备份列表 */
.backup-list {
  background: var(--color-bg-elevated);
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius);
  overflow: hidden;
}

.loading-state,
.empty-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 12px;
  padding: 48px;
  color: var(--color-text-secondary);
}

.backup-items {
  display: flex;
  flex-direction: column;
}

.backup-item {
  display: flex;
  align-items: flex-start;
  gap: 12px;
  padding: 16px;
  border-bottom: 1px solid var(--color-border);
}

.backup-item:last-child {
  border-bottom: none;
}

.backup-icon {
  width: 40px;
  height: 40px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.backup-icon.completed {
  background: var(--color-success-bg);
  color: var(--color-success);
}

.backup-icon.failed {
  background: var(--color-error-bg);
  color: var(--color-error);
}

.backup-icon.running,
.backup-icon.pending {
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.backup-info {
  flex: 1;
}

.backup-status {
  font-size: 14px;
  font-weight: 600;
}

.backup-meta {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-top: 4px;
  font-size: 12px;
  color: var(--color-text-secondary);
}

.backup-time {
  display: flex;
  align-items: center;
  gap: 4px;
}

.backup-error {
  margin-top: 8px;
  padding: 8px 12px;
  background: var(--color-error-bg);
  border-radius: 8px;
  font-size: 12px;
  color: var(--color-error);
}

@media (max-width: 768px) {
  .backup-page {
    padding: 16px;
  }

  .page-header {
    flex-wrap: wrap;
  }

  .backup-btn {
    width: 100%;
    justify-content: center;
  }
}
</style>
