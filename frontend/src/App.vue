<script setup lang="ts">
import { watchEffect, watch } from 'vue'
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

// Apply theme class to <html>
watchEffect(() => {
  const html = document.documentElement
  const theme = settingsStore.theme
  if (theme === 'dark') {
    html.classList.add('dark')
    html.classList.remove('light')
  } else if (theme === 'light') {
    html.classList.add('light')
    html.classList.remove('dark')
  } else {
    // system
    const prefersDark = window.matchMedia('(prefers-color-scheme: dark)').matches
    html.classList.toggle('dark', prefersDark)
    html.classList.toggle('light', !prefersDark)
  }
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
  <a-config-provider :locale="locale === 'en' ? enUS : zhCN">
    <router-view />
  </a-config-provider>
</template>
