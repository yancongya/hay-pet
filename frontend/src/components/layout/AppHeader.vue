<script setup lang="ts">
import { computed, ref } from 'vue'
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
  Bot,
  ArrowLeft,
  Sparkles,
} from 'lucide-vue-next'

import { useRecordForm } from '@/composables/useRecordForm'
import { useAiOverlay } from '@/composables/useAiOverlay'
import AiAssistantView from '@/views/AiAssistantView.vue'
import YearPickerDialog from '@/components/report/YearPickerDialog.vue'

const { t } = useI18n()
const router = useRouter()
const route = useRoute()
const petStore = usePetStore()
const settingsStore = useSettingsStore()
const { openForm } = useRecordForm()
const { isAiOverlayOpen, openAiOverlay, closeAiOverlay } = useAiOverlay()

const showYearPicker = ref(false)

function handleOpenAnnualReport() {
  showYearPicker.value = true
}

function handleSelectYear(year: number) {
  showYearPicker.value = false
  router.push({ path: '/annual-report', query: { year: year.toString() } })
}

function handleOpenAi() {
  openAiOverlay()
  // Hide bottom nav on mobile
  const bottomNav = document.querySelector('.bottom-nav')
  if (bottomNav) {
    bottomNav.style.display = 'none'
  }
}

function handleCloseAi() {
  closeAiOverlay()
  // Show bottom nav on mobile
  const bottomNav = document.querySelector('.bottom-nav')
  if (bottomNav) {
    bottomNav.style.display = ''
  }
}

const themeIcons = { light: Sun, dark: Moon, system: Monitor }

function cycleTheme() {
  const order: Array<'light' | 'dark' | 'system'> = ['light', 'dark', 'system']
  const idx = order.indexOf(settingsStore.theme)
  settingsStore.setTheme(order[(idx + 1) % 3])
}

function toggleLanguage() {
  settingsStore.setLanguage(settingsStore.language === 'zh-CN' ? 'en' : 'zh-CN')
}

const showMobilePetList = ref(false)

function handleMobilePetClick(petId: string) {
  petStore.setActivePet(petId)
  showMobilePetList.value = false
  router.push('/profile')
}

const currentPath = computed(() => route.path)

