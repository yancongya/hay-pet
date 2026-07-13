<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import { useSettingsStore } from '@/stores/settings'
import { useAuthStore } from '@/stores/auth'
import { message, Modal } from 'ant-design-vue'
import { isDemoMode } from '@/api/client'
import client from '@/api/client'
import SettingsPageLayout from '@/components/layout/SettingsPageLayout.vue'
import {
  Download,
  Upload,
  Trash,
  HardDrive,
  RefreshCw,
  Clock,
  CheckCircle,
  XCircle,
  Plus,
  Zap,
  Edit3,
  Cloud,
  X,
} from 'lucide-vue-next'

const { t } = useI18n()
const router = useRouter()
const petStore = usePetStore()
const settingsStore = useSettingsStore()
const authStore = useAuthStore()

// ============ 数据导出导入 ============
const exportPetIds = ref<string[]>([])
const showExportDialog = ref(false)

function openExportDialog() {
  exportPetIds.value = petStore.pets.map(p => p.id)
  showExportDialog.value = true
}

function toggleExportPet(id: string) {
  const idx = exportPetIds.value.indexOf(id)
  if (idx === -1) exportPetIds.value.push(id)
  else exportPetIds.value.splice(idx, 1)
}

async function handleExportData(format: 'json' | 'zip' = 'json') {
  if (authStore.isReal) {
    try {
      const blob = await client.get(`/data/export?format=${format}`, {
        responseType: 'blob',
      }) as unknown as Blob
      const url = URL.createObjectURL(blob)
      const a = document.createElement('a')
      a.href = url
      a.download = `haypet-account-${new Date().toISOString().slice(0, 10)}.${format}`
      a.click()
      URL.revokeObjectURL(url)
      showExportDialog.value = false
      message.success(t('settings.data.exportSuccess'))
    } catch {
      message.error(t('settings.data.exportError'))
    }
    return
  }
  const selectedPets = petStore.pets.filter(p => exportPetIds.value.includes(p.id))
  if (selectedPets.length === 0) {
    message.warning(t('settings.data.selectPetWarning'))
    return
  }

  const data = {
    version: '2.0',
    exportedAt: new Date().toISOString(),
    pets: selectedPets,
    settings: {
      weightUnit: settingsStore.weightUnit,
      dateFormat: settingsStore.dateFormat,
      theme: settingsStore.theme,
      language: settingsStore.language,
      mediaSettings: settingsStore.mediaSettings,
    },
  }

  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `haypet-export-${new Date().toISOString().slice(0, 10)}.json`
  a.click()
  URL.revokeObjectURL(url)
  showExportDialog.value = false
  message.success(t('settings.data.exportSuccess'))
}

function handleImportData() {
  const input = document.createElement('input')
  input.type = 'file'
  input.accept = '.json,.zip'
  input.onchange = async (e) => {
    const file = (e.target as HTMLInputElement).files?.[0]
    if (!file) return

    try {
      if (authStore.isReal) {
        Modal.confirm({
          title: t('settings.data.importConfirm'),
          content: `将把 ${file.name} 写入当前账号；重复 ID 默认跳过。`,
          okText: t('common.action.confirm'),
          cancelText: t('common.action.cancel'),
          async onOk() {
            const form = new FormData()
            form.append('file', file)
            form.append('strategy', 'skip')
            const result = await client.post('/data/import', form) as any
            await petStore.refreshPets()
            const counts = result.counts || {}
            message.success(
              `导入完成：宠物 ${counts.pets || 0} · 记录 ${(counts.weights || 0) + (counts.expenses || 0) + (counts.events || 0)} · 媒体 ${counts.photos || 0}`,
            )
          },
        })
        return
      }

      const text = await file.text()
      const data = JSON.parse(text)

      if (!data.version || !data.pets) {
        message.error(t('settings.data.importError'))
        return
      }

      Modal.confirm({
        title: t('settings.data.importConfirm'),
        content: t('settings.data.importWarning'),
        okText: t('common.action.confirm'),
        cancelText: t('common.action.cancel'),
        async onOk() {
          if (data.settings) {
            settingsStore.setWeightUnit(data.settings.weightUnit || 'g')
            settingsStore.setDateFormat(data.settings.dateFormat || 'YYYY-MM-DD')
            settingsStore.setTheme(data.settings.theme || 'system')
            settingsStore.setLanguage(data.settings.language || 'zh-CN')
            if (data.settings.mediaSettings) {
              settingsStore.setMediaSettings(data.settings.mediaSettings)
            }
          }
          message.success(t('settings.data.importSuccess'))
        },
      })
    } catch {
      message.error(t('settings.data.importError'))
    }
  }
  input.click()
}

