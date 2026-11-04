<script setup lang="ts">
import { ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { authApi } from '@/api/auth'
import { message } from 'ant-design-vue'
import { Lock, X } from 'lucide-vue-next'

const { t } = useI18n()
const router = useRouter()
const authStore = useAuthStore()
const visible = defineModel<boolean>('visible', { default: false })

const form = ref({
  oldPassword: '',
  newPassword: '',
  confirmPassword: '',
})
const loading = ref(false)
const error = ref('')

function handleClose() {
  if (loading.value) return
  visible.value = false
  form.value = { oldPassword: '', newPassword: '', confirmPassword: '' }
  error.value = ''
}

async function handleSubmit() {
  if (loading.value) return
  error.value = ''

  if (!form.value.oldPassword) {
    error.value = t('account.error.oldPasswordRequired')
    return
  }
  if (form.value.newPassword.length < 6) {
    error.value = t('account.error.passwordTooShort')
    return
  }
  if (form.value.newPassword !== form.value.confirmPassword) {
    error.value = t('account.error.passwordMismatch')
    return
  }

  loading.value = true
  try {
    await authApi.changePassword({
      old_password: form.value.oldPassword,
      new_password: form.value.newPassword,
    })
    message.success(t('account.success.passwordChangedSignIn'))
    authStore.logout()
    loading.value = false
    handleClose()
    await router.replace('/login')
  } catch (err: any) {
    error.value = err.response?.data?.detail || t('common.error.operationFailed')
  } finally {
    loading.value = false
  }
}
</script>

<template>
  <Teleport to="body">
    <Transition name="dialog-fade">
      <div v-if="visible" class="dialog-overlay" @click.self="handleClose">
        <div class="dialog-panel">
          <div class="dialog-header">
            <h3><Lock :size="18" /> {{ t('account.changePassword') }}</h3>
            <button class="close-btn" :disabled="loading" @click="handleClose"><X :size="18" /></button>
          </div>

          <div class="dialog-body">
            <p class="password-warning">{{ t('account.hint.passwordRevokesSessions') }}</p>
            <div class="form-field">
              <label>{{ t('account.field.oldPassword') }}</label>
              <a-input-password v-model:value="form.oldPassword" :disabled="loading" :placeholder="t('account.placeholder.oldPassword')" size="large" />
            </div>
            <div class="form-field">
              <label>{{ t('account.field.newPassword') }}</label>
              <a-input-password v-model:value="form.newPassword" :disabled="loading" :placeholder="t('account.placeholder.newPassword')" size="large" />
            </div>
            <div class="form-field">
              <label>{{ t('account.field.confirmPassword') }}</label>
              <a-input-password v-model:value="form.confirmPassword" :disabled="loading" :placeholder="t('account.placeholder.confirmNewPassword')" size="large" @keyup.enter="handleSubmit" />
            </div>
            <p v-if="error" class="error-text">{{ error }}</p>
          </div>

          <div class="dialog-footer">
            <button class="cancel-btn" :disabled="loading" @click="handleClose">{{ t('common.action.cancel') }}</button>
            <a-button type="primary" :loading="loading" @click="handleSubmit">
              {{ t('account.action.changePassword') }}
            </a-button>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.dialog-overlay {
  position: fixed; inset: 0; z-index: 1000;
  background: rgba(0,0,0,0.5); display: flex;
  align-items: center; justify-content: center;
  padding: 20px;
}
.dialog-panel {
  background: var(--color-bg-elevated);
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius);
  width: 100%; max-width: 420px;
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
  color: var(--color-text-tertiary);
  transition: all 0.2s;
}
.close-btn:hover { background: var(--color-bg); color: var(--color-text); }
.dialog-body { padding: 20px; display: flex; flex-direction: column; gap: 16px; }
.form-field label {
  display: block; font-size: 13px; font-weight: 600;
  color: var(--color-text-secondary); margin-bottom: 6px;
}
.error-text { color: var(--color-error); font-size: 13px; margin: 0; }
.password-warning { color: var(--color-text-secondary); font-size: 13px; margin: 0; }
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
