<script setup lang="ts">
import { ref, computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { useSettingsStore } from '@/stores/settings'
import { message } from 'ant-design-vue'
import {
  Mail, Lock, User, Eye, Sun, Moon, Monitor,
  PawPrint, Cat, Dog, Bird, Rabbit, Fish,
} from 'lucide-vue-next'

const { t } = useI18n()
const router = useRouter()
const authStore = useAuthStore()
const settingsStore = useSettingsStore()

const themeIcons = { light: Sun, dark: Moon, system: Monitor }

function getThemeIcon(theme: string) {
  return themeIcons[theme as keyof typeof themeIcons] || Monitor
}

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

// 游客模式
const showGuestInput = ref(false)
const guestName = ref('')

function handleGuestClick() {
  showGuestInput.value = true
  guestName.value = ''
}

function handleGuestConfirm() {
  if (!guestName.value.trim()) return
  authStore.enterDemoMode(guestName.value.trim())
  message.success(t('auth.success.guestLogin'))
  router.push('/')
}

function handleGuestCancel() {
  showGuestInput.value = false
  guestName.value = ''
}

async function handleSubmit() {
  try {
    if (isLogin.value) {
      await authStore.login(form.value.email, form.value.password)
    } else {
      if (form.value.password !== form.value.confirmPassword) {
        message.error(t('auth.error.passwordMismatch'))
        return
      }
      await authStore.register(form.value.displayName, form.value.email, form.value.password)
    }
    message.success(isLogin.value ? t('auth.success.login') : t('auth.success.register'))
    router.push('/')
  } catch (error: any) {
    message.error(error.message || t('common.error.operationFailed'))
  }
}
</script>

<template>
  <div class="login-page">
    <div class="bg-canvas">
      <div class="blob blob-1"></div>
      <div class="blob blob-2"></div>
      <div class="blob blob-3"></div>

      <div class="pet-bg pet-cat"><Cat :size="120" /></div>
      <div class="pet-bg pet-dog"><Dog :size="160" /></div>
      <div class="pet-bg pet-bird"><Bird :size="80" /></div>
      <div class="pet-bg pet-rabbit"><Rabbit :size="100" /></div>
      <div class="pet-bg pet-fish"><Fish :size="70" /></div>
    </div>

    <div class="toolbar">
      <button class="tb-btn" @click="cycleTheme" :title="t('settings.theme.' + settingsStore.theme)">
        <component :is="getThemeIcon(settingsStore.theme)" :size="17" />
      </button>
      <button class="tb-btn tb-lang" @click="toggleLanguage" :title="t('settings.section.language')">
        {{ settingsStore.language === 'zh-CN' ? '中' : 'En' }}
      </button>
    </div>

    <div class="login-container">
      <div class="brand">
        <div class="brand-badge">
          <div class="badge-glow"></div>
          <PawPrint :size="34" :stroke-width="1.5" />
        </div>
        <h1>Hay!Pet</h1>
        <p>{{ t('auth.subtitle') }}</p>
      </div>

      <div class="auth-card">
        <div class="card-accent"></div>

        <div class="tab-bar">
          <button class="tab-pill" :class="{ active: activeTab === 'login' }" @click="activeTab = 'login'">
            <PawPrint :size="14" />
            <span>{{ t('auth.tab.login') }}</span>
          </button>
          <button class="tab-pill" :class="{ active: activeTab === 'register' }" @click="activeTab = 'register'">
            <User :size="14" />
            <span>{{ t('auth.tab.register') }}</span>
          </button>
        </div>

        <a-form @finish="handleSubmit" :model="form" layout="vertical">
          <div class="extra-fields" :class="{ visible: !isLogin }">
            <a-form-item name="displayName">
              <a-input v-model:value="form.displayName" :placeholder="t('auth.placeholder.nickname')" size="large">
                <template #prefix><User :size="16" /></template>
              </a-input>
            </a-form-item>
            <a-form-item name="confirmPassword">
              <a-input-password v-model:value="form.confirmPassword" :placeholder="t('auth.placeholder.confirmPassword')" size="large" autocomplete="new-password">
                <template #prefix><Lock :size="16" /></template>
              </a-input-password>
            </a-form-item>
          </div>

          <a-form-item name="email">
            <a-input v-model:value="form.email" type="email" :placeholder="t('auth.placeholder.email')" size="large" autocomplete="username">
              <template #prefix><Mail :size="16" /></template>
            </a-input>
          </a-form-item>

          <a-form-item name="password">
            <a-input-password v-model:value="form.password" :placeholder="t('auth.placeholder.password')" size="large" :autocomplete="isLogin ? 'current-password' : 'new-password'">
              <template #prefix><Lock :size="16" /></template>
            </a-input-password>
          </a-form-item>

          <a-form-item class="form-submit-row">
            <a-button type="primary" html-type="submit" block size="large" :loading="authStore.loading">
              {{ isLogin ? t('auth.action.login') : t('auth.action.register') }}
            </a-button>
          </a-form-item>
        </a-form>

        <div class="guest-row">
          <span class="guest-line"></span>
          <button class="guest-link" @click="handleGuestClick">
            <Eye :size="15" />
            <span>{{ t('auth.action.guestLogin') }}</span>
          </button>
          <span class="guest-line"></span>
        </div>

        <Transition name="guest-expand">
          <div v-if="showGuestInput" class="guest-input-row">
            <a-input
              v-model:value="guestName"
              :placeholder="t('auth.placeholder.guestName')"
              size="large"
              @keyup.enter="handleGuestConfirm"
            >
              <template #prefix><User :size="16" /></template>
            </a-input>
            <div class="guest-input-actions">
              <button class="guest-cancel-btn" @click="handleGuestCancel">
                {{ t('common.action.cancel') }}
              </button>
              <a-button type="primary" @click="handleGuestConfirm" :disabled="!guestName.trim()">
                {{ t('auth.action.enterDemo') }}
              </a-button>
            </div>
          </div>
        </Transition>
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

/* ========== Background canvas ========== */
.bg-canvas {
  position: fixed;
  inset: 0;
  pointer-events: none;
  z-index: 0;
}

.blob {
  position: absolute;
  border-radius: 50%;
  filter: blur(80px);
  will-change: transform;
}

.blob-1 {
  width: 600px;
  height: 600px;
  top: -15%;
  right: -10%;
  background: radial-gradient(circle, var(--color-primary) 0%, transparent 70%);
  opacity: var(--blob-primary-opacity);
  animation: blobDrift 20s ease-in-out infinite;
}

.blob-2 {
  width: 500px;
  height: 500px;
  bottom: -10%;
  left: -8%;
  background: radial-gradient(circle, var(--color-secondary) 0%, transparent 70%);
  opacity: var(--blob-secondary-opacity);
  animation: blobDrift 25s ease-in-out infinite reverse;
}

.blob-3 {
  width: 400px;
  height: 400px;
  top: 40%;
  left: 50%;
  transform: translate(-50%, -50%);
  background: radial-gradient(circle, var(--color-warning) 0%, transparent 70%);
  opacity: var(--blob-warning-opacity);
  animation: blobDrift 18s ease-in-out infinite 2s;
}

.pet-bg {
  position: absolute;
  color: var(--color-primary);
  opacity: var(--pet-silhouette-opacity);
  transition: opacity 0.3s;
}

.pet-cat { top: 10%; left: 5%; transform: rotate(-10deg); }
.pet-dog { bottom: 8%; right: 4%; transform: rotate(15deg); }
.pet-bird { top: 25%; right: 12%; transform: rotate(-5deg); }
.pet-rabbit { bottom: 20%; left: 8%; transform: rotate(8deg); }
.pet-fish { top: 60%; right: 6%; transform: rotate(-15deg); }

/* ========== Toolbar ========== */
.toolbar {
  position: fixed;
  top: 20px;
  right: 20px;
  display: flex;
  gap: 10px;
  z-index: 10;
}

.tb-btn {
  width: 38px;
  height: 38px;
  min-height: 38px;
  border-radius: 19px;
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

.tb-btn:hover {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border-color: var(--color-primary);
  transform: translateY(-2px) scale(1.08);
}

.tb-btn:active {
  transform: translateY(0) scale(0.96);
}

.tb-lang {
  width: auto;
  padding: 0 12px;
  font-size: 13px;
  font-weight: 700;
  font-family: var(--font-handwrite);
  letter-spacing: -0.5px;
}

/* ========== Container ========== */
.login-container {
  width: 100%;
  max-width: 400px;
  padding: 20px;
  position: relative;
  z-index: 1;
}

/* ========== Brand ========== */
.brand {
  text-align: center;
  margin-bottom: 32px;
}

.brand-badge {
  position: relative;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 68px;
  height: 68px;
  border-radius: var(--sketch-radius);
  background: linear-gradient(135deg, var(--color-primary-bg) 0%, var(--color-warning-bg) 100%);
  border: 2px solid var(--color-primary-border);
  margin-bottom: 18px;
  color: var(--color-primary);
  animation: badgeFloat 4s ease-in-out infinite;
}

.badge-glow {
  position: absolute;
  inset: -4px;
  border-radius: inherit;
  background: radial-gradient(circle at 50% 50%, var(--color-primary) 0%, transparent 60%);
  opacity: 0.15;
  z-index: -1;
}

.brand h1 {
  font-size: 32px;
  font-weight: 800;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  margin: 0 0 6px 0;
  letter-spacing: 1.5px;
}

.brand p {
  font-size: 14px;
  color: var(--color-text-secondary);
  margin: 0;
}

/* ========== Auth card ========== */
.auth-card {
  position: relative;
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  padding: var(--space-lg) var(--space-xl) var(--space-xl);
  box-shadow: var(--shadow-card);
  overflow: hidden;
}

.card-accent {
  position: absolute;
  top: -1px;
  left: 50%;
  transform: translateX(-50%);
  width: 60px;
  height: 4px;
  border-radius: 0 0 4px 4px;
  background: linear-gradient(90deg, var(--color-primary), var(--color-secondary));
  opacity: 0.5;
}

/* ========== Tabs ========== */
.tab-bar {
  display: flex;
  gap: 6px;
  padding: 5px;
  background: var(--color-bg);
  border-radius: var(--sketch-radius-sm);
  margin-bottom: var(--space-lg);
}

.tab-pill {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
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

.tab-pill:hover {
  color: var(--color-text);
  background: var(--color-primary-bg);
}

.tab-pill:hover :deep(svg) {
  animation: iconWiggle 0.45s var(--ease-bounce);
}

.tab-pill.active {
  background: var(--color-bg-elevated);
  color: var(--color-primary);
  box-shadow: 0 0 0 1px var(--color-primary-border), var(--shadow-sm);
}

/* ========== Form overrides ========== */
:deep(.ant-form-item) {
  margin-bottom: var(--space-md);
}

:deep(.ant-form-item:last-child) {
  margin-bottom: 0;
}

:deep(.ant-input),
:deep(.ant-input-affix-wrapper) {
  background: var(--color-bg) !important;
  border: 2px solid var(--color-border) !important;
  border-radius: var(--sketch-radius-sm) !important;
  color: var(--color-text) !important;
  font-size: 15px;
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
  box-shadow: 0 0 0 3px var(--color-primary-bg), var(--sketch-shadow) !important;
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

:deep(.ant-input-affix-wrapper > .ant-input-password-icon) {
  color: var(--color-text-tertiary);
}

:deep(.ant-input-affix-wrapper > .ant-input-password-icon:hover) {
  color: var(--color-primary);
}

:deep(.ant-btn-primary:hover) {
  transform: translateY(-1px) !important;
  box-shadow: 0 4px 16px var(--color-primary) !important;
}

:deep(.ant-btn-primary:active) {
  transform: translateY(0) !important;
}

.form-submit-row {
  margin-top: var(--space-md);
}

/* ========== Guest row ========== */
.guest-row {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-top: var(--space-lg);
}

.guest-line {
  flex: 1;
  height: 1px;
  background: var(--color-border);
}

.guest-link {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 6px 12px;
  border: none;
  background: transparent;
  cursor: pointer;
  color: var(--color-text-tertiary);
  font-size: 13px;
  font-weight: 600;
  font-family: var(--font-handwrite);
  transition: all var(--duration-fast) var(--ease-out);
  white-space: nowrap;
  min-height: auto;
  border-radius: 6px;
}

.guest-link:hover {
  color: var(--color-primary);
  background: var(--color-primary-bg);
  transform: translateY(-1px);
}

.guest-link:hover :deep(svg) {
  animation: iconWiggle 0.45s var(--ease-bounce);
}

.guest-link:active {
  transform: scale(0.96);
}

/* ========== Guest input ========== */
.guest-input-row {
  margin-top: var(--space-md);
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
}

.guest-input-actions {
  display: flex;
  justify-content: flex-end;
  gap: var(--space-sm);
}

.guest-cancel-btn {
  padding: 4px 12px;
  border: none;
  background: transparent;
  color: var(--color-text-tertiary);
  font-size: 13px;
  font-family: var(--font-handwrite);
  cursor: pointer;
  border-radius: var(--sketch-radius-sm);
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.guest-cancel-btn:hover {
  color: var(--color-text);
  background: var(--color-bg);
}

.guest-expand-enter-active,
.guest-expand-leave-active {
  transition: all 0.25s ease;
  overflow: hidden;
}

.guest-expand-enter-from,
.guest-expand-leave-to {
  opacity: 0;
  max-height: 0;
  margin-top: 0;
}

.guest-expand-enter-to,
.guest-expand-leave-from {
  opacity: 1;
  max-height: 120px;
}

/* ========== Extra fields expansion ========== */
.extra-fields {
  overflow: hidden;
  max-height: 0;
  opacity: 0;
  transition: max-height 0.35s ease, opacity 0.25s ease, margin-bottom 0.3s ease;
  margin-bottom: 0;
}

.extra-fields.visible {
  max-height: 200px;
  opacity: 1;
  margin-bottom: var(--space-md);
}

/* ========== Animations ========== */
@keyframes badgeFloat {
  0%, 100% { transform: translateY(0); }
  50% { transform: translateY(-5px); }
}

@keyframes blobDrift {
  0%, 100% { transform: translate(0, 0); }
  33% { transform: translate(30px, -20px); }
  66% { transform: translate(-20px, 15px); }
}

@keyframes iconWiggle {
  0%, 100% { transform: rotate(0deg) scale(1); }
  25% { transform: rotate(-10deg) scale(1.1); }
  75% { transform: rotate(10deg) scale(1.1); }
}

/* ========== Animations ========== */

/* ========== Mobile ========== */
@media (max-width: 768px) {
  .pet-bg { display: none; }
  .blob-3 { display: none; }

  .toolbar {
    top: 12px;
    right: 12px;
  }

  .tb-btn {
    width: 34px;
    height: 34px;
    min-height: 34px;
  }

  .tb-lang {
    height: 34px;
    min-height: 34px;
    padding: 0 10px;
    font-size: 12px;
  }

  .auth-card {
    padding: var(--space-md) var(--space-md) var(--space-lg);
  }

  .brand {
    margin-bottom: 28px;
  }

  .brand-badge {
    width: 60px;
    height: 60px;
    margin-bottom: 14px;
  }

  .brand h1 {
    font-size: 28px;
  }
}
</style>
