<script setup lang="ts">
import { computed } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { usePetStore } from '@/stores/pet'
import { useSettingsStore } from '@/stores/settings'
import {
  Home,
  FileText,
  BarChart3,
  Lightbulb,
  Image,
  Bell,
  Settings,
  Plus,
  ChevronDown,
  Cat,
  Dog,
  Bird,
  Fish,
  Rabbit,
  Mouse,
  PawPrint,
  Sun,
  Moon,
  Monitor,
} from 'lucide-vue-next'

import { useRecordForm } from '@/composables/useRecordForm'

const { t } = useI18n()
const router = useRouter()
const route = useRoute()
const petStore = usePetStore()
const settingsStore = useSettingsStore()
const { openForm } = useRecordForm()

const themeIcons = { light: Sun, dark: Moon, system: Monitor }

function cycleTheme() {
  const order: Array<'light' | 'dark' | 'system'> = ['light', 'dark', 'system']
  const idx = order.indexOf(settingsStore.theme)
  settingsStore.setTheme(order[(idx + 1) % 3])
}

function toggleLanguage() {
  settingsStore.setLanguage(settingsStore.language === 'zh-CN' ? 'en' : 'zh-CN')
}

const currentPath = computed(() => route.path)

const navItems = computed(() => [
  { path: '/home', label: t('nav.home'), icon: Home },
  { path: '/profile', label: t('nav.profile'), icon: FileText },
  { path: '/details', label: t('nav.details'), icon: BarChart3 },
  { path: '/insights', label: t('nav.insights'), icon: Lightbulb },
  { path: '/photos', label: t('nav.photos'), icon: Image },
  { path: '/reminders', label: t('nav.reminders'), icon: Bell },
])

const petIcons: Record<string, any> = {
  cat: Cat, dog: Dog, bird: Bird, fish: Fish,
  rabbit: Rabbit, hamster: Mouse, other: PawPrint,
}

function getPetIcon(type: string) {
  return petIcons[type] || PawPrint
}

function handlePetChange(petId: string) {
  petStore.setActivePet(petId)
}

function navigateTo(path: string) {
  router.push(path)
}
</script>

<template>
  <header class="app-header">
    <div class="header-content">
      <!-- 手机端左侧：宠物头像 -->
      <div class="m-left" v-if="petStore.hasPets">
        <a-dropdown>
          <span class="m-avatar">
            <img v-if="petStore.currentPet?.avatar_url" :src="petStore.currentPet.avatar_url" class="m-avatar-img" />
            <component v-else :is="getPetIcon(petStore.currentPet?.type || '')" :size="20" />
          </span>
          <template #overlay>
            <a-menu>
              <a-menu-item v-for="pet in petStore.pets" :key="pet.id" @click="handlePetChange(pet.id)">
                <img v-if="pet.avatar_url" :src="pet.avatar_url" class="menu-avatar-img" />
                <component v-else :is="getPetIcon(pet.type)" :size="16" />
                <span style="margin-left: 8px">{{ pet.name }}</span>
              </a-menu-item>
              <a-menu-divider />
              <a-menu-item @click="router.push('/home')">
                <Plus :size="16" />
                <span style="margin-left: 8px">{{ t('nav.action.addPet') }}</span>
              </a-menu-item>
            </a-menu>
          </template>
        </a-dropdown>
      </div>

      <!-- 手机端标题 -->
      <span class="m-title" @click="router.push('/home')">Hay!Pet</span>

      <!-- 手机端右侧 -->
      <span class="m-right">
        <button class="m-icon-btn" @click="router.push('/settings')">
          <Settings :size="20" />
        </button>
      </span>

      <!-- ========== 桌面端 ========== -->

      <!-- Logo -->
      <div class="d-logo" @click="router.push('/home')">
        <PawPrint class="logo-icon" :size="20" :stroke-width="2.5" />
        <span class="logo-text">Hay!Pet</span>
      </div>

      <!-- 导航 -->
      <nav class="d-nav">
        <a v-for="item in navItems" :key="item.path" class="nav-item"
          :class="{ active: currentPath === item.path }" @click="navigateTo(item.path)">
          <component :is="item.icon" :size="16" />
          <span>{{ item.label }}</span>
        </a>
      </nav>

      <!-- 宠物选择器 -->
      <div class="d-pet" v-if="petStore.hasPets">
        <a-dropdown>
          <button class="d-pet-btn">
            <img v-if="petStore.currentPet?.avatar_url" :src="petStore.currentPet.avatar_url" class="d-pet-avatar" />
            <component v-else :is="getPetIcon(petStore.currentPet?.type || '')" :size="18" />
            <span class="pet-name">{{ petStore.currentPet?.name || t('nav.pet.select') }}</span>
            <ChevronDown :size="14" />
          </button>
          <template #overlay>
            <a-menu>
              <a-menu-item v-for="pet in petStore.pets" :key="pet.id" @click="handlePetChange(pet.id)">
                <img v-if="pet.avatar_url" :src="pet.avatar_url" class="menu-avatar-img" />
                <component v-else :is="getPetIcon(pet.type)" :size="16" />
                <span style="margin-left: 8px">{{ pet.name }}</span>
              </a-menu-item>
              <a-menu-divider />
              <a-menu-item @click="router.push('/home')">
                <Plus :size="16" />
                <span style="margin-left: 8px">{{ t('nav.action.addPet') }}</span>
              </a-menu-item>
            </a-menu>
          </template>
        </a-dropdown>
      </div>

      <!-- 桌面端操作按钮 -->
      <div class="d-actions">
        <button class="d-action-btn d-add-btn" @click="openForm('weight')" :title="t('nav.action.addRecord')">
          <Plus :size="20" />
        </button>
        <button class="d-action-btn d-theme-btn" @click="cycleTheme" :title="t('settings.theme.' + settingsStore.theme)">
          <component :is="themeIcons[settingsStore.theme]" :size="18" />
        </button>
        <button class="d-action-btn d-lang-btn" @click="toggleLanguage" :title="t('settings.section.language')">
          {{ settingsStore.language === 'zh-CN' ? '中' : 'En' }}
        </button>
        <button class="d-action-btn d-settings-btn" @click="router.push('/settings')" :title="t('nav.action.settings')">
          <Settings :size="18" />
        </button>
      </div>
    </div>
  </header>
