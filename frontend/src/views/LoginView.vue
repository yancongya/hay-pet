<script setup lang="ts">
import { ref, computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { useSettingsStore } from '@/stores/settings'
import { message } from 'ant-design-vue'
import { Mail, Lock, User, Eye } from 'lucide-vue-next'
import { Sun, Moon, Monitor, PawPrint } from 'lucide-vue-next'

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

function handleGuestLogin() {
  authStore.enterDemoMode()
  message.success(t('auth.success.guestLogin'))
  router.push('/')
}
</script>

<template>
  <div class="login-page">
    <div class="login-bg-decor">
      <svg class="decor-paw decor-paw-1" viewBox="0 0 100 100" fill="none">
        <path d="M50 10C55 10 65 18 65 28C65 38 55 46 50 46C45 46 35 38 35 28C35 18 45 10 50 10Z" fill="currentColor" opacity="0.06" />
        <ellipse cx="32" cy="38" rx="8" ry="10" fill="currentColor" opacity="0.06" />
        <ellipse cx="68" cy="38" rx="8" ry="10" fill="currentColor" opacity="0.06" />
        <ellipse cx="26" cy="58" rx="7" ry="9" fill="currentColor" opacity="0.06" />
        <ellipse cx="74" cy="58" rx="7" ry="9" fill="currentColor" opacity="0.06" />
      </svg>
      <svg class="decor-paw decor-paw-2" viewBox="0 0 100 100" fill="none">
        <path d="M50 10C55 10 65 18 65 28C65 38 55 46 50 46C45 46 35 38 35 28C35 18 45 10 50 10Z" fill="currentColor" opacity="0.04" />
        <ellipse cx="32" cy="38" rx="8" ry="10" fill="currentColor" opacity="0.04" />
        <ellipse cx="68" cy="38" rx="8" ry="10" fill="currentColor" opacity="0.04" />
        <ellipse cx="26" cy="58" rx="7" ry="9" fill="currentColor" opacity="0.04" />
        <ellipse cx="74" cy="58" rx="7" ry="9" fill="currentColor" opacity="0.04" />
      </svg>
      <svg class="decor-paw decor-paw-3" viewBox="0 0 100 100" fill="none">
        <path d="M50 10C55 10 65 18 65 28C65 38 55 46 50 46C45 46 35 38 35 28C35 18 45 10 50 10Z" fill="currentColor" opacity="0.05" />
        <ellipse cx="32" cy="38" rx="8" ry="10" fill="currentColor" opacity="0.05" />
        <ellipse cx="68" cy="38" rx="8" ry="10" fill="currentColor" opacity="0.05" />
        <ellipse cx="26" cy="58" rx="7" ry="9" fill="currentColor" opacity="0.05" />
        <ellipse cx="74" cy="58" rx="7" ry="9" fill="currentColor" opacity="0.05" />
      </svg>
      <svg class="decor-paw decor-paw-4" viewBox="0 0 100 100" fill="none">
        <path d="M50 10C55 10 65 18 65 28C65 38 55 46 50 46C45 46 35 38 35 28C35 18 45 10 50 10Z" fill="currentColor" opacity="0.04" />
        <ellipse cx="32" cy="38" rx="8" ry="10" fill="currentColor" opacity="0.04" />
        <ellipse cx="68" cy="38" rx="8" ry="10" fill="currentColor" opacity="0.04" />
        <ellipse cx="26" cy="58" rx="7" ry="9" fill="currentColor" opacity="0.04" />
        <ellipse cx="74" cy="58" rx="7" ry="9" fill="currentColor" opacity="0.04" />
      </svg>
    </div>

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
        <div class="logo-wrap">
          <PawPrint class="logo-icon" :size="40" :stroke-width="1.5" />
        </div>
        <h1>Hay!Pet</h1>
        <p>{{ t('auth.subtitle') }}</p>
      </div>

      <div class="login-card">
        <div class="card-tabs">
          <button class="tab-btn" :class="{ active: activeTab === 'login' }" @click="activeTab = 'login'">
            {{ t('auth.tab.login') }}
          </button>
          <button class="tab-btn" :class="{ active: activeTab === 'register' }" @click="activeTab = 'register'">
            {{ t('auth.tab.register') }}
          </button>
        </div>

        <a-form @finish="handleSubmit" :model="form" layout="vertical">
          <Transition name="fade">
            <a-form-item v-if="!isLogin" name="displayName">
              <a-input v-model:value="form.displayName" :placeholder="t('auth.placeholder.nickname')" size="large">
                <template #prefix><User :size="16" /></template>
              </a-input>
            </a-form-item>
          </Transition>
          <a-form-item name="email">
            <a-input v-model:value="form.email" :placeholder="t('auth.placeholder.email')" size="large">
              <template #prefix><Mail :size="16" /></template>
            </a-input>
          </a-form-item>
          <a-form-item name="password">
            <a-input-password v-model:value="form.password" :placeholder="t('auth.placeholder.password')" size="large" :autocomplete="isLogin ? 'current-password' : 'new-password'">
              <template #prefix><Lock :size="16" /></template>
            </a-input-password>
          </a-form-item>
          <Transition name="fade">
            <a-form-item v-if="!isLogin" name="confirmPassword">
              <a-input-password v-model:value="form.confirmPassword" :placeholder="t('auth.placeholder.confirmPassword')" size="large" autocomplete="new-password">
                <template #prefix><Lock :size="16" /></template>
              </a-input-password>
            </a-form-item>
          </Transition>
          <a-form-item>
            <a-button type="primary" html-type="submit" block size="large" :loading="authStore.loading" class="submit-btn">
              {{ isLogin ? t('auth.action.login') : t('auth.action.register') }}
            </a-button>
          </a-form-item>
        </a-form>

        <div class="card-divider">
          <span class="divider-line"></span>
          <span class="divider-text">{{ t('auth.divider.or') }}</span>
          <span class="divider-line"></span>
        </div>

        <button class="guest-btn" @click="handleGuestLogin">
          <Eye :size="16" />
          <span>{{ t('auth.action.guestLogin') }}</span>
        </button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.login-page {
  min-height: 100dvh;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-bg);
  color: var(--color-text);
  position: relative;
  overflow: hidden;
}

