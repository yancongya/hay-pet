<script setup lang="ts">
import { ref, onMounted, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { authApi } from '@/api/auth'
import client from '@/api/client'
import type { UserResponse } from '@/api/auth'
import { message, Modal } from 'ant-design-vue'
import {
  Users, UserPlus, Shield, ShieldOff, Trash2, Lock,
  ArrowLeft, X, Check,
} from 'lucide-vue-next'

const { t } = useI18n()
const router = useRouter()
const authStore = useAuthStore()

const members = ref<UserResponse[]>([])
const loading = ref(false)
const ready = ref(false)
interface AccountStorageItem {
  user_id: string
  pet_count: number
  record_count: number
  media_bytes: number
  total_bytes: number
  latest_sync_at: string | null
}
const storageByUser = ref<Record<string, AccountStorageItem>>({})

function formatBytes(bytes: number) {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / 1024 / 1024).toFixed(2)} MB`
}

function formatSyncTime(value: string | null) {
  return value ? new Date(value).toLocaleString('zh-CN') : '尚未同步'
}

// Create member dialog
const showCreateDialog = ref(false)
const createForm = ref({ username: '', email: '', password: '', is_admin: false })
const createLoading = ref(false)

// Password dialog
const showPasswordDialog = ref(false)
const passwordTarget = ref<UserResponse | null>(null)
const passwordForm = ref({ newPassword: '', confirmPassword: '' })
const passwordLoading = ref(false)

async function loadMembers() {
  loading.value = true
  try {
    const [memberList, storagePage] = await Promise.all([
      authApi.listMembers(),
      client.get<unknown, { items: AccountStorageItem[] }>('/admin/storage/accounts?page_size=100'),
    ])
    members.value = memberList
    storageByUser.value = Object.fromEntries(storagePage.items.map(item => [item.user_id, item]))
  } catch {
    message.error(t('common.error.operationFailed'))
  } finally {
    loading.value = false
  }
}

async function handleCreateMember() {
  if (!createForm.value.username || !createForm.value.email || !createForm.value.password) {
    message.warning(t('account.error.fillAllFields'))
    return
  }
  createLoading.value = true
  try {
    await authApi.createMember(createForm.value)
    message.success(t('account.success.memberCreated'))
    showCreateDialog.value = false
    createForm.value = { username: '', email: '', password: '', is_admin: false }
    await loadMembers()
  } catch (err: any) {
    message.error(err.response?.data?.detail || t('common.error.operationFailed'))
  } finally {
    createLoading.value = false
  }
}

async function toggleAdmin(member: UserResponse) {
  try {
    await authApi.updateMember(member.id, { is_admin: !member.is_admin })
    message.success(t('account.success.memberUpdated'))
    await loadMembers()
  } catch (err: any) {
    message.error(err.response?.data?.detail || t('common.error.operationFailed'))
  }
}

async function toggleEnabled(member: UserResponse) {
  try {
    await authApi.updateMember(member.id, { is_enabled: !member.is_enabled })
    message.success(t('account.success.memberUpdated'))
    await loadMembers()
  } catch (err: any) {
    message.error(err.response?.data?.detail || t('common.error.operationFailed'))
  }
}

function openPasswordDialog(member: UserResponse) {
  passwordTarget.value = member
  passwordForm.value = { newPassword: '', confirmPassword: '' }
  showPasswordDialog.value = true
}

async function handleChangePassword() {
  if (!passwordForm.value.newPassword || passwordForm.value.newPassword.length < 6) {
    message.warning(t('account.error.passwordTooShort'))
    return
  }
  if (passwordForm.value.newPassword !== passwordForm.value.confirmPassword) {
    message.warning(t('account.error.passwordMismatch'))
    return
  }
  passwordLoading.value = true
  try {
    await authApi.changePassword({
      old_password: '', // Admin override - handled by backend
      new_password: passwordForm.value.newPassword,
    })
    message.success(t('account.success.passwordChanged'))
    showPasswordDialog.value = false
  } catch (err: any) {
    message.error(err.response?.data?.detail || t('common.error.operationFailed'))
  } finally {
    passwordLoading.value = false
  }
}

function handleDelete(member: UserResponse) {
  Modal.confirm({
    title: t('common.modal.confirmDelete'),
    content: t('account.modal.deleteMemberConfirm', { name: member.username }),
    okText: t('common.action.delete'),
    okType: 'danger',
    cancelText: t('common.action.cancel'),
    async onOk() {
      try {
        await authApi.deleteMember(member.id)
        message.success(t('common.success.deleted'))
        await loadMembers()
      } catch (err: any) {
        message.error(err.response?.data?.detail || t('common.error.operationFailed'))
      }
    },
  })
}

onMounted(() => {
  // Wait for auth state to be restored after page refresh
  if (authStore.isLoggedIn) {
    checkAccess()
  } else {
    const stop = watch(() => authStore.isLoggedIn, (loggedIn) => {
      if (loggedIn) {
        stop()
        checkAccess()
      }
    })
    // Timeout fallback
    setTimeout(() => {
      if (!ready.value) {
        stop()
        checkAccess()
      }
    }, 2000)
  }
})

function checkAccess() {
  if (!authStore.isAdmin) {
    router.replace('/settings')
    return
  }
  ready.value = true
  loadMembers()
}
</script>

<template>
  <div class="member-page">
    <div v-if="!ready" class="loading-state">
      <a-spin :tip="t('common.loading')" />
    </div>
    <template v-else>
    <div class="page-nav">
      <button class="back-btn" @click="router.push('/settings')">
        <ArrowLeft :size="18" /> {{ t('nav.settings') }}
      </button>
    </div>

    <div class="page-header">
      <h1><Users :size="22" /> {{ t('account.memberManagement') }}</h1>
      <p>{{ t('account.memberManagementDesc') }}</p>
    </div>

    <a-card class="section-card">
      <template #extra>
        <a-button type="primary" size="small" @click="showCreateDialog = true">
          <UserPlus :size="14" /> {{ t('account.action.addMember') }}
        </a-button>
      </template>

      <a-spin :spinning="loading">
        <div class="member-list">
          <div v-for="member in members" :key="member.id" class="member-row">
            <div class="member-avatar">
              {{ member.username.charAt(0).toUpperCase() }}
            </div>
            <div class="member-info">
              <div class="member-name">
                {{ member.username }}
                <a-tag v-if="member.is_admin" color="orange" size="small">
                  <Shield :size="10" /> {{ t('account.role.admin') }}
                </a-tag>
                <a-tag v-else color="default" size="small">
                  {{ t('account.role.member') }}
                </a-tag>
                <a-tag v-if="!member.is_enabled" color="red" size="small">
                  {{ t('account.status.disabled') }}
                </a-tag>
              </div>
              <div class="member-meta">{{ member.email }}</div>
              <div v-if="storageByUser[member.id]" class="member-meta">
                {{ storageByUser[member.id].pet_count }} 个宠物 ·
                {{ storageByUser[member.id].record_count }} 条记录 ·
                媒体 {{ formatBytes(storageByUser[member.id].media_bytes) }} ·
                总占用 {{ formatBytes(storageByUser[member.id].total_bytes) }}
              </div>
              <div v-if="storageByUser[member.id]" class="member-meta">
                最近同步：{{ formatSyncTime(storageByUser[member.id].latest_sync_at) }}
              </div>
            </div>
            <div class="member-actions">
              <button
                v-if="member.id !== authStore.user?.id"
                class="action-btn"
                :title="member.is_admin ? t('account.action.revokeAdmin') : t('account.action.grantAdmin')"
                @click="toggleAdmin(member)"
              >
                <ShieldOff v-if="member.is_admin" :size="15" />
                <Shield v-else :size="15" />
              </button>
              <button
                v-if="member.id !== authStore.user?.id"
                class="action-btn"
                :title="member.is_enabled ? t('account.action.disable') : t('account.action.enable')"
                @click="toggleEnabled(member)"
              >
                <Check v-if="!member.is_enabled" :size="15" />
                <X v-else :size="15" />
              </button>
              <button class="action-btn" :title="t('account.action.changePassword')" @click="openPasswordDialog(member)">
                <Lock :size="15" />
              </button>
              <button
                v-if="member.id !== authStore.user?.id"
                class="action-btn danger"
                :title="t('common.action.delete')"
                @click="handleDelete(member)"
              >
                <Trash2 :size="15" />
              </button>
            </div>
          </div>

          <a-empty v-if="!loading && members.length === 0" :description="t('account.empty.noMembers')" />
        </div>
      </a-spin>
    </a-card>

    <!-- Create Member Dialog -->
    <Teleport to="body">
      <Transition name="dialog-fade">
        <div v-if="showCreateDialog" class="dialog-overlay" @click.self="showCreateDialog = false">
          <div class="dialog-panel">
            <div class="dialog-header">
              <h3><UserPlus :size="18" /> {{ t('account.action.addMember') }}</h3>
              <button class="close-btn" @click="showCreateDialog = false"><X :size="18" /></button>
            </div>
            <div class="dialog-body">
              <div class="form-field">
                <label>{{ t('account.field.username') }}</label>
                <a-input v-model:value="createForm.username" :placeholder="t('account.placeholder.username')" size="large" />
              </div>
              <div class="form-field">
                <label>{{ t('account.field.email') }}</label>
                <a-input v-model:value="createForm.email" :placeholder="t('account.placeholder.email')" size="large" />
              </div>
              <div class="form-field">
                <label>{{ t('account.field.password') }}</label>
                <a-input-password v-model:value="createForm.password" :placeholder="t('account.placeholder.password')" size="large" />
              </div>
              <div class="form-field">
                <label class="checkbox-label">
                  <input type="checkbox" v-model="createForm.is_admin" />
                  {{ t('account.field.isAdmin') }}
                </label>
              </div>
            </div>
            <div class="dialog-footer">
              <button class="cancel-btn" @click="showCreateDialog = false">{{ t('common.action.cancel') }}</button>
              <a-button type="primary" :loading="createLoading" @click="handleCreateMember">
                {{ t('common.action.create') }}
              </a-button>
            </div>
          </div>
        </div>
      </Transition>
    </Teleport>

    <!-- Password Dialog -->
    <Teleport to="body">
      <Transition name="dialog-fade">
        <div v-if="showPasswordDialog" class="dialog-overlay" @click.self="showPasswordDialog = false">
          <div class="dialog-panel">
            <div class="dialog-header">
              <h3><Lock :size="18" /> {{ t('account.action.changePassword') }}</h3>
              <button class="close-btn" @click="showPasswordDialog = false"><X :size="18" /></button>
            </div>
            <div class="dialog-body">
              <p class="dialog-hint">{{ t('account.hint.changePasswordFor', { name: passwordTarget?.username }) }}</p>
              <div class="form-field">
                <label>{{ t('account.field.newPassword') }}</label>
                <a-input-password v-model:value="passwordForm.newPassword" :placeholder="t('account.placeholder.newPassword')" size="large" />
              </div>
              <div class="form-field">
                <label>{{ t('account.field.confirmPassword') }}</label>
                <a-input-password v-model:value="passwordForm.confirmPassword" :placeholder="t('account.placeholder.confirmNewPassword')" size="large" @keyup.enter="handleChangePassword" />
              </div>
            </div>
            <div class="dialog-footer">
              <button class="cancel-btn" @click="showPasswordDialog = false">{{ t('common.action.cancel') }}</button>
              <a-button type="primary" :loading="passwordLoading" @click="handleChangePassword">
                {{ t('account.action.changePassword') }}
              </a-button>
            </div>
          </div>
        </div>
      </Transition>
    </Teleport>
    </template>
  </div>
</template>

<style scoped>
.member-page { max-width: 800px; margin: 0 auto; }

.loading-state {
  display: flex; align-items: center; justify-content: center;
  min-height: 300px;
}

.page-nav { margin-bottom: var(--space-lg); }
.back-btn {
  display: inline-flex; align-items: center; gap: 6px;
  padding: 6px 12px; border: none; background: transparent;
  cursor: pointer; color: var(--color-text-secondary);
  font-size: 14px; font-family: var(--font-handwrite);
  border-radius: var(--sketch-radius-sm); min-height: auto;
  transition: all 0.2s;
}
.back-btn:hover { color: var(--color-primary); background: var(--color-primary-bg); }

.page-header { margin-bottom: var(--space-lg); }
.page-header h1 {
  font-size: 20px; font-weight: 700; margin: 0 0 4px 0;
  font-family: var(--font-handwrite); color: var(--color-text);
  display: flex; align-items: center; gap: 8px;
}
.page-header p { font-size: 13px; color: var(--color-text-secondary); margin: 0; }

.section-card { border-radius: var(--sketch-radius); }

.member-list { display: flex; flex-direction: column; }
.member-row {
  display: flex; align-items: center; gap: 12px;
  padding: 12px 0; border-bottom: 1px solid var(--color-border);
}
.member-row:last-child { border-bottom: none; }

.member-avatar {
  width: 40px; height: 40px; border-radius: 50%;
  background: var(--color-primary-bg); color: var(--color-primary);
  display: flex; align-items: center; justify-content: center;
  font-weight: 700; font-size: 16px; flex-shrink: 0;
}

.member-info { flex: 1; min-width: 0; }
.member-name {
  font-size: 14px; font-weight: 600; color: var(--color-text);
  display: flex; align-items: center; gap: 6px; flex-wrap: wrap;
}
.member-meta { font-size: 12px; color: var(--color-text-tertiary); margin-top: 2px; }

.member-actions { display: flex; gap: 4px; flex-shrink: 0; }
.action-btn {
  width: 32px; height: 32px; border: none; background: transparent;
  cursor: pointer; border-radius: 50%; display: flex;
  align-items: center; justify-content: center;
  color: var(--color-text-tertiary); min-height: auto;
  transition: all 0.2s;
}
.action-btn:hover { background: var(--color-bg); color: var(--color-primary); }
.action-btn.danger:hover { color: var(--color-error); background: var(--color-error-bg); }

/* Dialog styles */
.dialog-overlay {
  position: fixed; inset: 0; z-index: 1000;
  background: rgba(0,0,0,0.5); display: flex;
  align-items: center; justify-content: center; padding: 20px;
}
.dialog-panel {
  background: var(--color-bg-elevated); border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius); width: 100%; max-width: 420px;
  box-shadow: var(--shadow-lg);
}
.dialog-header {
  display: flex; align-items: center; justify-content: space-between;
  padding: 16px 20px; border-bottom: 1px solid var(--color-border);
}
.dialog-header h3 {
  margin: 0; font-size: 16px; font-weight: 700;
  font-family: var(--font-handwrite);
  display: flex; align-items: center; gap: 8px;
  color: var(--color-text);
}
.close-btn {
  width: 32px; height: 32px; border: none; background: transparent;
  cursor: pointer; border-radius: 50%; display: flex;
  align-items: center; justify-content: center;
  color: var(--color-text-tertiary); transition: all 0.2s;
}
.close-btn:hover { background: var(--color-bg); color: var(--color-text); }
.dialog-body { padding: 20px; display: flex; flex-direction: column; gap: 16px; }
.dialog-hint { font-size: 13px; color: var(--color-text-secondary); margin: 0; }
.form-field label {
  display: block; font-size: 13px; font-weight: 600;
  color: var(--color-text-secondary); margin-bottom: 6px;
}
.checkbox-label {
  display: inline-flex !important; align-items: center; gap: 8px;
  cursor: pointer; font-size: 14px !important;
}
.dialog-footer {
  display: flex; justify-content: flex-end; gap: 10px;
  padding: 16px 20px; border-top: 1px solid var(--color-border);
}
.cancel-btn {
  padding: 6px 16px; border: 1px solid var(--color-border);
  background: var(--color-bg); border-radius: var(--sketch-radius-sm);
  cursor: pointer; font-size: 14px; color: var(--color-text);
  font-family: var(--font-handwrite); min-height: auto;
  transition: all 0.2s;
}
.cancel-btn:hover { border-color: var(--color-primary); color: var(--color-primary); }

.dialog-fade-enter-active, .dialog-fade-leave-active { transition: opacity 0.2s ease; }
.dialog-fade-enter-from, .dialog-fade-leave-to { opacity: 0; }
</style>