</template>

<style scoped>
.app-header {
  position: sticky;
  top: 0;
  z-index: 100;
  background: var(--color-header-bg, rgba(255, 255, 255, 0.95));
  backdrop-filter: blur(10px);
  border-bottom: 2px solid var(--color-border, #f0ebe3);
  box-shadow: 0 1px 0 rgba(255, 140, 66, 0.08);
}

.header-content {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 0 24px;
  height: 56px;
  max-width: 1400px;
  margin: 0 auto;
}

.m-avatar-img,
.d-pet-avatar,
.menu-avatar-img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.d-pet-avatar {
  width: 22px;
  height: 22px;
  border-radius: 50%;
}

.menu-avatar-img {
  width: 20px;
  height: 20px;
  border-radius: 50%;
}

/* ====== 手机端 ====== */
.m-left, .m-title, .m-right, .m-avatar, .m-icon-btn {
  display: none;
}

/* ====== 桌面端 ====== */
.d-logo {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
  flex-shrink: 0;
  transition: all 0.2s ease;
}
.d-logo:hover { transform: rotate(-2deg) scale(1.02); }
.logo-icon { color: var(--color-primary, #ff8c42); }
.logo-text {
  font-size: 18px;
  font-weight: 800;
  color: var(--color-text, #2d3436);
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.d-nav {
  display: flex;
  align-items: center;
  gap: 2px;
  margin: 0 auto;
}
.nav-item {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 6px 12px;
  border-radius: 8px;
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text-secondary, #636e72);
  cursor: pointer;
  transition: all 0.2s ease;
  white-space: nowrap;
}
.nav-item:hover {
  color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
}
.nav-item.active {
  color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
}

.d-pet { flex-shrink: 0; margin-left: auto; }
.d-pet-btn {
  display: flex;
  align-items: center;
  gap: 8px;
  height: 36px;
  min-height: 36px;
  padding: 0 14px;
  border-radius: 18px;
  background: var(--color-bg-warm, #fff8f0);
  border: 1.5px solid var(--color-border, #f0ebe3);
  cursor: pointer;
  transition: all 0.2s ease;
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}
.d-pet-btn:hover {
  border-color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
}
.pet-name { font-weight: 600; color: var(--color-text, #2d3436); }

.d-actions {
  display: flex;
  align-items: center;
  gap: 6px;
  flex-shrink: 0;
}

.d-action-btn {
  width: 34px;
  height: 34px;
  min-height: 34px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  border: 1.5px solid var(--color-border, #f0ebe3);
  background: none;
  cursor: pointer;
  color: var(--color-text-secondary, #636e72);
  transition: all 0.2s ease;
  padding: 0;
  line-height: 1;
}

.d-add-btn {
  background: var(--color-primary, #ff8c42);
  color: var(--color-bg-elevated, #ffffff);
  border-color: var(--color-primary, #ff8c42);
}

.d-add-btn:hover {
  background: var(--color-primary-hover, #ffa366);
  transform: scale(1.08);
}

.d-settings-btn:hover {
  background: var(--color-primary-bg, #fff5eb);
  color: var(--color-primary, #ff8c42);
  transform: rotate(90deg);
}

.d-theme-btn {
  font-size: 0;
}
.d-theme-btn:hover {
  background: var(--color-primary-bg, #fff5eb);
  color: var(--color-primary, #ff8c42);
  transform: rotate(30deg);
}

.d-lang-btn {
  font-size: 13px;
  font-weight: 700;
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
  letter-spacing: -0.5px;
  min-width: 34px;
}
.d-lang-btn:hover {
  background: var(--color-primary-bg, #fff5eb);
  color: var(--color-primary, #ff8c42);
  transform: scale(1.1);
}

/* ====== 响应式 ====== */
@media (max-width: 768px) {
  .header-content {
    padding: 0 16px;
    height: 52px;
  }

  /* 隐藏桌面端 */
  .d-logo, .d-nav, .d-pet, .d-actions { display: none !important; }

  /* 显示手机端 */
  .m-left, .m-title, .m-right {
    display: flex;
    align-items: center;
  }

  .m-title {
    flex: 1;
    font-size: 17px;
    font-weight: 800;
    color: var(--color-text, #2d3436);
    font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
    cursor: pointer;
  }

  .m-avatar {
    display: flex;
    align-items: center;
    justify-content: center;
    width: 36px;
    height: 36px;
    min-height: 36px;
    border-radius: 50%;
    background: var(--color-bg-warm, #fff8f0);
    border: 1.5px solid var(--color-border, #f0ebe3);
    color: var(--color-primary, #ff8c42);
    cursor: pointer;
    flex-shrink: 0;
  }

  .m-right {
    display: flex;
    align-items: center;
    gap: 6px;
  }

  .m-icon-btn {
    display: flex;
    align-items: center;
    justify-content: center;
    width: 34px;
    height: 34px;
    min-width: 34px;
    min-height: 34px;
    border-radius: 50%;
    border: 1.5px solid var(--color-border, #f0ebe3);
    background: none;
    cursor: pointer;
    color: var(--color-text-secondary, #636e72);
    padding: 0;
    flex-shrink: 0;
    line-height: 1;
  }
}
</style>