.login-bg-decor {
  position: fixed;
  inset: 0;
  pointer-events: none;
  z-index: 0;
  color: var(--color-primary);
}

.decor-paw {
  position: absolute;
  width: 120px;
  height: 120px;
}

.decor-paw-1 { top: 8%; left: 6%; transform: rotate(-15deg); }
.decor-paw-2 { top: 15%; right: 8%; transform: rotate(25deg); }
.decor-paw-3 { bottom: 12%; left: 10%; transform: rotate(10deg); }
.decor-paw-4 { bottom: 8%; right: 6%; transform: rotate(-20deg); }

.login-toolbar {
  position: fixed;
  top: 20px;
  right: 20px;
  display: flex;
  gap: 10px;
  z-index: 10;
}

.toolbar-btn {
  width: 38px;
  height: 38px;
  min-height: 38px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  cursor: pointer;
  color: var(--color-text-secondary);
  transition: all var(--duration-fast) var(--ease-out);
  padding: 0;
  box-shadow: var(--shadow-sm);
}

.toolbar-btn:hover {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border-color: var(--color-primary);
  transform: rotate(30deg);
  box-shadow: var(--sketch-shadow);
}

.toolbar-btn.lang-btn {
  width: auto;
  padding: 0 10px;
  border-radius: 19px;
  font-size: 13px;
  font-weight: 700;
  font-family: var(--font-handwrite);
  letter-spacing: -0.5px;
}

.toolbar-btn.lang-btn:hover {
  transform: scale(1.1);
}

.login-container {
  width: 100%;
  max-width: 420px;
  padding: 20px;
  position: relative;
  z-index: 1;
}

.login-header {
  text-align: center;
  margin-bottom: 36px;
}

.logo-wrap {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 72px;
  height: 72px;
  border-radius: var(--sketch-radius);
  background: linear-gradient(135deg, var(--color-primary-bg), var(--color-warning-bg));
  border: 2px solid var(--color-primary-border);
  margin-bottom: 20px;
  animation: float 3s ease-in-out infinite;
}

.logo-icon {
  color: var(--color-primary);
}

