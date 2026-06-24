<script setup lang="ts">
import { computed } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import {
  Home,
  FileText,
  BarChart3,
  Lightbulb,
  Bell,
  Settings,
} from 'lucide-vue-next'

const router = useRouter()
const route = useRoute()
const currentPath = computed(() => route.path)

const tabs = [
  { path: '/home', label: '概览', icon: Home },
  { path: '/profile', label: '档案', icon: FileText },
  { path: '/details', label: '明细', icon: BarChart3 },
  { path: '/insights', label: '洞察', icon: Lightbulb },
  { path: '/reminders', label: '提醒', icon: Bell },
  { path: '/settings', label: '设置', icon: Settings },
]

function navigateTo(path: string) {
  router.push(path)
}
</script>

<template>
  <nav class="bottom-nav">
    <button
      v-for="tab in tabs"
      :key="tab.path"
      class="tab-item al-icon-wrapper"
      :class="{ active: currentPath === tab.path }"
      @click="navigateTo(tab.path)"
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
  bottom: 0;
  left: 0;
  right: 0;
  z-index: 100;
  background: rgba(255, 255, 255, 0.95);
  backdrop-filter: blur(10px);
  border-top: 2px solid var(--color-border, #f0ebe3);
  box-shadow: 0 -1px 0 rgba(255, 140, 66, 0.08);
  padding-bottom: env(safe-area-inset-bottom);
  padding: 6px 0 calc(6px + env(safe-area-inset-bottom));
}

.tab-item {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
  padding: 8px 0;
  border: none;
  background: none;
  cursor: pointer;
  color: var(--color-text-tertiary, #b2bec3);
  transition: all 0.2s cubic-bezier(0.68, -0.55, 0.265, 1.55);
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  margin: 0 4px;
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
  border: 2px solid transparent;
}

.tab-item:hover {
  color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
  border-color: var(--color-border, #f0ebe3);
}

.tab-item.active {
  color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
  transform: translateY(-1px);
  border-color: var(--color-primary, #ff8c42);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.tab-icon {
  transition: transform 0.2s cubic-bezier(0.68, -0.55, 0.265, 1.55);
}

.tab-item.active .tab-icon {
  transform: scale(1.1) rotate(-3deg);
}

.tab-label {
  font-size: 10px;
  font-weight: 600;
}

@media (max-width: 768px) {
  .bottom-nav {
    display: flex;
  }
}
</style>
