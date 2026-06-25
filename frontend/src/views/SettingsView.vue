<script setup lang="ts">
import { ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { useSettingsStore } from '@/stores/settings'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import { useEventsStore } from '@/stores/events'
import { useAISettingsStore } from '@/stores/aiSettings'
import { useRouter } from 'vue-router'
import { message, Modal } from 'ant-design-vue'
import {
  LogOut,
  Plus,
  Trash2,
  Mars,
  Venus,
  ChevronRight,
  Camera,
  Film,
  Settings,
  Palette,
  Bot,
  Key,
  Zap,
  Download,
  Upload,
  Trash,
  CheckCircle,
  XCircle,
  Loader2,
} from 'lucide-vue-next'

const { t } = useI18n()
const settingsStore = useSettingsStore()
const authStore = useAuthStore()
const petStore = usePetStore()
const eventsStore = useEventsStore()
const aiStore = useAISettingsStore()
const router = useRouter()

// 记录设置变更事件
async function logSettingChange(field: string, oldValue: any, newValue: any) {
  if (oldValue === newValue) return
  try {
    await eventsStore.addRecord({
      date: new Date().toISOString().slice(0, 16),
      record_type: 'settings_change',
      description: t('settings.event.changedSetting', { field }),
      notes: `${field}: ${oldValue} → ${newValue}`,
    })
  } catch {
    // 静默失败，不影响设置操作
  }
}

// 监听体重单位变更
let prevWeightUnit = settingsStore.weightUnit
watch(() => settingsStore.weightUnit, (newVal) => {
  logSettingChange(t('settings.field.weightUnit'), prevWeightUnit, newVal)
  prevWeightUnit = newVal
})

// 监听日期格式变更
let prevDateFormat = settingsStore.dateFormat
watch(() => settingsStore.dateFormat, (newVal) => {
  logSettingChange(t('settings.field.dateFormat'), prevDateFormat, newVal)
  prevDateFormat = newVal
})

// 监听媒体设置变更
let prevMedia = JSON.stringify(settingsStore.mediaSettings)
watch(() => settingsStore.mediaSettings, (newVal) => {
  const newStr = JSON.stringify(newVal)
  if (prevMedia !== newStr) {
    logSettingChange(t('settings.field.mediaSettings'), t('settings.value.updated'), `${newVal.maxAvatarSize}MB ${t('settings.field.avatar')} / ${newVal.maxVideoSize}MB ${t('settings.field.video')} / ${newVal.allowVideo ? t('common.action.allow') : t('common.action.disallow')} ${t('settings.field.video')}`)
    prevMedia = newStr
  }
}, { deep: true })

function getPetEmoji(type: string) {
  const emojis: Record<string, string> = { cat: '🐱', dog: '🐶', bird: '🐦', fish: '🐟', rabbit: '🐰', hamster: '🐹', other: '🐾' }
  return emojis[type] || '🐾'
}

function getAge(birthDate?: string) {
  if (!birthDate) return null
  const birth = new Date(birthDate)
  const now = new Date()
  const years = now.getFullYear() - birth.getFullYear()
  const months = now.getMonth() - birth.getMonth()
  if (years > 0) return `${years}${t('common.unit.years')}${months > 0 ? months + t('common.unit.months') : ''}`
  if (months > 0) return `${months}${t('common.unit.months')}`
  return null
}

async function handleAddPet() {
  const newPet = await petStore.addPet({
    name: t('settings.pet.defaultName'),
    type: 'cat',
    species: '',
    gender: 'unknown',
    birth_date: '',
    notes: '',
    avatar_url: '',
  })
  if (newPet) {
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

// 数据管理
function handleExportData() {
  const data = {
    version: '1.0',
    exportedAt: new Date().toISOString(),
    pets: petStore.pets,
    settings: {
      weightUnit: settingsStore.weightUnit,
      dateFormat: settingsStore.dateFormat,
      theme: settingsStore.theme,
      language: settingsStore.language,
      mediaSettings: settingsStore.mediaSettings,
    },
    aiSettings: {
      provider: aiStore.settings.provider,
      model: aiStore.settings.model,
      baseUrl: aiStore.settings.baseUrl,
    },
  }

  const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `haypet-export-${new Date().toISOString().slice(0, 10)}.json`
  a.click()
  URL.revokeObjectURL(url)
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
            settingsStore.setWeightUnit(data.settings.weightUnit || 'kg')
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

    <!-- 通用设置 -->
    <a-card :title="t('settings.section.general')" class="section-card">
      <a-form layout="vertical">
        <a-form-item :label="t('settings.field.weightUnit')">
          <a-select v-model:value="settingsStore.weightUnit">
            <a-select-option value="kg">{{ t('settings.weightUnit.kg') }}</a-select-option>
            <a-select-option value="g">{{ t('settings.weightUnit.g') }}</a-select-option>
            <a-select-option value="lb">{{ t('settings.weightUnit.lb') }}</a-select-option>
          </a-select>
        </a-form-item>
        <a-form-item :label="t('settings.field.dateFormat')">
          <a-select v-model:value="settingsStore.dateFormat">
            <a-select-option value="YYYY-MM-DD">YYYY-MM-DD</a-select-option>
            <a-select-option value="DD/MM/YYYY">DD/MM/YYYY</a-select-option>
            <a-select-option value="MM/DD/YYYY">MM/DD/YYYY</a-select-option>
          </a-select>
        </a-form-item>
      </a-form>
    </a-card>

    <!-- 外观设置（主题 + 语言） -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title-row">
          <Palette :size="18" />
          <span>{{ t('settings.section.appearance') }}</span>
        </div>
      </template>
      <div class="appearance-grid">
        <div class="appearance-item">
          <label class="appearance-label">{{ t('settings.section.theme') }}</label>
          <a-segmented v-model:value="settingsStore.theme" :options="[
            { value: 'light', label: t('settings.theme.light') },
            { value: 'dark', label: t('settings.theme.dark') },
            { value: 'system', label: t('settings.theme.system') },
          ]" />
        </div>
        <div class="appearance-item">
          <label class="appearance-label">{{ t('settings.section.language') }}</label>
          <a-segmented v-model:value="settingsStore.language" :options="[
            { value: 'zh-CN', label: t('settings.language.zhCN') },
            { value: 'en', label: t('settings.language.en') },
          ]" />
        </div>
      </div>
    </a-card>

    <!-- 媒体设置 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title-row">
          <Settings :size="18" />
          <span>{{ t('settings.section.media') }}</span>
        </div>
      </template>
      <p class="section-desc">{{ t('settings.media.description') }}</p>

      <a-form layout="vertical" class="media-form">
        <div class="media-grid">
          <a-form-item :label="t('settings.media.maxAvatarSize')">
            <a-input-number
              :value="settingsStore.mediaSettings.maxAvatarSize"
              :min="1"
              :max="20"
              @change="(val: number) => settingsStore.setMediaSettings({ maxAvatarSize: val })"
            />
          </a-form-item>

          <a-form-item :label="t('settings.media.maxCoverSize')">
            <a-input-number
              :value="settingsStore.mediaSettings.maxCoverSize"
              :min="1"
              :max="20"
              @change="(val: number) => settingsStore.setMediaSettings({ maxCoverSize: val })"
            />
          </a-form-item>

          <a-form-item :label="t('settings.media.maxRecordPhotoSize')">
            <a-input-number
              :value="settingsStore.mediaSettings.maxRecordPhotoSize"
              :min="1"
              :max="20"
              @change="(val: number) => settingsStore.setMediaSettings({ maxRecordPhotoSize: val })"
            />
          </a-form-item>

          <a-form-item :label="t('settings.media.maxAlbumSize')">
            <a-input-number
              :value="settingsStore.mediaSettings.maxAlbumSize"
              :min="1"
              :max="50"
              @change="(val: number) => settingsStore.setMediaSettings({ maxAlbumSize: val })"
            />
          </a-form-item>
        </div>

        <a-form-item :label="t('settings.media.maxVideoSize')">
          <a-input-number
            :value="settingsStore.mediaSettings.maxVideoSize"
            :min="10"
            :max="200"
            @change="(val: number) => settingsStore.setMediaSettings({ maxVideoSize: val })"
          />
        </a-form-item>

        <a-form-item :label="t('settings.media.allowVideo')">
          <a-switch
            :checked="settingsStore.mediaSettings.allowVideo"
            @change="(checked: boolean) => settingsStore.setMediaSettings({ allowVideo: checked })"
          />
        </a-form-item>

        <div class="media-hint">
          <Camera :size="14" />
          <span>{{ t('settings.media.hint.photo') }}</span>
        </div>
        <div class="media-hint">
          <Film :size="14" />
          <span>{{ t('settings.media.hint.video') }}</span>
        </div>
      </a-form>
    </a-card>

    <!-- AI 设置 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title-row">
          <Bot :size="18" />
          <span>{{ t('settings.section.ai') }}</span>
        </div>
      </template>
      <p class="section-desc">{{ t('settings.ai.description') }}</p>

      <a-form layout="vertical" class="ai-form">
        <!-- 服务商选择 -->
        <a-form-item :label="t('settings.ai.provider')">
          <a-select :value="aiStore.settings.provider" @change="(val: any) => aiStore.setProvider(val)">
            <a-select-option v-for="p in aiStore.providers" :key="p.id" :value="p.id">
              {{ p.name }}
            </a-select-option>
          </a-select>
        </a-form-item>

        <!-- API Key -->
        <a-form-item :label="t('settings.ai.apiKey')">
          <a-input-password
            :value="aiStore.settings.apiKey"
            :placeholder="t('settings.ai.apiKeyPlaceholder')"
            @change="(e: any) => aiStore.setApiKey(e.target.value)"
          >
            <template #prefix><Key :size="14" /></template>
          </a-input-password>
        </a-form-item>

        <!-- 模型选择 -->
        <a-form-item :label="t('settings.ai.model')">
          <a-select :value="aiStore.settings.model" @change="(val: any) => aiStore.setModel(val)">
            <a-select-option v-for="model in aiStore.availableModels" :key="model" :value="model">
              {{ model }}
            </a-select-option>
          </a-select>
        </a-form-item>

        <!-- 连接测试 -->
        <div class="ai-test-row">
          <a-button
            :loading="aiStore.testing"
            :disabled="!aiStore.settings.apiKey"
            @click="aiStore.testConnection()"
          >
            <Zap :size="14" />
            {{ t('settings.ai.testConnection') }}
          </a-button>

          <div v-if="aiStore.testResult" class="test-result" :class="aiStore.testResult.success ? 'success' : 'error'">
            <CheckCircle v-if="aiStore.testResult.success" :size="14" />
            <XCircle v-else :size="14" />
            <span>{{ aiStore.testResult.message }}</span>
          </div>
        </div>
      </a-form>
    </a-card>

    <!-- 数据管理 -->
    <a-card class="section-card">
      <template #title>
        <div class="card-title-row">
          <Download :size="18" />
          <span>{{ t('settings.section.data') }}</span>
        </div>
      </template>

      <div class="data-actions">
        <div class="data-action-item">
          <div class="data-action-info">
            <span class="data-action-title">{{ t('settings.data.export') }}</span>
            <span class="data-action-desc">{{ t('settings.data.exportDesc') }}</span>
          </div>
          <a-button @click="handleExportData">
            <Download :size="14" /> {{ t('settings.data.exportBtn') }}
          </a-button>
        </div>

        <div class="data-action-item">
          <div class="data-action-info">
            <span class="data-action-title">{{ t('settings.data.import') }}</span>
            <span class="data-action-desc">{{ t('settings.data.importDesc') }}</span>
          </div>
          <a-button @click="handleImportData">
            <Upload :size="14" /> {{ t('settings.data.importBtn') }}
          </a-button>
        </div>

        <div class="data-action-item danger">
          <div class="data-action-info">
            <span class="data-action-title">{{ t('settings.data.clear') }}</span>
            <span class="data-action-desc">{{ t('settings.data.clearDesc') }}</span>
          </div>
          <a-button danger @click="handleClearData">
            <Trash :size="14" /> {{ t('settings.data.clearBtn') }}
          </a-button>
        </div>
      </div>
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
          v-for="pet in petStore.pets"
          :key="pet.id"
          class="pet-item al-icon-wrapper"
          :class="{ active: pet.id === petStore.activePetId }"
          @click="handlePetClick(pet.id)"
        >
          <div class="pet-avatar">
            <img v-if="pet.avatar_url" :src="pet.avatar_url" class="pet-avatar-img" />
            <span v-else class="emoji">{{ getPetEmoji(pet.type) }}</span>
          </div>
          <div class="pet-info">
            <div class="pet-header">
              <span class="pet-name">{{ pet.name }}</span>
              <a-tag v-if="pet.gender === 'male'" color="blue" size="small">
                <Mars :size="12" /> {{ t('common.gender.male') }}
              </a-tag>
              <a-tag v-else-if="pet.gender === 'female'" color="pink" size="small">
                <Venus :size="12" /> {{ t('common.gender.female') }}
              </a-tag>
            </div>
            <p class="pet-meta">
              {{ pet.species || pet.type }}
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

    <!-- 账号管理 -->
    <a-card :title="t('settings.section.account')" class="section-card">
      <a-button type="primary" danger block @click="handleLogout">
        <LogOut :size="16" /> {{ t('settings.action.logout') }}
      </a-button>
    </a-card>
  </div>
</template>

<style scoped>
.settings-page {
  display: flex;
  flex-direction: column;
  gap: var(--space-lg);
  max-width: 800px;
  margin: 0 auto;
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
  border-radius: var(--radius-md);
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

.media-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 16px;
}

@media (max-width: 768px) {
  .media-grid {
    grid-template-columns: 1fr;
  }
}

.media-hint {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  color: var(--color-text-tertiary);
  margin-top: 4px;
}

/* AI 设置 */
.ai-test-row {
  display: flex;
  align-items: center;
  gap: 12px;
  flex-wrap: wrap;
}

.test-result {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
  font-weight: 500;
}

.test-result.success {
  color: var(--color-success);
}

.test-result.error {
  color: var(--color-error);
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
  border-color: var(--color-error-border);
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
  border-radius: var(--radius-md);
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

.pet-avatar {
  width: 48px;
  height: 48px;
  border-radius: 12px;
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
  align-items: center;
  gap: var(--space-sm);
  margin-bottom: var(--space-xs);
}

.pet-name {
  font-size: var(--font-size-md);
  font-weight: 600;
  color: var(--color-text);
}

.pet-meta {
  font-size: var(--font-size-sm);
  color: var(--color-text-secondary);
  margin: 0;
}

.pet-actions {
  display: flex;
  align-items: center;
  gap: var(--space-sm);
}

.arrow-icon {
  color: var(--color-text-tertiary);
}
</style>
