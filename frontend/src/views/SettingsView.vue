<script setup lang="ts">
import bundledPetConfig from '@/config/pet-config.generated.json'
import { ref, computed, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { useSettingsStore, type WeightUnit, type ThemeMode, type Language, type MediaSettings } from '@/stores/settings'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import { useEventsStore } from '@/stores/events'
import { useRouter } from 'vue-router'
import { message, Modal } from 'ant-design-vue'
import {
  LogOut, Plus, Trash2, Mars, Venus, ChevronRight,
  Download, Upload, Trash, Bot,
  CheckCircle, XCircle, Edit3, Key, Monitor,
  Users, Lock, HardDrive, RefreshCw, Clock, Cloud,
  Zap, Database, History,
} from 'lucide-vue-next'
import PasswordChangeDialog from '@/components/account/PasswordChangeDialog.vue'
import PetAvatar from '@/components/common/PetAvatar.vue'
import client from '@/api/client'
import { isDemoMode } from '@/api/client'
import MediaDisplay from '@/components/common/MediaDisplay.vue'
import { usePetConfig } from '@/composables/usePetConfig'
import { formatCalendarDuration } from '@/utils/calendarDuration'

const { t } = useI18n()
const settingsStore = useSettingsStore()
const authStore = useAuthStore()
const petStore = usePetStore()
const eventsStore = useEventsStore()
const router = useRouter()
const petConfig = usePetConfig()

const showPasswordDialog = ref(false)
const showCreatePetDialog = ref(false)
const creatingPet = ref(false)
const createPetForm = ref({ name: '', type: 'parrot', avatar_url: '' })
const avatarPresets = computed<Array<Record<string, any>>>(() => petConfig.config.value?.avatar_presets ?? bundledPetConfig.avatar_presets)

// 记录设置变更事件
async function logSettingChange(field: string, oldValue: any, newValue: any) {
  if (oldValue === newValue || !petStore.activePetId) return
  try {
    await eventsStore.addRecord({
      date: new Date().toISOString().slice(0, 16),
      record_type: 'settings_change',
      description: t('settings.event.changedSetting', { field }),
      notes: `${field}: ${oldValue} → ${newValue}`,
      event_category: 'system',
    })
  } catch {
    // 静默失败，不影响设置操作
  }
}

async function saveSetting(field: string, oldValue: unknown, newValue: unknown, save: () => Promise<boolean>) {
  const scope = settingsStore.accountScope
  const petId = petStore.activePetId
  if (await save() && scope === settingsStore.accountScope && petId === petStore.activePetId) {
    void logSettingChange(field, oldValue, newValue)
  }
}

const weightUnitModel = computed({
  get: () => settingsStore.weightUnit,
  set: (value: WeightUnit) => { void saveSetting(t('settings.field.weightUnit'), settingsStore.weightUnit, value, () => settingsStore.setWeightUnit(value)) },
})
const dateFormatModel = computed({
  get: () => settingsStore.dateFormat,
  set: (value: string) => { void saveSetting(t('settings.field.dateFormat'), settingsStore.dateFormat, value, () => settingsStore.setDateFormat(value)) },
})
const themeModel = computed({
  get: () => settingsStore.theme,
  set: (value: ThemeMode) => { void settingsStore.setTheme(value) },
})
const languageModel = computed({
  get: () => settingsStore.language,
  set: (value: Language) => { void settingsStore.setLanguage(value) },
})
const mediaControls = [
  { key: 'maxAvatarSize', leaf: 'max_avatar_size', max: 10 },
  { key: 'maxCoverSize', leaf: 'max_cover_size', max: 10 },
  { key: 'maxRecordPhotoSize', leaf: 'max_record_photo_size', max: 10 },
  { key: 'maxAlbumSize', leaf: 'max_album_size', max: 10 },
  { key: 'maxVideoSize', leaf: 'max_video_size', max: 100 },
] as const
function saveMedia(key: keyof MediaSettings, value: unknown) {
  void saveSetting(t(`settings.media.${key}`), settingsStore.mediaSettings[key], value,
    () => settingsStore.setMediaSettings({ [key]: value }))
}

function getPetEmoji(type: string) {
  const emojis: Record<string, string> = { cat: '🐱', dog: '🐶', bird: '🐦', fish: '🐟', rabbit: '🐰', hamster: '🐹', other: '🐾' }
  return emojis[type] || '🐾'
}

function getAge(birthDate?: string) {
  return formatCalendarDuration(birthDate, {
    year: t('common.unit.years'), month: t('common.unit.months'),
    lessThanMonth: t('common.duration.lessThanMonth'),
  })
}

// 拖拽排序
const dragIndex = ref(-1)
const dragOverIndex = ref(-1)

function dragStart(index: number, event: DragEvent) {
  dragIndex.value = index
  if (event.dataTransfer) {
    event.dataTransfer.effectAllowed = 'move'
  }
}

function dragOver(index: number) {
  dragOverIndex.value = index
}

function dragDrop(index: number) {
  if (dragIndex.value >= 0 && dragIndex.value !== index) {
    petStore.reorderPets(dragIndex.value, index)
  }
  dragIndex.value = -1
  dragOverIndex.value = -1
}

function getPetTypeLabel(type: string): string {
  const key = `pet.type.${type}`
  const translated = t(key)
  return translated !== key ? translated : type
}

function getSpeciesLabel(type: string, species: string): string {
  if (!species) return ''
  if (type === 'parrot') {
    const camelKey = species.replace(/_([a-z])/g, (_: string, c: string) => c.toUpperCase())
    const key = `parrot.breed.${camelKey}`
    const translated = t(key)
    return translated !== key ? translated : species
  }
  return species
}

async function handleAddPet() {
  await petConfig.loadPetConfig()
  createPetForm.value = {
    name: '',
    type: petConfig.typeOptions.value[0]?.value || 'parrot',
    avatar_url: avatarPresets.value[0]?.asset || '',
  }
  showCreatePetDialog.value = true
}

async function submitCreatePet() {
  const name = createPetForm.value.name.trim()
  if (!name) {
    message.warning('请输入宠物名字')
    return
  }
  creatingPet.value = true
  const newPet = await petStore.addPet({
    name,
    type: createPetForm.value.type,
    species: '',
    gender: 'unknown',
    birth_date: '',
    notes: '',
    avatar_url: createPetForm.value.avatar_url,
  })
  creatingPet.value = false
  if (newPet) {
    showCreatePetDialog.value = false
    petStore.setActivePet(newPet.id)
    router.push('/profile')
    message.success(t('settings.success.completeProfile'))
  }
}

function handlePetClick(petId: string) {
  petStore.setActivePet(petId)
  router.push('/profile')
}

function handleDeletePet(pet: any, event: Event) {
  event.stopPropagation()
  Modal.confirm({
    title: t('common.modal.confirmDelete'),
    content: t('settings.modal.deletePetConfirm', { name: pet.name }),
    okText: t('common.action.delete'),
    okType: 'danger',
    cancelText: t('common.action.cancel'),
    async onOk() {
      await petStore.deletePet(pet.id)
      message.success(t('common.success.deleted'))
    },
  })
}

function handleLogout() {
  authStore.logout()
  message.success(t('settings.success.loggedOut'))
  router.push('/login')
}

// 备份管理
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

// 关闭对话框辅助函数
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

// 新增计划表单
const newSchedule = ref({
  name: '',
  cron_expression: '0 4 * * *',
  retention_days: 30,
  include_attachments: true,
})

// 新增远端表单
const newRemote = ref({
  name: '',
  provider: 's3',
  config: {} as Record<string, string>,
  encrypted: false,
  encryption_password: '',
})

// Cron 预设
const cronPresets = [
  { value: '0 4 * * *', label: '每天凌晨4点' },
  { value: '0 4 * * 1', label: '每周一凌晨4点' },
  { value: '0 4 1 * *', label: '每月1号凌晨4点' },
  { value: '0 4 * * 0', label: '每周日凌晨4点' },
]

// 远端提供商选项（对齐 BeeCount）
const remoteProviders = [
  { value: 's3', label: 'S3 兼容 (AWS / R2 / OSS / MinIO)' },
  { value: 'b2', label: 'Backblaze B2' },
  { value: 'gdrive', label: 'Google Drive' },
  { value: 'webdav', label: 'WebDAV (Nextcloud / 自建)' },
  { value: 'local', label: '本地路径' },
]

// S3 Provider 选项
const s3Providers = [
  { value: 'AWS', label: 'AWS' },
  { value: 'Cloudflare', label: 'Cloudflare R2' },
  { value: 'Alibaba', label: '阿里云 OSS' },
  { value: 'Tencent', label: '腾讯云 COS' },
  { value: 'Minio', label: 'MinIO 自建' },
  { value: 'Other', label: '其它' },
]

// 远端配置字段（根据 provider 动态显示）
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

// 模拟备份数据
const mockBackups = [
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

// 模拟定时备份数据
const mockSchedules = [
  {
    id: 'schedule-1',
    name: '每日备份',
    cron_expression: '0 4 * * *',
    retention_days: 30,
    is_enabled: true,
  },
]

// 模拟远端数据
const mockRemotes = [
  {
    id: 'remote-1',
    name: '我的 S3',
    provider: 's3',
    is_enabled: true,
  },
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
      const data = await client.get('/admin/backup/runs') as any
      backupList.value = data
      const scheduleData = await client.get('/admin/backup/schedules') as any
      schedules.value = scheduleData
      const remoteData = await client.get('/admin/backup/remotes') as any
      remotes.value = remoteData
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

function formatSize(bytes: number): string {
  if (bytes < 1024) return bytes + ' B'
  if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + ' KB'
  return (bytes / (1024 * 1024)).toFixed(1) + ' MB'
}

function formatTime(dateStr: string): string {
  return new Date(dateStr).toLocaleString()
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

// 添加定时备份
async function handleAddSchedule() {
  if (!newSchedule.value.name) {
    message.warning(t('settings.backup.scheduleNameRequired'))
    return
  }
  try {
    if (isDemoMode()) {
      schedules.value.push({
        id: 'schedule-' + Date.now(),
        ...newSchedule.value,
        is_enabled: true,
      })
    } else {
      await client.post('/admin/backup/schedules', newSchedule.value)
      await loadBackups()
    }
    showScheduleDialog.value = false
    newSchedule.value = { name: '', cron_expression: '0 4 * * *', retention_days: 30, include_attachments: true }
    message.success(t('settings.backup.scheduleAdded'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

// 编辑定时备份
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

// 更新定时备份
async function handleUpdateSchedule() {
  if (!editingSchedule.value) return
  try {
    if (isDemoMode()) {
      const idx = schedules.value.findIndex(s => s.id === editingSchedule.value.id)
      if (idx !== -1) {
        schedules.value[idx] = { ...schedules.value[idx], ...newSchedule.value }
      }
    } else {
      await client.patch(`/admin/backup/schedules/${editingSchedule.value.id}`, newSchedule.value)
      await loadBackups()
    }
    showScheduleDialog.value = false
    editingSchedule.value = null
    newSchedule.value = { name: '', cron_expression: '0 4 * * *', retention_days: 30, include_attachments: true }
    message.success(t('settings.backup.scheduleUpdated'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

// 编辑远端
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

// 更新远端
async function handleUpdateRemote() {
  if (!editingRemote.value) return
  try {
    if (isDemoMode()) {
      const idx = remotes.value.findIndex(r => r.id === editingRemote.value.id)
      if (idx !== -1) {
        remotes.value[idx] = { ...remotes.value[idx], ...newRemote.value }
      }
    } else {
      await client.patch(`/admin/backup/remotes/${editingRemote.value.id}`, newRemote.value)
      await loadBackups()
    }
    showRemoteDialog.value = false
    editingRemote.value = null
    newRemote.value = { name: '', provider: 's3', config: {}, encrypted: false, encryption_password: '' }
    message.success(t('settings.backup.remoteUpdated'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

// 删除远端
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

// 测试远端连接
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

// 添加远端
async function handleAddRemote() {
  if (!newRemote.value.name) {
    message.warning(t('settings.backup.remoteNameRequired'))
    return
  }
  try {
    if (isDemoMode()) {
      remotes.value.push({
        id: 'remote-' + Date.now(),
        name: newRemote.value.name,
        provider: newRemote.value.provider,
        is_enabled: true,
        last_test_ok: null,
      })
    } else {
      await client.post('/admin/backup/remotes', newRemote.value)
      await loadBackups()
    }
    showRemoteDialog.value = false
    newRemote.value = { name: '', provider: 's3', config: {}, encrypted: false, encryption_password: '' }
    message.success(t('settings.backup.remoteAdded'))
  } catch {
    message.error(t('settings.backup.error'))
  }
}

onMounted(() => {
  if (authStore.isAdmin) loadBackups()
})

// 数据管理
const exportPetIds = ref<string[]>([])
const showExportDialog = ref(false)

function openExportDialog() {
  exportPetIds.value = petStore.pets.map(p => p.id) // Default: all selected
  showExportDialog.value = true
}

function toggleExportPet(id: string) {
  const idx = exportPetIds.value.indexOf(id)
  if (idx === -1) exportPetIds.value.push(id)
  else exportPetIds.value.splice(idx, 1)
}

function handleExportData() {
  const selectedPets = petStore.pets.filter(p => exportPetIds.value.includes(p.id))
  if (selectedPets.length === 0) {
    message.warning(t('settings.data.selectPetWarning'))
    return
  }

  const data = {
    version: '1.0',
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
  input.accept = '.json'
  input.onchange = async (e) => {
    const file = (e.target as HTMLInputElement).files?.[0]
    if (!file) return

    try {
      const text = await file.text()
      const data = JSON.parse(text)

      if (!data.version || !data.pets) {
        throw new Error('Invalid format')
      }

      Modal.confirm({
        title: t('settings.data.importConfirm'),
        content: t('settings.data.importWarning'),
        okText: t('common.action.confirm'),
        cancelText: t('common.action.cancel'),
        async onOk() {
          if (data.settings) {
            const setters = { weightUnit: settingsStore.setWeightUnit, dateFormat: settingsStore.setDateFormat,
              theme: settingsStore.setTheme, language: settingsStore.setLanguage, mediaSettings: settingsStore.setMediaSettings }
            const results = await Promise.all(Object.entries(setters)
              .filter(([key]) => Object.hasOwn(data.settings, key)).map(([key, setter]) => setter(data.settings[key])))
            if (!results.every(Boolean)) throw new Error(settingsStore.error || t('settings.data.importError'))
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
    okText: t('common.action.delete'),
    okType: 'danger',
    cancelText: t('common.action.cancel'),
    async onOk() {
      localStorage.clear()
      message.success(t('settings.data.clearSuccess'))
      window.location.reload()
    },
  })
}
</script>

<template>
  <div class="settings-page">
    <div class="page-header">
      <h1>{{ t('settings.title') }}</h1>
      <p>{{ t('settings.subtitle') }}</p>
    </div>

    <!-- 通用设置（含外观、语言） -->
    <a-card :title="t('settings.section.general')" class="section-card">
      <a-form layout="vertical">
        <a-form-item :label="t('settings.field.weightUnit')" html-for="settings-weight-unit">
          <a-select id="settings-weight-unit" data-testid="settings-weight-unit"
            :aria-label="t('settings.field.weightUnit')" v-model:value="weightUnitModel">
            <a-select-option value="kg">{{ t('settings.weightUnit.kg') }}</a-select-option>
            <a-select-option value="g">{{ t('settings.weightUnit.g') }}</a-select-option>
            <a-select-option value="lb">{{ t('settings.weightUnit.lb') }}</a-select-option>
          </a-select>
        </a-form-item>
        <a-form-item :label="t('settings.field.dateFormat')" html-for="settings-date-format">
          <a-select id="settings-date-format" data-testid="settings-date-format"
            :aria-label="t('settings.field.dateFormat')" v-model:value="dateFormatModel">
            <a-select-option value="YYYY-MM-DD">YYYY-MM-DD</a-select-option>
            <a-select-option value="DD/MM/YYYY">DD/MM/YYYY</a-select-option>
            <a-select-option value="MM/DD/YYYY">MM/DD/YYYY</a-select-option>
          </a-select>
        </a-form-item>
        <a-divider />
        <div class="appearance-grid">
          <div class="appearance-item">
            <label class="appearance-label">{{ t('settings.section.theme') }}</label>
            <a-segmented data-testid="settings-theme" :aria-label="t('settings.section.theme')" v-model:value="themeModel" :options="[
              { value: 'light', label: t('settings.theme.light') },
              { value: 'dark', label: t('settings.theme.dark') },
              { value: 'system', label: t('settings.theme.system') },
            ]" />
          </div>
          <div class="appearance-item">
            <label class="appearance-label">{{ t('settings.section.language') }}</label>
            <a-segmented data-testid="settings-language" :aria-label="t('settings.section.language')" v-model:value="languageModel" :options="[
              { value: 'zh-CN', label: t('settings.language.zhCN') },
              { value: 'en', label: t('settings.language.en') },
            ]" />
          </div>
        </div>
        <a-form-item :label="t('details.task.showLogs')" html-for="settings-show-system-logs">
          <a-switch id="settings-show-system-logs" data-testid="settings-show-system-logs"
            :aria-label="t('details.task.showLogs')" :checked="settingsStore.showSystemLogs"
            @update:checked="settingsStore.setShowSystemLogs($event)" />
        </a-form-item>
      </a-form>
    </a-card>

    <a-card :title="t('settings.section.media')" class="section-card">
      <a-form layout="vertical">
        <a-form-item v-for="control in mediaControls" :key="control.key"
          :label="t(`settings.media.${control.key}`)" :html-for="`settings-media-${control.leaf}`">
          <a-input-number :id="`settings-media-${control.leaf}`" :data-testid="`settings-media-${control.leaf}`"
            :aria-label="t(`settings.media.${control.key}`)" :min="1" :max="control.max" :precision="0"
            :value="settingsStore.mediaSettings[control.key]" @update:value="saveMedia(control.key, $event)" />
        </a-form-item>
        <a-form-item :label="t('settings.media.allowVideo')" html-for="settings-media-allow_video">
          <a-switch id="settings-media-allow_video" data-testid="settings-media-allow_video"
            :aria-label="t('settings.media.allowVideo')" :checked="settingsStore.mediaSettings.allowVideo"
            @update:checked="saveMedia('allowVideo', $event)" />
        </a-form-item>
      </a-form>
    </a-card>

    <!-- 宠物管理 -->
    <a-card :title="t('settings.section.petManagement')" class="section-card">
      <template #extra>
        <a-button type="primary" size="small" @click="handleAddPet">
          <Plus :size="14" /> {{ t('settings.action.addPet') }}
        </a-button>
      </template>

      <div class="pet-list">
        <div
          v-for="(pet, index) in petStore.pets"
          :key="pet.id"
          class="pet-item al-icon-wrapper"
          :class="{ active: pet.id === petStore.activePetId, 'drag-over': dragOverIndex === index }"
          draggable="true"
          @click="handlePetClick(pet.id)"
          @dragstart="dragStart(index, $event)"
          @dragover.prevent="dragOver(index)"
          @dragleave="dragOverIndex = -1"
          @drop.prevent="dragDrop(index)"
        >
          <div class="pet-avatar">
            <PetAvatar :pet="pet" :size="48" />
          </div>
          <div class="pet-info">
            <div class="pet-header">
              <span class="pet-name">{{ pet.name }}</span>
              <a-tag v-if="pet.gender === 'male'" class="pet-gender" color="blue" size="small">
                <Mars :size="12" /> {{ t('common.gender.male') }}
              </a-tag>
              <a-tag v-else-if="pet.gender === 'female'" class="pet-gender" color="pink" size="small">
                <Venus :size="12" /> {{ t('common.gender.female') }}
              </a-tag>
            </div>
            <p class="pet-meta">
              {{ getSpeciesLabel(pet.type, pet.species || '') || getPetTypeLabel(pet.type) }}
              <span v-if="getAge(pet.birth_date)"> · {{ getAge(pet.birth_date) }}</span>
            </p>
          </div>
          <div class="pet-actions">
            <ChevronRight :size="16" class="arrow-icon" />
            <a-button type="text" size="small" danger @click="(e: Event) => handleDeletePet(pet, e)">
              <Trash2 :size="16" />
            </a-button>
          </div>
        </div>

        <a-empty v-if="!petStore.hasPets" :description="t('settings.empty.noPets')">
          <a-button type="primary" @click="handleAddPet">
            <Plus :size="14" /> {{ t('settings.action.addFirstPet') }}
          </a-button>
        </a-empty>
      </div>
    </a-card>

    <!-- 开发者设置 -->
    <a-card :title="t('settings.section.developer')" class="section-card">
      <div class="developer-links">
        <div class="developer-link" @click="router.push('/settings/data')">
          <div class="developer-icon">
            <HardDrive :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">{{ t('settings.section.data') }}</span>
            <span class="developer-desc">{{ t('settings.data.description') }}</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
        <div v-if="authStore.isAdmin" class="developer-link" @click="router.push('/settings/backup')">
          <div class="developer-icon">
            <Cloud :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">服务器快照备份</span>
            <span class="developer-desc">配置 WebDAV、S3 或 Supabase 实例级灾备</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
        <div class="developer-link" @click="router.push('/settings/ai')">
          <div class="developer-icon">
            <Bot :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">{{ t('settings.section.ai') }}</span>
            <span class="developer-desc">{{ t('settings.ai.description') }}</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
        <div class="developer-link" @click="router.push('/settings/pet-config')">
          <div class="developer-icon">
            <Database :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">{{ t('settings.developer.petConfigCenter') }}</span>
            <span class="developer-desc">{{ t('settings.developer.petConfigDesc') }}</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
        <div class="developer-link" @click="router.push('/settings/developer')">
          <div class="developer-icon">
            <Key :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">{{ t('settings.developer.patManagement') }}</span>
            <span class="developer-desc">{{ t('settings.developer.patDesc') }}</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
        <div class="developer-link" @click="router.push('/settings/devices')">
          <div class="developer-icon">
            <Monitor :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">{{ t('settings.developer.deviceManagement') }}</span>
            <span class="developer-desc">{{ t('settings.developer.deviceDesc') }}</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
        <div class="developer-link" @click="router.push('/settings/logs')">
          <div class="developer-icon">
            <History :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">{{ t('settings.developer.logCenter') }}</span>
            <span class="developer-desc">{{ t('settings.developer.logDesc') }}</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
      </div>
    </a-card>

    <!-- 账号管理 -->
    <a-card :title="t('settings.section.account')" class="section-card">
      <div class="developer-links">
        <div class="developer-link" @click="showPasswordDialog = true">
          <div class="developer-icon">
            <Lock :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">{{ t('account.changePassword') }}</span>
            <span class="developer-desc">{{ t('account.changePasswordDesc') }}</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
        <div v-if="authStore.isAdmin" class="developer-link" @click="router.push('/settings/members')">
          <div class="developer-icon">
            <Users :size="16" />
          </div>
          <div class="developer-info">
            <span class="developer-title">{{ t('account.memberManagement') }}</span>
            <span class="developer-desc">{{ t('account.memberManagementDesc') }}</span>
          </div>
          <ChevronRight :size="16" class="arrow-icon" />
        </div>
      </div>
      <a-button type="primary" danger block @click="handleLogout" style="margin-top: 12px;">
        <LogOut :size="16" /> {{ t('settings.action.logout') }}
      </a-button>
    </a-card>

    <!-- Password Change Dialog -->
    <a-modal
      v-model:open="showCreatePetDialog"
      :confirm-loading="creatingPet"
      ok-text="创建"
      cancel-text="取消"
      @ok="submitCreatePet"
    >
      <template #title><span class="create-pet-title">添加宠物</span></template>
      <a-form layout="vertical">
        <a-form-item label="名字" required>
          <a-input v-model:value="createPetForm.name" placeholder="输入宠物名字" />
        </a-form-item>
        <a-form-item label="类型">
          <a-select v-model:value="createPetForm.type">
            <a-select-option v-for="option in petConfig.typeOptions.value" :key="option.value" :value="option.value">
              {{ option.label }}
            </a-select-option>
          </a-select>
        </a-form-item>
        <a-form-item label="预设头像">
          <div class="avatar-presets">
            <button
              v-for="preset in avatarPresets"
              :key="preset.id"
              type="button"
              class="avatar-preset"
              :class="{ selected: createPetForm.avatar_url === preset.asset }"
              @click="createPetForm.avatar_url = preset.asset"
            >
              <MediaDisplay :src="preset.asset" :alt="preset.name || preset.label" />
              <span>{{ preset.name || preset.label }}</span>
            </button>
          </div>
        </a-form-item>
      </a-form>
    </a-modal>
    <PasswordChangeDialog v-model:visible="showPasswordDialog" />
  </div>
</template>

<style scoped>
.create-pet-title {
  color: var(--color-text);
}

.settings-page {
  display: flex;
  flex-direction: column;
  gap: var(--space-lg);
  max-width: 800px;
  margin: 0 auto;
}

.avatar-presets {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 10px;
}

.avatar-preset {
  display: grid;
  justify-items: center;
  gap: 6px;
  min-height: auto !important;
  padding: 10px 6px;
  color: var(--color-text);
  background: var(--color-bg-elevated);
  border: 2px solid var(--color-border);
  border-radius: 8px;
  cursor: pointer;
}

.avatar-preset.selected {
  border-color: var(--color-primary);
  box-shadow: 0 0 0 2px var(--color-primary-bg);
}

.avatar-preset img {
  width: 54px;
  height: 54px;
  border-radius: 50%;
  object-fit: cover;
}

.avatar-preset span {
  font-size: 12px;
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
  border-radius: var(--sketch-radius);
}

.card-title-row {
  display: flex;
  align-items: center;
  gap: 8px;
}

.section-desc {
  font-size: 13px;
  color: var(--color-text-secondary);
  margin: 0 0 16px 0;
}

.appearance-grid {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.appearance-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
}

.appearance-label {
  font-size: 14px;
  font-weight: 500;
  color: var(--color-text);
  white-space: nowrap;
}

/* AI 设置 - 服务商列表 */
.provider-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.provider-item {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  overflow: hidden;
}

.provider-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 16px;
  background: var(--color-bg);
}

.provider-info {
  display: flex;
  align-items: center;
  gap: 8px;
}

.provider-icon {
  color: var(--color-text-tertiary);
}

.provider-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.provider-type {
  font-size: 11px;
  color: var(--color-text-tertiary);
  padding: 1px 6px;
  background: var(--color-bg-elevated);
  border-radius: var(--radius-full);
}

.provider-actions {
  display: flex;
  gap: 4px;
}

.btn-icon-sm {
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 6px;
  border: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-icon-sm:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.btn-icon-sm.danger:hover {
  border-color: var(--color-error);
  color: var(--color-error);
}

.provider-summary {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 8px 16px;
  font-size: 12px;
  color: var(--color-text-tertiary);
  border-top: 1px solid var(--color-border);
}

.summary-item {
  font-family: monospace;
}

.summary-key {
  margin-left: auto;
  font-family: monospace;
}

.provider-edit {
  padding: 12px 16px;
  display: flex;
  flex-direction: column;
  gap: 10px;
  border-top: 1px solid var(--color-border);
  background: var(--color-bg-elevated);
}

.edit-row {
  display: flex;
  align-items: center;
  gap: 12px;
}

.edit-row label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  min-width: 80px;
  flex-shrink: 0;
}

.edit-row input {
  flex: 1;
  height: 32px;
  padding: 0 10px;
  border-radius: 6px;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
  font-size: 13px;
  color: var(--color-text);
  outline: none;
}

.edit-row input:focus {
  border-color: var(--color-primary);
}

.edit-actions {
  display: flex;
  gap: 8px;
  margin-top: 4px;
}

.btn-test {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 5px 10px;
  border-radius: 6px;
  font-size: 11px;
  font-weight: 600;
  color: var(--color-primary);
  background: var(--color-primary-bg);
  border: 1px solid var(--color-primary-border);
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-test:hover:not(:disabled) {
  background: var(--color-primary);
  color: white;
}

.btn-test:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.btn-close {
  padding: 5px 10px;
  border-radius: 6px;
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: var(--color-bg);
  border: 1px solid var(--color-border);
  cursor: pointer;
  min-height: auto;
}

.btn-close:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.test-result {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  font-weight: 500;
  padding: 4px 0;
}

.test-result.success {
  color: var(--color-success);
}

.test-result.error {
  color: var(--color-error);
}

.add-provider-row {
  margin-top: 8px;
}

/* 数据管理 */
.data-actions {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.data-action-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 12px 16px;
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

/* 备份 */
.backup-section {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.backup-action {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 12px 16px;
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
}

.backup-desc {
  font-size: 12px;
  color: var(--color-text-tertiary);
}

.backup-btn {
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

.backup-list {
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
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

/* 定时备份 */
.backup-schedule {
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  overflow: hidden;
}

.schedule-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 16px;
  background: var(--color-bg);
}

.schedule-title {
  font-size: 13px;
  font-weight: 600;
}

.add-schedule-btn {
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

.add-schedule-btn:hover {
  background: var(--color-primary);
  color: white;
}

.schedule-empty {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 24px;
  color: var(--color-text-secondary);
  font-size: 13px;
}

.schedule-list {
  display: flex;
  flex-direction: column;
}

.schedule-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  border-top: 1px solid var(--color-border);
}

.schedule-info {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.schedule-name {
  font-size: 13px;
  font-weight: 600;
}

.schedule-cron {
  font-size: 11px;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

.schedule-actions {
  display: flex;
  gap: 6px;
}

.schedule-edit {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: none;
  background: var(--color-primary-bg);
  color: var(--color-primary);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.schedule-edit:hover {
  background: var(--color-primary);
  color: white;
}

.schedule-delete {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: none;
  background: var(--color-error-bg);
  color: var(--color-error);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.schedule-delete:hover {
  background: var(--color-error);
  color: white;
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
  border-radius: var(--sketch-radius);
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

.pet-item.drag-over {
  border-top: 2px solid var(--color-primary);
}

.pet-item[draggable="true"] {
  cursor: grab;
}

.pet-item[draggable="true"]:active {
  cursor: grabbing;
}

.pet-avatar {
  width: 48px;
  height: 48px;
  border-radius: 50%;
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
  flex-wrap: wrap;
  align-items: center;
  gap: var(--space-xs) var(--space-sm);
  margin-bottom: var(--space-xs);
}

.pet-name {
  flex-shrink: 0;
  max-width: 100%;
  overflow-wrap: anywhere;
  font-size: var(--font-size-md);
  font-weight: 600;
  color: var(--color-text);
}

.pet-gender {
  flex-shrink: 0;
  white-space: nowrap;
  margin-inline-end: 0;
}

.pet-meta {
  overflow-wrap: anywhere;
  font-size: var(--font-size-sm);
  color: var(--color-text-secondary);
  margin: 0;
}

.pet-actions {
  display: flex;
  flex-shrink: 0;
  align-items: center;
  gap: var(--space-sm);
}

@media (max-width: 576px) {
  .pet-item {
    gap: var(--space-sm);
    padding: var(--space-sm);
  }

  .pet-actions {
    gap: var(--space-xs);
  }
}

@media (pointer: coarse) {
  .pet-actions :deep(.ant-btn) {
    min-width: var(--touch-target-min);
    min-height: var(--touch-target-min);
  }
}

.arrow-icon {
  color: var(--color-text-tertiary);
}

/* 导出选择宠物弹窗 */
.modal-overlay {
  position: fixed;
  inset: 0;
  z-index: 1000;
  background: rgba(0, 0, 0, 0.4);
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
  border: 2px solid var(--color-border);
  box-shadow: var(--shadow-lg);
  overflow: hidden;
}

.modal-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px;
  border-bottom: 1.5px solid var(--color-border);
  font-size: 15px;
  font-weight: 700;
  color: var(--color-text);
}

.modal-close {
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 6px;
  border: 1px solid var(--color-border);
  background: var(--color-bg);
  color: var(--color-text-secondary);
  cursor: pointer;
  font-size: 18px;
  min-height: auto;
}

.modal-close:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.modal-body {
  padding: 16px;
  max-height: 300px;
  overflow-y: auto;
}

.pet-select-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.pet-select-item {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-fast);
}

.pet-select-item.checked {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.pet-select-item input[type="checkbox"] {
  accent-color: var(--color-primary);
}

.pet-select-avatar {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  object-fit: cover;
}

.pet-select-emoji {
  font-size: 20px;
}

.pet-select-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.modal-footer {
  display: flex;
  justify-content: flex-end;
  gap: 8px;
  padding: 12px 16px;
  border-top: 1.5px solid var(--color-border);
}

.btn-secondary {
  padding: 6px 14px;
  border-radius: 6px;
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: var(--color-bg);
  border: 1.5px solid var(--color-border);
  cursor: pointer;
  min-height: auto;
}

.btn-secondary:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.btn-primary {
  padding: 6px 14px;
  border-radius: 6px;
  font-size: 13px;
  font-weight: 600;
  color: white;
  background: var(--color-primary);
  border: none;
  cursor: pointer;
  min-height: auto;
}

.btn-primary:hover {
  background: var(--color-primary-hover);
}

/* Developer Links */
.developer-links {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.developer-link {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px;
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
}

.developer-link:hover {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
  border-color: var(--color-primary);
}

.developer-icon {
  width: 36px;
  height: 36px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-primary-bg);
  border-radius: 10px;
  color: var(--color-primary);
  flex-shrink: 0;
}

.developer-info {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.developer-title {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.developer-desc {
  font-size: 12px;
  color: var(--color-text-tertiary);
}

/* 表单样式 */
.form-group {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-bottom: 16px;
}

.form-group label {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
}

.form-group input,
.form-group select {
  padding: 8px 12px;
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  background: var(--color-bg);
  color: var(--color-text);
  font-size: 14px;
  transition: border-color 0.2s;
}

.form-group input:focus,
.form-group select:focus {
  outline: none;
  border-color: var(--color-primary);
}

.form-hint {
  font-size: 11px;
  color: var(--color-text-tertiary);
}

/* 远端存储 */
.backup-remotes {
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  overflow: hidden;
}

.remote-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 16px;
  background: var(--color-bg);
}

.remote-title {
  font-size: 13px;
  font-weight: 600;
}

.add-remote-btn {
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

.add-remote-btn:hover {
  background: var(--color-primary);
  color: white;
}

.remote-empty {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 24px;
  color: var(--color-text-secondary);
  font-size: 13px;
}

.remote-list {
  display: flex;
  flex-direction: column;
}

.remote-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  border-top: 1px solid var(--color-border);
}

.remote-icon {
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

.remote-info {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.remote-name {
  font-size: 13px;
  font-weight: 600;
}

.remote-provider {
  font-size: 11px;
  color: var(--color-text-secondary);
  text-transform: uppercase;
}

.remote-delete {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: none;
  background: var(--color-error-bg);
  color: var(--color-error);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.remote-delete:hover {
  background: var(--color-error);
  color: white;
}

.remote-actions {
  display: flex;
  gap: 8px;
}

.remote-test {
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

.remote-test:hover:not(:disabled) {
  background: var(--color-primary);
  color: white;
}

.remote-test:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.remote-edit {
  width: 32px;
  height: 32px;
  border-radius: 8px;
  border: none;
  background: var(--color-primary-bg);
  color: var(--color-primary);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.remote-edit:hover {
  background: var(--color-primary);
  color: white;
}

.remote-status {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 11px;
  font-weight: 600;
}

.remote-status.success {
  color: var(--color-success);
}

.remote-status.error {
  color: var(--color-error);
}

.cron-presets {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin-bottom: 8px;
}

.cron-preset-btn {
  padding: 6px 12px;
  background: var(--color-bg);
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  font-size: 12px;
  cursor: pointer;
  transition: all 0.2s;
  min-height: auto;
}

.cron-preset-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.cron-preset-btn.active {
  background: var(--color-primary);
  border-color: var(--color-primary);
  color: white;
}

.mono-input {
  font-family: var(--font-handwrite);
}

.checkbox-label {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
}

.checkbox-label input[type="checkbox"] {
  width: 16px;
  height: 16px;
}

.modal-lg {
  max-width: 500px;
}
</style>