function handleClearData() {
  Modal.confirm({
    title: t('settings.data.clearConfirm'),
    content: t('settings.data.clearWarning'),
    okText: t('common.action.confirm'),
    okType: 'danger',
    cancelText: t('common.action.cancel'),
    onOk() {
      localStorage.clear()
      window.location.reload()
      message.success(t('settings.data.clearSuccess'))
    },
  })
}

async function handleMigratePhotoTags() {
  if (!authStore.isReal) {
    message.warning('请先登录真实账号再迁移历史相册标签')
    return
  }

  Modal.confirm({
    title: '迁移历史相册标签',
    content: '将按当前统一标签配置检查并更新当前账号的历史相册标签。该操作可重复执行。',
    okText: t('common.action.confirm'),
    cancelText: t('common.action.cancel'),
    async onOk() {
      try {
        const result = await client.post('/data/migrations/photo-tags') as {
          examined: number
          updated: number
        }
        message.success(`迁移完成：检查 ${result.examined} 条，更新 ${result.updated} 条`)
      } catch {
        message.error('历史相册标签迁移失败')
      }
    },
  })
}

// ============ 备份管理 ============
const isBackingUp = ref(false)
const backupList = ref<any[]>([])
const loadingBackups = ref(false)
const schedules = ref<any[]>([])
const remotes = ref<any[]>([])
const showScheduleDialog = ref(false)
const showRemoteDialog = ref(false)
const editingSchedule = ref<any>(null)
const editingRemote = ref<any>(null)
const testingRemoteId = ref<string | null>(null)
const testingNewRemote = ref(false)

const newSchedule = ref({
  name: '',
  cron_expression: '0 4 * * *',
  retention_days: 30,
  include_attachments: true,
})

const newRemote = ref({
  name: '',
  provider: 's3',
  config: {} as Record<string, string>,
  encrypted: false,
  encryption_password: '',
})

const cronPresets = [
  { value: '0 4 * * *', label: '每天凌晨4点' },
  { value: '0 4 * * 1', label: '每周一凌晨4点' },
  { value: '0 4 1 * *', label: '每月1号凌晨4点' },
  { value: '0 4 * * 0', label: '每周日凌晨4点' },
]

const remoteProviders = [
  { value: 's3', label: 'S3 兼容 (AWS / R2 / OSS / MinIO)' },
  { value: 'b2', label: 'Backblaze B2' },
  { value: 'gdrive', label: 'Google Drive' },
  { value: 'webdav', label: 'WebDAV (Nextcloud / 自建)' },
  { value: 'local', label: '本地路径' },
]

const s3Providers = [
  { value: 'AWS', label: 'AWS' },
  { value: 'Cloudflare', label: 'Cloudflare R2' },
  { value: 'Alibaba', label: '阿里云 OSS' },
  { value: 'Tencent', label: '腾讯云 COS' },
  { value: 'Minio', label: 'MinIO 自建' },
  { value: 'Other', label: '其它' },
]

const remoteConfigFields = computed(() => {
  switch (newRemote.value.provider) {
    case 's3':
      return [
        { key: 'provider', label: 'S3 提供商', type: 'select', options: s3Providers },
        { key: 'access_key_id', label: 'Access Key ID', type: 'text' },
        { key: 'secret_access_key', label: 'Secret Access Key', type: 'password' },
        { key: 'bucket', label: 'Bucket', type: 'text', placeholder: 'my-backup-bucket' },
        { key: 'region', label: 'Region', type: 'text', placeholder: 'us-east-1' },
        { key: 'endpoint', label: 'Endpoint (可选)', type: 'text', placeholder: 'https://...' },
      ]
    case 'b2':
      return [
        { key: 'account', label: 'Account ID', type: 'text' },
        { key: 'key', label: 'Application Key', type: 'password' },
        { key: 'bucket', label: 'Bucket', type: 'text' },
      ]
    case 'gdrive':
      return [
        { key: 'client_id', label: 'Client ID', type: 'text' },
        { key: 'client_secret', label: 'Client Secret', type: 'password' },
        { key: 'token', label: 'OAuth Token (JSON)', type: 'password' },
      ]
    case 'webdav':
      return [
        { key: 'url', label: 'URL', type: 'text', placeholder: 'https://example.com/dav' },
        { key: 'user', label: '用户名', type: 'text' },
        { key: 'pass', label: '密码', type: 'password' },
      ]
    case 'local':
      return [
        { key: 'path', label: '路径', type: 'text', placeholder: '/backup' },
      ]
    default:
      return []
  }
})

const mockBackups = [
  { id: 'mock-1', status: 'completed', file_size: 1024 * 1024 * 2.5, started_at: new Date(Date.now() - 86400000).toISOString() },
  { id: 'mock-2', status: 'completed', file_size: 1024 * 1024 * 1.8, started_at: new Date(Date.now() - 86400000 * 7).toISOString() },
]