.login-header h1 {
  font-size: 30px;
  font-weight: 800;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  margin: 0 0 8px 0;
  letter-spacing: 1px;
}

.login-header p {
  font-size: 14px;
  color: var(--color-text-secondary);
  margin: 0;
}

.login-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  padding: var(--space-lg) var(--space-xl) var(--space-xl);
  box-shadow: var(--shadow-card);
}

.card-tabs {
  display: flex;
  gap: 4px;
  padding: 4px;
  background: var(--color-bg);
  border-radius: var(--sketch-radius-sm);
  margin-bottom: var(--space-lg);
}

.tab-btn {
  flex: 1;
  padding: 10px 16px;
  border: none;
  border-radius: var(--sketch-radius-sm);
  font-size: 14px;
  font-weight: 700;
  font-family: var(--font-handwrite);
  color: var(--color-text-secondary);
  background: transparent;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.tab-btn:hover {
  color: var(--color-text);
}

.tab-btn.active {
  background: var(--color-bg-elevated);
  color: var(--color-primary);
  box-shadow: var(--shadow-sm);
}

:deep(.ant-form-item) {
  margin-bottom: var(--space-md);
}

:deep(.ant-input),
:deep(.ant-input-affix-wrapper) {
  background: var(--color-bg) !important;
  border: 2px solid var(--color-border) !important;
  border-radius: var(--sketch-radius-sm) !important;
  color: var(--color-text) !important;
  font-family: var(--font-family);
  transition: all var(--duration-fast) var(--ease-out) !important;
  box-shadow: none !important;
}

:deep(.ant-input-affix-wrapper:hover),
:deep(.ant-input:hover) {
  border-color: var(--color-primary-border) !important;
}

:deep(.ant-input-affix-wrapper-focused),
:deep(.ant-input:focus) {
  border-color: var(--color-primary) !important;
  box-shadow: 0 0 0 3px var(--color-primary-bg) !important;
}

:deep(.ant-input::placeholder) {
  color: var(--color-text-tertiary) !important;
}

:deep(.ant-input-prefix) {
  color: var(--color-text-tertiary);
  margin-inline-end: 10px;
}

:deep(.ant-input-password) {
  background: var(--color-bg) !important;
}

.submit-btn {
  height: 46px !important;
  border-radius: var(--sketch-radius-sm) !important;
  font-size: 16px !important;
  font-weight: 700 !important;
  font-family: var(--font-handwrite) !important;
  letter-spacing: 0.5px;
}

.card-divider {
  display: flex;
  align-items: center;
  gap: 12px;
  margin: var(--space-lg) 0;
}

.divider-line {
  flex: 1;
  height: 1px;
  background: var(--color-border);
}

.divider-text {
  font-size: 12px;
  color: var(--color-text-tertiary);
  white-space: nowrap;
  font-family: var(--font-handwrite);
}

.guest-btn {
  width: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 11px 16px;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-border);
  background: transparent;
  cursor: pointer;
  color: var(--color-text-secondary);
  font-size: 14px;
  font-weight: 600;
  font-family: var(--font-handwrite);
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.guest-btn:hover {
  border-color: var(--color-primary-border);
  background: var(--color-primary-bg);
  color: var(--color-primary);
  box-shadow: var(--sketch-shadow);
}

.guest-btn:active {
  transform: scale(0.98);
}

/* fade transition for nickname/confirm fields */
.fade-enter-active,
.fade-leave-active {
  transition: all 0.25s var(--ease-out);
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
  transform: translateY(-8px);
}

@keyframes float {
  0%, 100% { transform: translateY(0); }
  50% { transform: translateY(-6px); }
}

@media (max-width: 768px) {
  .decor-paw { display: none; }

  .login-toolbar {
    top: 12px;
    right: 12px;
  }

  .toolbar-btn {
    width: 34px;
    height: 34px;
    min-height: 34px;
  }

  .toolbar-btn.lang-btn {
    width: auto;
    height: 34px;
    min-height: 34px;
    font-size: 12px;
  }

  .login-card {
    padding: var(--space-md) var(--space-md) var(--space-lg);
  }

  .login-header {
    margin-bottom: 28px;
  }

  .logo-wrap {
    width: 60px;
    height: 60px;
    margin-bottom: 16px;
  }
}
</style>
