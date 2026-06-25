<script setup lang="ts">
import { watchEffect } from 'vue'
import zhCN from 'ant-design-vue/es/locale/zh_CN'
import enUS from 'ant-design-vue/es/locale/en_US'
import { useSettingsStore } from '@/stores/settings'
import { useI18n } from 'vue-i18n'

const settingsStore = useSettingsStore()
const { locale } = useI18n()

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

// Apply language
watchEffect(() => {
  const lang = localStorage.getItem('language') || 'zh-CN'
  locale.value = lang
})
</script>

<template>
  <a-config-provider :locale="locale === 'en' ? enUS : zhCN">
    <router-view />
  </a-config-provider>
</template>
