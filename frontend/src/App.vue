<script setup lang="ts">
import { computed, onUnmounted, ref, watchEffect, watch } from 'vue'
import { theme as antdTheme } from 'ant-design-vue'
import { RefreshCw } from 'lucide-vue-next'
import { useRoute } from 'vue-router'
import zhCN from 'ant-design-vue/es/locale/zh_CN'
import enUS from 'ant-design-vue/es/locale/en_US'
import { useSettingsStore } from '@/stores/settings'
import { useI18n } from 'vue-i18n'
import { provideAccountSync } from '@/composables/useAccountSync'

const settingsStore = useSettingsStore()
const { locale, t } = useI18n()
const route = useRoute()
provideAccountSync()

const systemTheme = window.matchMedia('(prefers-color-scheme: dark)')
const systemDark = ref(systemTheme.matches)
const updateSystemTheme = (event: MediaQueryListEvent) => { systemDark.value = event.matches }
systemTheme.addEventListener('change', updateSystemTheme)
onUnmounted(() => systemTheme.removeEventListener('change', updateSystemTheme))
const isDark = computed(() => settingsStore.theme === 'dark' || (settingsStore.theme === 'system' && systemDark.value))

// Apply theme class to <html>
watchEffect(() => {
  const html = document.documentElement
  html.classList.toggle('dark', isDark.value)
  html.classList.toggle('light', !isDark.value)
})

// Apply language + html lang attribute
watchEffect(() => {
  locale.value = settingsStore.language
  document.documentElement.lang = settingsStore.language === 'en' ? 'en' : 'zh-CN'
})

// Update document title with i18n
watch(
  () => [route.meta.titleKey, locale.value],
  () => {
    const titleKey = route.meta.titleKey as string
    if (titleKey) {
      document.title = `${t(titleKey)} - Hay!Pet`
    } else {
      document.title = 'Hay!Pet'
    }
  },
  { immediate: true }
)
</script>

<template>
  <a-config-provider :locale="locale === 'en' ? enUS : zhCN"
    :theme="{ algorithm: isDark ? antdTheme.darkAlgorithm : antdTheme.defaultAlgorithm }">
    <a-alert v-if="settingsStore.error || settingsStore.pendingCount" :type="settingsStore.error ? 'error' : 'info'" show-icon role="alert"
      data-testid="settings-sync-error" :message="settingsStore.error || t('settings.sync.pending', { count: settingsStore.pendingCount })"
      :description="settingsStore.error && settingsStore.pendingCount ? t('settings.sync.pending', { count: settingsStore.pendingCount }) : undefined">
      <template #action>
        <a-button data-testid="settings-sync-retry" :aria-label="t('settings.sync.retry')"
          :loading="settingsStore.loading || settingsStore.saving" @click="settingsStore.retryPending()">
          <template #icon><RefreshCw :size="16" /></template>
          {{ t('settings.sync.retry') }}
        </a-button>
      </template>
    </a-alert>
    <router-view />
  </a-config-provider>
</template>