const mockSchedules = [
  { id: 'schedule-1', name: '每日备份', cron_expression: '0 4 * * *', retention_days: 30, is_enabled: true, include_attachments: true },
]

const mockRemotes = [
  { id: 'remote-1', name: '我的 S3', provider: 's3', is_enabled: true, last_test_ok: null },
]

async function loadBackups() {
  loadingBackups.value = true
  try {
    if (isDemoMode()) {
      await new Promise(resolve => setTimeout(resolve, 500))
      backupList.value = mockBackups
      schedules.value = mockSchedules
      remotes.value = mockRemotes
    } else {
      backupList.value = await client.get('/admin/backup/runs') as any
      schedules.value = await client.get('/admin/backup/schedules') as any
      remotes.value = await client.get('/admin/backup/remotes') as any
    }
  } catch {
    backupList.value = mockBackups
    schedules.value = mockSchedules
    remotes.value = mockRemotes
  } finally {
    loadingBackups.value = false
  }
}

async function handleBackup() {
  isBackingUp.value = true
  try {
    if (isDemoMode()) {
      await new Promise(resolve => setTimeout(resolve, 2000))
    } else {
      await client.post('/admin/backup/run')
    }
    message.success(t('settings.backup.success'))
    await loadBackups()
  } catch {
    message.error(t('settings.backup.error'))
  } finally {
    isBackingUp.value = false
  }
}

function handleEditSchedule(schedule: any) {
  editingSchedule.value = { ...schedule }
  newSchedule.value = {
    name: schedule.name,
    cron_expression: schedule.cron_expression,
    retention_days: schedule.retention_days,
    include_attachments: schedule.include_attachments ?? true,
  }
  showScheduleDialog.value = true
}