const navItems = computed(() => [
  { path: '/home', label: t('nav.home'), icon: Home },
  { path: '/profile', label: t('nav.profile'), icon: FileText },
  { path: '/details', label: t('nav.details'), icon: BarChart3 },
  { path: '/insights', label: t('nav.insights'), icon: Lightbulb },
  { path: '/photos', label: t('nav.photos'), icon: Image },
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
      <!-- 手机端左侧：宠物头像（点击展开宠物列表） -->
      <div class="m-left" v-if="petStore.hasPets" @click.stop="showMobilePetList = !showMobilePetList">
        <span class="m-avatar">
          <img v-if="petStore.currentPet?.avatar_url" :src="petStore.currentPet.avatar_url" class="m-avatar-img" />
          <component v-else :is="getPetIcon(petStore.currentPet?.type || '')" :size="20" />
        </span>
      </div>

      <!-- 手机端标题 -->
      <span class="m-title" @click="router.push('/home')">Hay!Pet</span>

      <!-- 手机端右侧 -->
      <span class="m-right">
        <button class="m-icon-btn" @click="handleOpenAnnualReport" :title="t('report.title')">
          <Sparkles :size="20" />
        </button>
        <button class="m-icon-btn" @click="handleOpenAi" :title="t('ai.title')">
          <Bot :size="20" />
        </button>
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
        <button class="d-action-btn d-report-btn" @click="handleOpenAnnualReport" :title="t('report.title')">
          <Sparkles :size="18" />
        </button>
        <button class="d-action-btn d-ai-btn" @click="handleOpenAi" :title="t('ai.title')">
          <Bot :size="20" />
        </button>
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

  <!-- 手机端宠物列表 -->
  <Teleport to="body">
    <Transition name="pet-list">
      <div v-if="showMobilePetList" class="m-pet-overlay" @click="showMobilePetList = false">
        <div class="m-pet-list" @click.stop>
          <div class="m-pet-list-header">
            <span class="m-pet-list-title">{{ t('nav.pet.select') }}</span>
            <button class="m-pet-list-close" @click="showMobilePetList = false">
              <Plus :size="18" style="transform: rotate(45deg)" />
            </button>
          </div>
          <div class="m-pet-list-items">
            <button
              v-for="pet in petStore.pets"
              :key="pet.id"
              class="m-pet-item"
              :class="{ active: pet.id === petStore.activePetId }"
              @click="handleMobilePetClick(pet.id)"
            >
              <span class="m-pet-item-avatar">
                <img v-if="pet.avatar_url" :src="pet.avatar_url" class="m-pet-item-img" />
                <component v-else :is="getPetIcon(pet.type)" :size="22" />
              </span>
              <span class="m-pet-item-name">{{ pet.name }}</span>
            </button>
          </div>
          <button class="m-pet-add-btn" @click="showMobilePetList = false; router.push('/home')">
            <Plus :size="16" />
            <span>{{ t('nav.action.addPet') }}</span>
          </button>
        </div>
      </div>
    </Transition>
  </Teleport>

  <!-- AI Overlay (Mobile & Desktop) -->
  <Teleport to="body">
    <Transition name="ai-overlay">
      <div v-if="isAiOverlayOpen" class="ai-overlay">
        <div class="ai-overlay-header">
          <button class="ai-back-btn" @click="handleCloseAi">
            <ArrowLeft :size="20" />
            <span>{{ t('common.action.cancel') }}</span>
          </button>
          <h2 class="ai-overlay-title">{{ t('ai.title') }}</h2>
          <div class="ai-overlay-spacer"></div>
        </div>
        <div class="ai-overlay-content">
          <AiAssistantView />
        </div>
      </div>
    </Transition>
  </Teleport>

  <!-- Year Picker Dialog -->
  <YearPickerDialog
    :visible="showYearPicker"
    @close="showYearPicker = false"
    @select="handleSelectYear"
  />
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

.d-report-btn {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
  border-color: transparent;
}

.d-report-btn:hover {
  transform: scale(1.08);
  box-shadow: 0 4px 12px rgba(102, 126, 234, 0.4);
}

.d-ai-btn {
  background: linear-gradient(135deg, var(--color-primary), var(--color-accent-purple, #9b59b6));
  color: white;
  border-color: transparent;
}

.d-ai-btn:hover {
  transform: scale(1.08);
  box-shadow: 0 2px 8px rgba(155, 89, 182, 0.3);
}

/* ====== AI Overlay ====== */
.ai-overlay {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  z-index: 9999;
  background: var(--color-bg, #fff);
  display: flex;
  flex-direction: column;
}

.ai-overlay-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 16px;
  background: var(--color-header-bg, rgba(255, 255, 255, 0.95));
  backdrop-filter: blur(10px);
  border-bottom: 2px solid var(--color-border, #f0ebe3);
  min-height: 56px;
}

.ai-back-btn {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 12px;
  border: none;
  background: none;
  cursor: pointer;
  color: var(--color-primary, #ff8c42);
  font-size: 14px;
  font-weight: 600;
  border-radius: 8px;
  transition: all 0.2s ease;
}

.ai-back-btn:hover {
  background: var(--color-primary-bg, #fff5eb);
}

.ai-overlay-title {
  font-size: 16px;
  font-weight: 700;
  color: var(--color-text, #2d3436);
  margin: 0;
}

.ai-overlay-spacer {
  width: 60px;
}

.ai-overlay-content {
  flex: 1;
  overflow: hidden;
}

/* AI Overlay Transitions */
.ai-overlay-enter-active,
.ai-overlay-leave-active {
  transition: all 0.3s ease;
}

.ai-overlay-enter-from {
  opacity: 0;
  transform: translateY(20px);
}

.ai-overlay-leave-to {
  opacity: 0;
  transform: translateY(20px);
}

/* ====== 手机端宠物列表 (遵循 haypet-design 规范) ====== */
.m-pet-overlay {
  position: fixed;
  inset: 0;
  z-index: 9998;
  background: rgba(0, 0, 0, 0.3);
  backdrop-filter: blur(2px);
}

.m-pet-list {
  position: absolute;
  top: 52px;
  left: 8px;
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow-lg);
  min-width: 220px;
  max-width: 280px;
  overflow: hidden;
  font-family: var(--font-handwrite);
}

.m-pet-list-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 14px 10px;
  border-bottom: 1px solid var(--color-border);
}

.m-pet-list-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.m-pet-list-close {
  width: 28px;
  height: 28px;
  min-height: 28px;
  border-radius: var(--radius-full);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-text-secondary);
  transition: all var(--duration-fast) var(--ease-out);
  padding: 0;
}

.m-pet-list-close:hover {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border-color: var(--color-primary);
}

.m-pet-list-items {
  padding: 6px;
  max-height: 50vh;
  overflow-y: auto;
}

.m-pet-item {
  display: flex;
  align-items: center;
  gap: 12px;
  width: 100%;
  padding: 10px 12px;
  border: none;
  background: none;
  border-radius: var(--sketch-radius-sm);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  text-align: left;
}

.m-pet-item:hover {
  background: var(--color-primary-bg);
}

.m-pet-item:active {
  transform: scale(0.97);
}

.m-pet-item.active {
  background: var(--color-primary-bg);
}

.m-pet-item-avatar {
  width: 36px;
  height: 36px;
  min-width: 36px;
  border-radius: var(--radius-full);
  background: var(--color-bg-warm);
  border: 2px solid var(--color-border);
  display: flex;
  align-items: center;
  justify-content: center;
  overflow: hidden;
  flex-shrink: 0;
}

.m-pet-item.active .m-pet-item-avatar {
  border-color: var(--color-primary);
  box-shadow: 0 0 0 2px var(--color-primary);
}

.m-pet-item-img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.m-pet-item-name {
  font-size: 15px;
  font-weight: 600;
  color: var(--color-text);
}

.m-pet-add-btn {
  display: flex;
  align-items: center;
  gap: 8px;
  width: 100%;
  padding: 12px 14px;
  border: none;
  border-top: 1px solid var(--color-border);
  background: none;
  cursor: pointer;
  color: var(--color-primary);
  font-size: 14px;
  font-weight: 600;
  font-family: var(--font-handwrite);
  transition: all var(--duration-fast) var(--ease-out);
}

.m-pet-add-btn:hover {
  background: var(--color-primary-bg);
}

/* Pet list transitions */
.pet-list-enter-active,
.pet-list-leave-active {
  transition: opacity var(--duration-fast) var(--ease-out);
}
.pet-list-enter-active .m-pet-list,
.pet-list-leave-active .m-pet-list {
  transition: transform var(--duration-fast) var(--ease-bounce), opacity var(--duration-fast) var(--ease-out);
}
.pet-list-enter-from,
.pet-list-leave-to {
  opacity: 0;
}
.pet-list-enter-from .m-pet-list {
  transform: translateY(-8px) scale(0.95);
  opacity: 0;
}
.pet-list-leave-to .m-pet-list {
  transform: translateY(-8px) scale(0.95);
  opacity: 0;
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
    width: 34px;
    height: 34px;
    min-height: 34px;
    border-radius: 50%;
    background: var(--color-primary-bg, #fff5eb);
    border: 2px solid var(--color-primary, #ff8c42);
    color: var(--color-primary, #ff8c42);
    cursor: pointer;
    flex-shrink: 0;
    overflow: hidden;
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
