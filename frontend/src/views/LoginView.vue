<script setup lang="ts">
import { ref, computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { useSettingsStore } from '@/stores/settings'
import { message } from 'ant-design-vue'
import { UserOutlined, LockOutlined, MailOutlined, EyeOutlined } from '@ant-design/icons-vue'
import { Sun, Moon, Monitor } from 'lucide-vue-next'

const { t } = useI18n()
const router = useRouter()
const authStore = useAuthStore()
const settingsStore = useSettingsStore()

const themeIcons = { light: Sun, dark: Moon, system: Monitor }

function cycleTheme() {
  const order: Array<'light' | 'dark' | 'system'> = ['light', 'dark', 'system']
  const idx = order.indexOf(settingsStore.theme)
  settingsStore.setTheme(order[(idx + 1) % 3])
}

function toggleLanguage() {
  settingsStore.setLanguage(settingsStore.language === 'zh-CN' ? 'en' : 'zh-CN')
}
const activeTab = ref('login')
const isLogin = computed(() => activeTab.value === 'login')
const form = ref({ email: '', password: '', confirmPassword: '', displayName: '' })

async function handleSubmit() {
  try {
    if (isLogin.value) {
      await authStore.login(form.value.email, form.value.password)
    } else {
      if (form.value.password !== form.value.confirmPassword) {
        message.error(t('auth.error.passwordMismatch'))
        return
      }
      await authStore.register(form.value.email, form.value.password, form.value.displayName)
    }
    message.success(isLogin.value ? t('auth.success.login') : t('auth.success.register'))
    router.push('/')
  } catch (error: any) {
    message.error(error.message || t('common.error.operationFailed'))
  }
}

// 游客体验
function handleGuestLogin() {
  authStore.enterDemoMode()
  message.success(t('auth.success.guestLogin'))
  router.push('/')
}
</script>

<template>
  <div class="login-page">
    <!-- 右上角：主题切换 + 语言切换 -->
    <div class="login-toolbar">
      <button class="toolbar-btn" @click="cycleTheme" :title="t('settings.theme.' + settingsStore.theme)">
        <component :is="themeIcons[settingsStore.theme]" :size="18" />
      </button>
      <button class="toolbar-btn lang-btn" @click="toggleLanguage" :title="t('settings.section.language')">
        {{ settingsStore.language === 'zh-CN' ? '中' : 'En' }}
      </button>
    </div>

    <div class="login-container">
      <div class="login-header">
        <span class="logo">🐾</span>
        <h1>Hay!Pet</h1>
        <p>{{ t('auth.subtitle') }}</p>
      </div>
      <a-card class="login-card">
        <a-tabs v-model:activeKey="activeTab" centered>
          <a-tab-pane key="login" :tab="t('auth.tab.login')" />
          <a-tab-pane key="register" :tab="t('auth.tab.register')" />
        </a-tabs>
        <a-form @finish="handleSubmit" :model="form" layout="vertical">
          <a-form-item v-if="!isLogin">
            <a-input v-model:value="form.displayName" :placeholder="t('auth.placeholder.nickname')" size="large">
              <template #prefix><UserOutlined /></template>
            </a-input>
          </a-form-item>
          <a-form-item>
            <a-input v-model:value="form.email" :placeholder="t('auth.placeholder.email')" size="large">
              <template #prefix><MailOutlined /></template>
            </a-input>
          </a-form-item>
          <a-form-item>
            <a-input-password v-model:value="form.password" :placeholder="t('auth.placeholder.password')" size="large" :autocomplete="isLogin ? 'current-password' : 'new-password'">
              <template #prefix><LockOutlined /></template>
            </a-input-password>
          </a-form-item>
          <a-form-item v-if="!isLogin">
            <a-input-password v-model:value="form.confirmPassword" :placeholder="t('auth.placeholder.confirmPassword')" size="large" autocomplete="new-password">
              <template #prefix><LockOutlined /></template>
            </a-input-password>
          </a-form-item>
          <a-form-item>
            <a-button type="primary" html-type="submit" block size="large" :loading="authStore.loading">
              {{ isLogin ? t('auth.action.login') : t('auth.action.register') }}
            </a-button>
          </a-form-item>
          <a-divider>{{ t('auth.divider.or') }}</a-divider>
          <a-form-item>
            <a-button block size="large" @click="handleGuestLogin">
              <EyeOutlined /> {{ t('auth.action.guestLogin') }}
            </a-button>
          </a-form-item>
        </a-form>
      </a-card>
    </div>
  </div>
</template>

<style scoped>
.login-page {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, var(--color-primary-bg) 0%, var(--color-warning-bg) 50%, var(--color-primary-border) 100%);
  color: var(--color-text);
  position: relative;
}

.login-toolbar {
  position: absolute;
  top: 16px;
  right: 16px;
  display: flex;
  gap: 8px;
}

.toolbar-btn {
  width: 36px;
  height: 36px;
  min-height: 36px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  cursor: pointer;
  color: var(--color-text-secondary);
  transition: all 0.2s ease;
  padding: 0;
}

.toolbar-btn:hover {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border-color: var(--color-primary);
  transform: rotate(30deg);
}

.toolbar-btn.lang-btn {
  font-size: 13px;
  font-weight: 700;
  font-family: var(--font-handwrite);
  letter-spacing: -0.5px;
}

.toolbar-btn.lang-btn:hover {
  transform: scale(1.1);
}

.login-container { width: 100%; max-width: 400px; padding: 20px; }
.login-header { text-align: center; margin-bottom: 32px; }
.logo { font-size: 48px; display: block; margin-bottom: 16px; }
.login-header h1 { font-size: 28px; font-weight: 700; color: var(--color-text); margin: 0 0 8px 0; }
.login-header p { font-size: 14px; color: var(--color-text-secondary); margin: 0; }
.login-card {
  border-radius: 16px;
  box-shadow: var(--shadow-card);
  background: var(--color-bg-elevated);
  border-color: var(--color-border);
  color: var(--color-text);
}

:deep(.ant-card-body) {
  color: var(--color-text);
}

:deep(.ant-tabs-tab) {
  color: var(--color-text-secondary);
}

:deep(.ant-tabs-tab-active .ant-tabs-tab-btn) {
  color: var(--color-primary);
}

:deep(.ant-divider-inner-text) {
  color: var(--color-text-tertiary);
}

:deep(.ant-form-item-label > label) {
  color: var(--color-text-secondary);
}

:deep(.ant-input),
:deep(.ant-input-affix-wrapper) {
  background: var(--color-bg);
  border-color: var(--color-border);
  color: var(--color-text);
}

:deep(.ant-input::placeholder) {
  color: var(--color-text-tertiary);
}

:deep(.ant-input-prefix) {
  color: var(--color-text-tertiary);
}

@media (max-width: 768px) {
  .login-toolbar {
    top: 12px;
    right: 12px;
  }
  
  .toolbar-btn {
    width: 34px;
    height: 34px;
    min-height: 34px;
  }
}
</style>