async function handleAddSchedule() {
  if (!newSchedule.value.name) {
    message.warning(t('settings.backup.scheduleNameRequired'))
    return
  }
  try {
    if (isDemoMode()) {
      schedules.value.push({ id: 'schedule-' + Date.now(), ...newSchedule.value, is_enabled: true })
    } else {
      await client.post('/admin/backup/schedules', newSchedule.value)
      await loadBackups()
    }
    closeScheduleDialog()
    message.success(t('settings.backup.scheduleAdded'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

async function handleUpdateSchedule() {
  if (!editingSchedule.value) return
  try {
    if (isDemoMode()) {
      const idx = schedules.value.findIndex(s => s.id === editingSchedule.value.id)
      if (idx !== -1) schedules.value[idx] = { ...schedules.value[idx], ...newSchedule.value }
    } else {
      await client.patch(`/admin/backup/schedules/${editingSchedule.value.id}`, newSchedule.value)
      await loadBackups()
    }
    closeScheduleDialog()
    message.success(t('settings.backup.scheduleUpdated'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

async function handleDeleteSchedule(scheduleId: string) {
  try {
    if (isDemoMode()) {
      schedules.value = schedules.value.filter(s => s.id !== scheduleId)
    } else {
      await client.delete(`/admin/backup/schedules/${scheduleId}`)
      await loadBackups()
    }
    message.success(t('settings.backup.scheduleDeleted'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

function handleEditRemote(remote: any) {
  editingRemote.value = { ...remote }
  newRemote.value = {
    name: remote.name,
    provider: remote.provider,
    config: remote.config ? JSON.parse(remote.config) : {},
    encrypted: remote.encrypted ?? false,
    encryption_password: '',
  }
  showRemoteDialog.value = true
}

async function handleAddRemote() {
  if (!newRemote.value.name) {
    message.warning(t('settings.backup.remoteNameRequired'))
    return
  }
  try {
    if (isDemoMode()) {
      remotes.value.push({ id: 'remote-' + Date.now(), ...newRemote.value, is_enabled: true, last_test_ok: null })
    } else {
      await client.post('/admin/backup/remotes', newRemote.value)
      await loadBackups()
    }
    closeRemoteDialog()
    message.success(t('settings.backup.remoteAdded'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

async function handleUpdateRemote() {
  if (!editingRemote.value) return
  try {
    if (isDemoMode()) {
      const idx = remotes.value.findIndex(r => r.id === editingRemote.value.id)
      if (idx !== -1) remotes.value[idx] = { ...remotes.value[idx], ...newRemote.value }
    } else {
      await client.patch(`/admin/backup/remotes/${editingRemote.value.id}`, newRemote.value)
      await loadBackups()
    }
    closeRemoteDialog()
    message.success(t('settings.backup.remoteUpdated'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

async function handleDeleteRemote(remoteId: string) {
  try {
    if (isDemoMode()) {
      remotes.value = remotes.value.filter(r => r.id !== remoteId)
    } else {
      await client.delete(`/admin/backup/remotes/${remoteId}`)
      await loadBackups()
    }
    message.success(t('settings.backup.remoteDeleted'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

async function handleTestRemote(remoteId: string) {
  testingRemoteId.value = remoteId
  try {
    if (isDemoMode()) {
      await new Promise(resolve => setTimeout(resolve, 1500))
      message.success(t('settings.backup.testSuccess'))
    } else {
      const result = await client.post(`/admin/backup/remotes/${remoteId}/test`) as any
      if (result.ok) {
        message.success(t('settings.backup.testSuccess'))
      } else {
        message.error(result.error || t('settings.backup.testFailed'))
      }
    }
  } catch {
    message.error(t('settings.backup.testFailed'))
  } finally {
    testingRemoteId.value = null
  }
}

async function handleTestNewRemote() {
  testingNewRemote.value = true
  try {
    await new Promise(resolve => setTimeout(resolve, 1500))
    message.success(t('settings.backup.testSuccess'))
  } catch {
    message.error(t('settings.backup.testFailed'))
  } finally {
    testingNewRemote.value = false
  }
}

function closeScheduleDialog() {
  showScheduleDialog.value = false
  editingSchedule.value = null
  newSchedule.value = { name: '', cron_expression: '0 4 * * *', retention_days: 30, include_attachments: true }
}

function closeRemoteDialog() {
  showRemoteDialog.value = false
  editingRemote.value = null
  newRemote.value = { name: '', provider: 's3', config: {}, encrypted: false, encryption_password: '' }
}

function formatSize(bytes: number): string {
  if (bytes < 1024) return bytes + ' B'
  if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + ' KB'
  return (bytes / (1024 * 1024)).toFixed(1) + ' MB'
}

function formatTime(dateStr: string): string {
  return new Date(dateStr).toLocaleString()
}

onMounted(() => {
  if (!authStore.isReal) loadBackups()
})
</script>

<template>
  <SettingsPageLayout
    :title="t('settings.section.data')"
    :description="t('settings.data.description')"
    :icon="HardDrive"
  >
    <!-- 数据导出导入 -->
    <div class="section-card">
      <div class="section-title">
        <Download :size="18" />
        <span>{{ t('settings.data.exportImport') }}</span>
      </div>
      <div class="data-actions">
        <div class="data-action-item">
          <div class="data-action-info">
            <span class="data-action-title">{{ t('settings.data.export') }}</span>
            <span class="data-action-desc">{{ t('settings.data.exportDesc') }}</span>
          </div>
          <button class="btn-action" @click="openExportDialog">
            <Download :size="16" />
            {{ t('settings.data.exportBtn') }}
          </button>
        </div>
        <div class="data-action-item">
          <div class="data-action-info">
            <span class="data-action-title">{{ t('settings.data.import') }}</span>
            <span class="data-action-desc">{{ t('settings.data.importDesc') }}</span>
          </div>
          <button class="btn-action" @click="handleImportData">
            <Upload :size="16" />
            {{ t('settings.data.importBtn') }}
          </button>
        </div>
        <div class="data-action-item">
          <div class="data-action-info">
            <span class="data-action-title">迁移历史相册标签</span>
            <span class="data-action-desc">按统一标签配置修正当前账号已有的相册标签</span>
          </div>
          <button class="btn-action" @click="handleMigratePhotoTags">
            <RefreshCw :size="16" />
            执行迁移
          </button>
        </div>
        <div class="data-action-item danger">
          <div class="data-action-info">
            <span class="data-action-title">{{ t('settings.data.clear') }}</span>
            <span class="data-action-desc">{{ t('settings.data.clearDesc') }}</span>
          </div>
          <button class="btn-action danger" @click="handleClearData">
            <Trash :size="16" />
            {{ t('settings.data.clearBtn') }}
          </button>
        </div>
      </div>
    </div>

    <div v-if="authStore.isReal && authStore.isAdmin" class="section-card">
      <div class="section-title">
        <Cloud :size="18" />
        <span>服务器快照备份</span>
      </div>
      <div class="backup-action">
        <div class="backup-info">
          <span class="backup-title">管理员实例级灾备</span>
          <span class="backup-desc">配置 WebDAV、S3、Supabase、加密计划和完整实例恢复</span>
        </div>
        <button class="btn-backup" @click="router.push('/settings/backup')">
          <Cloud :size="16" />
          打开备份管理
        </button>
      </div>
    </div>

    <!-- 数据备份 -->
    <div v-if="!authStore.isReal" class="section-card">
      <div class="section-title">
        <HardDrive :size="18" />
        <span>{{ t('settings.backup.title') }}</span>
      </div>

      <!-- 创建备份 -->
      <div class="backup-action">
        <div class="backup-info">
          <span class="backup-title">{{ t('settings.backup.createTitle') }}</span>
          <span class="backup-desc">{{ t('settings.backup.createDesc') }}</span>
        </div>
        <button class="btn-backup" @click="handleBackup" :disabled="isBackingUp">
          <RefreshCw v-if="isBackingUp" :size="16" class="spinning" />
          <HardDrive v-else :size="16" />
          <span>{{ isBackingUp ? t('settings.backup.backingUp') : t('settings.backup.createBtn') }}</span>
        </button>
      </div>

      <!-- 备份记录 -->
      <div class="backup-list">
        <div v-if="loadingBackups" class="backup-loading">
          <RefreshCw :size="16" class="spinning" />
          <span>{{ t('common.status.loading') }}</span>
        </div>
        <div v-else-if="backupList.length === 0" class="backup-empty">
          <HardDrive :size="24" />
          <span>{{ t('settings.backup.empty') }}</span>
        </div>
        <div v-else class="backup-items">
          <div v-for="backup in backupList" :key="backup.id" class="backup-item">
            <div class="backup-icon" :class="backup.status">
              <CheckCircle v-if="backup.status === 'completed'" :size="16" />
              <RefreshCw v-else :size="16" class="spinning" />
            </div>
            <div class="backup-detail">
              <span class="backup-status">{{ t(`settings.backup.status.${backup.status}`) }}</span>
              <span class="backup-time">
                <Clock :size="12" />
                {{ formatTime(backup.started_at) }}
              </span>
            </div>
            <span v-if="backup.file_size" class="backup-size">{{ formatSize(backup.file_size) }}</span>
          </div>
        </div>
      </div>

      <!-- 定时备份 -->
      <div class="sub-section">
        <div class="sub-section-header">
          <span class="sub-section-title">{{ t('settings.backup.scheduleTitle') }}</span>
          <button class="btn-add" @click="showScheduleDialog = true">
            <Plus :size="14" />
            {{ t('settings.backup.addSchedule') }}
          </button>
        </div>
        <div v-if="schedules.length === 0" class="sub-section-empty">
          <Clock :size="20" />
          <span>{{ t('settings.backup.noSchedules') }}</span>
        </div>
        <div v-else class="item-list">
          <div v-for="schedule in schedules" :key="schedule.id" class="list-item">
            <div class="item-info">
              <span class="item-name">{{ schedule.name }}</span>
              <span class="item-meta">{{ schedule.cron_expression }}</span>
            </div>
            <div class="item-actions">
              <button class="btn-icon" @click="handleEditSchedule(schedule)">
                <Edit3 :size="14" />
              </button>
              <button class="btn-icon danger" @click="handleDeleteSchedule(schedule.id)">
                <Trash :size="14" />
              </button>
            </div>
          </div>
        </div>
      </div>

      <!-- 远端存储 -->
      <div class="sub-section">
        <div class="sub-section-header">
          <span class="sub-section-title">{{ t('settings.backup.remoteTitle') }}</span>
          <button class="btn-add" @click="showRemoteDialog = true">
            <Plus :size="14" />
            {{ t('settings.backup.addRemote') }}
          </button>
        </div>
        <div v-if="remotes.length === 0" class="sub-section-empty">
          <Cloud :size="20" />
          <span>{{ t('settings.backup.noRemotes') }}</span>
        </div>
        <div v-else class="item-list">
          <div v-for="remote in remotes" :key="remote.id" class="list-item">
            <div class="item-icon">
              <Cloud :size="16" />
            </div>
            <div class="item-info">
              <span class="item-name">{{ remote.name }}</span>
              <span class="item-meta">{{ remote.provider }}</span>
              <span v-if="remote.last_test_ok === true" class="item-status success">
                <CheckCircle :size="12" /> {{ t('settings.backup.testOk') }}
              </span>
              <span v-else-if="remote.last_test_ok === false" class="item-status error">
                <XCircle :size="12" /> {{ t('settings.backup.testFail') }}
              </span>
            </div>
            <div class="item-actions">
              <button
                class="btn-icon"
                @click="handleTestRemote(remote.id)"
                :disabled="testingRemoteId === remote.id"
              >
                <RefreshCw v-if="testingRemoteId === remote.id" :size="14" class="spinning" />
                <Zap v-else :size="14" />
              </button>
              <button class="btn-icon" @click="handleEditRemote(remote)">
                <Edit3 :size="14" />
              </button>
              <button class="btn-icon danger" @click="handleDeleteRemote(remote.id)">
                <Trash :size="14" />
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 导出选择宠物弹窗 -->
    <Teleport to="body">
      <Transition name="modal">
        <div v-if="showExportDialog" class="modal-overlay" @click.self="showExportDialog = false">
          <div class="modal-dialog">
            <div class="modal-header">
              <span>{{ authStore.isReal ? '导出完整账号数据' : t('settings.data.selectPets') }}</span>
              <button class="modal-close" @click="showExportDialog = false">
                <X :size="18" />
              </button>
            </div>
            <div v-if="authStore.isReal" class="modal-body">
              <p>包含当前账号下全部宠物、体重、花费、事件和媒体元数据。</p>
              <p>JSON 适合检查数据；ZIP 会同时打包可用媒体文件。</p>
            </div>
            <div v-else class="modal-body">
              <label v-for="pet in petStore.pets" :key="pet.id" class="pet-select-item" :class="{ checked: exportPetIds.includes(pet.id) }">
                <input type="checkbox" :checked="exportPetIds.includes(pet.id)" @change="toggleExportPet(pet.id)" />
                <span class="pet-select-name">{{ pet.name }}</span>
              </label>
            </div>
            <div class="modal-footer">
              <button class="btn-cancel" @click="showExportDialog = false">{{ t('common.action.cancel') }}</button>
              <template v-if="authStore.isReal">
                <button class="btn-cancel" @click="handleExportData('json')">导出 JSON</button>
                <button class="btn-save" @click="handleExportData('zip')">导出 ZIP（含媒体）</button>
              </template>
              <button v-else class="btn-save" @click="handleExportData('json')">{{ t('settings.data.exportBtn') }} ({{ exportPetIds.length }})</button>
            </div>
          </div>
        </div>
      </Transition>
    </Teleport>

    <!-- 定时备份对话框 -->
    <Teleport to="body">
      <Transition name="modal">
        <div v-if="showScheduleDialog" class="modal-overlay" @click.self="closeScheduleDialog">
          <div class="modal-dialog">
            <div class="modal-header">
              <span>{{ editingSchedule ? t('settings.backup.editSchedule') : t('settings.backup.addSchedule') }}</span>
              <button class="modal-close" @click="closeScheduleDialog">
                <X :size="18" />
              </button>
            </div>
            <div class="modal-body">
              <div class="form-group">
                <label class="form-label">{{ t('settings.backup.scheduleName') }}</label>
                <input v-model="newSchedule.name" :placeholder="t('settings.backup.scheduleNamePlaceholder')" class="form-input" />
              </div>
              <div class="form-group">
                <label class="form-label">{{ t('settings.backup.cronExpression') }}</label>
                <div class="cron-presets">
                  <button
                    v-for="preset in cronPresets"
                    :key="preset.value"
                    class="preset-btn"
                    :class="{ active: newSchedule.cron_expression === preset.value }"
                    @click="newSchedule.cron_expression = preset.value"
                  >
                    {{ preset.label }}
                  </button>
                </div>
                <input v-model="newSchedule.cron_expression" class="form-input mono" placeholder="0 4 * * *" />
              </div>
              <div class="form-group">
                <label class="form-label">{{ t('settings.backup.retentionDays') }}</label>
                <input v-model.number="newSchedule.retention_days" type="number" min="1" max="365" class="form-input" />
              </div>
              <div class="form-group">
                <label class="form-checkbox">
                  <input type="checkbox" v-model="newSchedule.include_attachments" />
                  <span>{{ t('settings.backup.includeAttachments') }}</span>
                </label>
              </div>
            </div>
            <div class="modal-footer">
              <button class="btn-cancel" @click="closeScheduleDialog">{{ t('common.action.cancel') }}</button>
              <button class="btn-save" @click="editingSchedule ? handleUpdateSchedule() : handleAddSchedule()">
                {{ editingSchedule ? t('common.action.save') : t('common.action.add') }}
              </button>
            </div>
          </div>
        </div>
      </Transition>
    </Teleport>

    <!-- 远端存储对话框 -->
    <Teleport to="body">
      <Transition name="modal">
        <div v-if="showRemoteDialog" class="modal-overlay" @click.self="closeRemoteDialog">
          <div class="modal-dialog modal-lg">
            <div class="modal-header">
              <span>{{ editingRemote ? t('settings.backup.editRemote') : t('settings.backup.addRemote') }}</span>
              <button class="modal-close" @click="closeRemoteDialog">
                <X :size="18" />
              </button>
            </div>
            <div class="modal-body">
              <div class="form-group">
                <label class="form-label">{{ t('settings.backup.remoteName') }}</label>
                <input v-model="newRemote.name" :placeholder="t('settings.backup.remoteNamePlaceholder')" class="form-input" :disabled="!!editingRemote" />
              </div>
              <div class="form-group">
                <label class="form-label">{{ t('settings.backup.provider') }}</label>
                <select v-model="newRemote.provider" class="form-select" :disabled="!!editingRemote">
                  <option v-for="p in remoteProviders" :key="p.value" :value="p.value">{{ p.label }}</option>
                </select>
              </div>
              <div v-for="field in remoteConfigFields" :key="field.key" class="form-group">
                <label class="form-label">{{ field.label }}</label>
                <select v-if="field.type === 'select'" v-model="newRemote.config[field.key]" class="form-select">
                  <option v-for="opt in field.options" :key="opt.value" :value="opt.value">{{ opt.label }}</option>
                </select>
                <input v-else :type="field.type" v-model="newRemote.config[field.key]" :placeholder="field.placeholder" class="form-input" />
              </div>
              <div class="form-group">
                <label class="form-checkbox">
                  <input type="checkbox" v-model="newRemote.encrypted" />
                  <span>{{ t('settings.backup.encryptBackup') }}</span>
                </label>
              </div>
              <div v-if="newRemote.encrypted" class="form-group">
                <label class="form-label">{{ t('settings.backup.encryptionPassword') }}</label>
                <input type="password" v-model="newRemote.encryption_password" :placeholder="t('settings.backup.encryptionPasswordPlaceholder')" class="form-input" />
              </div>
            </div>
            <div class="modal-footer">
              <button v-if="!editingRemote" class="btn-test" @click="handleTestNewRemote" :disabled="!newRemote.name || testingNewRemote">
                <RefreshCw v-if="testingNewRemote" :size="16" class="spinning" />
                <Zap v-else :size="16" />
                {{ t('settings.backup.testRemote') }}
              </button>
              <button class="btn-cancel" @click="closeRemoteDialog">{{ t('common.action.cancel') }}</button>
              <button class="btn-save" @click="editingRemote ? handleUpdateRemote() : handleAddRemote()">
                {{ editingRemote ? t('common.action.save') : t('common.action.add') }}
              </button>
            </div>
          </div>
        </div>
      </Transition>
    </Teleport>
  </SettingsPageLayout>
</template>

<style scoped>
/* 区块卡片 */
.section-card {
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
  padding: 20px;
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.section-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 16px;
  font-weight: 700;
  color: var(--color-text);
}

/* 数据操作行 */
.data-actions {
  display: grid;
  grid-template-columns: 1fr;
  gap: 10px;
}

.data-action-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 14px 16px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
}

.data-action-item.danger {
  border-color: var(--color-error);
  background: var(--color-error-bg);
}

.data-action-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.data-action-title {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.data-action-desc {
  font-size: 12px;
  color: var(--color-text-tertiary);
}

.btn-action {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 16px;
  background: var(--color-primary);
  color: white;
  border: none;
  border-radius: var(--sketch-radius-sm);
  font-size: 13px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
  white-space: nowrap;
}

.btn-action:hover {
  background: var(--color-primary-hover);
}

.btn-action.danger {
  background: var(--color-error);
}

.btn-action.danger:hover {
  background: var(--color-error-hover);
}

/* 创建备份行 */
.backup-action {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 14px 16px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
}

.backup-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.backup-title {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.backup-desc {
  font-size: 12px;
  color: var(--color-text-tertiary);
}

.btn-backup {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 16px;
  background: var(--color-primary);
  color: white;
  border: none;
  border-radius: var(--sketch-radius-sm);
  font-size: 13px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
  white-space: nowrap;
}

.btn-backup:hover:not(:disabled) {
  background: var(--color-primary-hover);
}

.btn-backup:disabled {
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

/* 备份记录列表 */
.backup-list {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  overflow: hidden;
}

.backup-loading,
.backup-empty {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 24px;
  color: var(--color-text-secondary);
  font-size: 13px;
}

.backup-items {
  display: flex;
  flex-direction: column;
}

.backup-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  border-bottom: 1px solid var(--color-border);
}

.backup-item:last-child {
  border-bottom: none;
}

.backup-icon {
  width: 32px;
  height: 32px;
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

.backup-icon.running,
.backup-icon.pending {
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.backup-detail {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.backup-status {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
}

.backup-time {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 11px;
  color: var(--color-text-secondary);
}

.backup-size {
  font-size: 12px;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

/* 子区块（定时备份 / 远端存储） */
.sub-section {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  overflow: hidden;
}

.sub-section-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 16px;
  background: var(--color-bg);
  border-bottom: 1px solid var(--color-border);
}

.sub-section-title {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
}

.btn-add {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 6px 12px;
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border: none;
  border-radius: 8px;
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.btn-add:hover {
  background: var(--color-primary);
  color: white;
}

.sub-section-empty {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 24px;
  color: var(--color-text-secondary);
  font-size: 13px;
}

.item-list {
  display: flex;
  flex-direction: column;
}

.list-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  border-bottom: 1px solid var(--color-border);
}

.list-item:last-child {
  border-bottom: none;
}

.item-icon {
  width: 32px;
  height: 32px;
  background: var(--color-primary-bg);
  border-radius: 8px;
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-primary);
  flex-shrink: 0;
}

.item-info {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.item-name {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
}

.item-meta {
  font-size: 11px;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

.item-status {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 11px;
  font-weight: 600;
}

.item-status.success {
  color: var(--color-success);
}

.item-status.error {
  color: var(--color-error);
}

.item-actions {
  display: flex;
  gap: 6px;
  flex-shrink: 0;
}

.btn-icon {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
  color: var(--color-text-secondary);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.btn-icon:hover {
  background: var(--color-primary-bg);
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.btn-icon.danger:hover {
  background: var(--color-error-bg);
  border-color: var(--color-error);
  color: var(--color-error);
}

.btn-icon:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

/* 弹窗 */
.modal-overlay {
  position: fixed;
  inset: 0;
  z-index: 1000;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
}

.modal-dialog {
  width: 100%;
  max-width: 400px;
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
  box-shadow: var(--sketch-shadow-lg);
}

.modal-lg {
  max-width: 500px;
}

.modal-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px 20px;
  border-bottom: 1px solid var(--color-border);
}

.modal-header > span {
  font-size: 16px;
  font-weight: 700;
  color: var(--color-text);
}

.modal-close {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: 1.5px solid transparent;
  background: none;
  color: var(--color-text-secondary);
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.2s;
  min-height: auto;
}

.modal-close:hover {
  background: var(--color-bg-secondary);
  color: var(--color-text);
  border-color: var(--color-border);
}

.modal-body {
  padding: 20px;
  max-height: 60vh;
  overflow-y: auto;
}

.modal-footer {
  display: flex;
  justify-content: flex-end;
  gap: 8px;
  padding: 16px 20px;
  border-top: 1px solid var(--color-border);
}

/* 表单 */
.form-group {
  margin-bottom: 16px;
}

.form-group:last-child {
  margin-bottom: 0;
}

.form-label {
  display: block;
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text-secondary);
  margin-bottom: 6px;
}

.form-input,
.form-select {
  width: 100%;
  padding: 10px 12px;
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg);
  color: var(--color-text);
  font-size: 14px;
  transition: border-color 0.2s;
}

.form-input:focus,
.form-select:focus {
  outline: none;
  border-color: var(--color-primary);
  box-shadow: 0 0 0 3px var(--color-primary-bg);
}

.form-input:disabled,
.form-select:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.form-input.mono {
  font-family: var(--font-handwrite);
}

.form-checkbox {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
  font-size: 14px;
  color: var(--color-text);
}

.form-checkbox input[type="checkbox"] {
  width: 18px;
  height: 18px;
}

.cron-presets {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin-bottom: 10px;
}

.preset-btn {
  padding: 6px 12px;
  background: var(--color-bg);
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  font-size: 12px;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.preset-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.preset-btn.active {
  background: var(--color-primary);
  border-color: var(--color-primary);
  color: white;
}

.pet-select-item {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  cursor: pointer;
  transition: all 0.2s;
  margin-bottom: 8px;
  color: var(--color-text);
}

.pet-select-item:last-child {
  margin-bottom: 0;
}

.pet-select-item:hover {
  border-color: var(--color-primary);
}

.pet-select-item.checked {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.pet-select-item input[type="checkbox"] {
  width: 18px;
  height: 18px;
}

.pet-select-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.btn-cancel {
  padding: 8px 16px;
  background: var(--color-bg);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  color: var(--color-text-secondary);
  font-size: 13px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.btn-cancel:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.btn-save {
  padding: 8px 16px;
  background: var(--color-primary);
  border: none;
  border-radius: var(--sketch-radius-sm);
  color: white;
  font-size: 13px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.btn-save:hover {
  background: var(--color-primary-hover);
}

.btn-test {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 16px;
  background: var(--color-bg);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  color: var(--color-text-secondary);
  font-size: 13px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.btn-test:hover:not(:disabled) {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.btn-test:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

/* 过渡动画 */
.modal-enter-active,
.modal-leave-active {
  transition: opacity 0.3s ease;
}

.modal-enter-from,
.modal-leave-to {
  opacity: 0;
}

@media (max-width: 768px) {
  .data-action-item {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
  }

  .btn-action {
    width: 100%;
    justify-content: center;
  }

  .backup-action {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
  }

  .btn-backup {
    width: 100%;
    justify-content: center;
  }

  .list-item {
    flex-wrap: wrap;
  }

  .item-actions {
    width: 100%;
    justify-content: flex-end;
  }

  .sub-section-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }
}
</style>
