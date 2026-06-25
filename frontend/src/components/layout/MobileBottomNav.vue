<script setup lang="ts">
import { computed } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useI18n } from 'vue-i18n'
import {
  Home,
  FileText,
  BarChart3,
  PlusCircle,
  Lightbulb,
  Image,
  Bell,
} from 'lucide-vue-next'
import { useRecordForm } from '@/composables/useRecordForm'

const { t } = useI18n()
const router = useRouter()
const route = useRoute()
const currentPath = computed(() => route.path)
const { openForm } = useRecordForm()

const tabs = computed(() => [
  { path: '/home', label: t('nav.home'), icon: Home },
  { path: '/profile', label: t('nav.profile'), icon: FileText },
  { path: '/details', label: t('nav.details'), icon: BarChart3 },
  { path: '__record__', label: t('nav.record'), icon: PlusCircle, isAction: true },
  { path: '/insights', label: t('nav.insights'), icon: Lightbulb },
  { path: '/photos', label: t('nav.photos'), icon: Image },
  { path: '/reminders', label: t('nav.reminders'), icon: Bell },
])

function handleTabClick(tab: { path: string; label: string; icon: any; isAction?: boolean }) {
  if (tab.isAction) {
    openForm('weight')
  } else {
    router.push(tab.path)
  }
}
</script>

<template>
  <nav class="bottom-nav">
    <button
      v-for="tab in tabs"
      :key="tab.path"
      class="tab-item al-icon-wrapper"
      :class="{ active: tab.isAction ? false : currentPath === tab.path, 'is-record': tab.isAction }"
      @click="handleTabClick(tab)"
    >
      <component :is="tab.icon" class="tab-icon" :size="22" />
      <span class="tab-label">{{ tab.label }}</span>
    </button>
  </nav>
</template>

<style scoped>
.bottom-nav {
  display: none;
  position: fixed;
  bottom: 16px;
  left: 50%;
  transform: translateX(-50%);
  z-index: 100;
  background: rgba(255, 255, 255, 0.92);
  backdrop-filter: blur(16px);
  border-radius: 24px;
  padding: 6px 8px calc(6px + env(safe-area-inset-bottom));
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.12), 0 0 0 1px rgba(0, 0, 0, 0.04);
}

.tab-item {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 2px;
  width: 44px;
  height: 48px;
  border: none;
  background: none;
  cursor: pointer;
  color: var(--color-text-tertiary, #b2bec3);
  transition: all 0.2s ease;
  border-radius: 14px;
  padding: 0;
  flex-shrink: 0;
}

.tab-item:active {
  transform: scale(0.92);
}

.tab-item.active {
  color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
}

.tab-item.is-record {
  color: var(--color-primary, #ff8c42);
  position: relative;
  top: -4px;
}

.tab-item.is-record .tab-icon {
  width: 40px;
  height: 40px;
  background: var(--color-primary, #ff8c42);
  color: white;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  box-shadow: 0 4px 12px rgba(255, 140, 66, 0.4);
}

.tab-item.is-record:active .tab-icon {
  transform: scale(0.92);
}

.tab-icon {
  transition: transform 0.2s ease;
  flex-shrink: 0;
}

.tab-item.active .tab-icon {
  transform: scale(1.05);
}

.tab-label {
  font-size: 9px;
  font-weight: 600;
  line-height: 1;
}

@media (max-width: 768px) {
  .bottom-nav {
    display: flex;
    gap: 0;
  }
}
</style>
