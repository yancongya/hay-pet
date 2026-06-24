<script setup lang="ts">
import { ref, computed } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import {
  Home,
  FileText,
  BarChart3,
  Lightbulb,
  Image,
  Bell,
  Settings,
  Menu,
  Plus,
  ChevronDown,
  Cat,
  Dog,
  Bird,
  Fish,
  Rabbit,
  Mouse,
  PawPrint,
} from 'lucide-vue-next'

const router = useRouter()
const route = useRoute()
const petStore = usePetStore()
const showMobileMenu = ref(false)

const currentPath = computed(() => route.path)

const navItems = [
  { path: '/home', label: '概览', icon: Home },
  { path: '/profile', label: '档案', icon: FileText },
  { path: '/details', label: '明细', icon: BarChart3 },
  { path: '/insights', label: '洞察', icon: Lightbulb },
  { path: '/photos', label: '相册', icon: Image },
  { path: '/reminders', label: '提醒', icon: Bell },
]

const petIcons: Record<string, any> = {
  cat: Cat,
  dog: Dog,
  bird: Bird,
  fish: Fish,
  rabbit: Rabbit,
  hamster: Mouse,
  other: PawPrint,
}

function getPetIcon(type: string) {
  return petIcons[type] || PawPrint
}

function handlePetChange(petId: string) {
  petStore.setActivePet(petId)
}

function navigateTo(path: string) {
  router.push(path)
  showMobileMenu.value = false
}
</script>

<template>
  <header class="app-header">
    <div class="header-content">
      <!-- Logo -->
      <div class="logo" @click="router.push('/home')">
        <PawPrint class="logo-icon" :size="20" :stroke-width="2.5" />
        <span class="logo-text">Hay!Pet</span>
      </div>

      <!-- 宠物选择器 -->
      <div class="pet-selector" v-if="petStore.hasPets">
        <a-dropdown>
          <a-button class="pet-dropdown-btn">
            <component :is="getPetIcon(petStore.currentPet?.type || '')" :size="18" />
            <span class="pet-name">{{ petStore.currentPet?.name || '选择宠物' }}</span>
            <ChevronDown :size="14" />
          </a-button>
          <template #overlay>
            <a-menu>
              <a-menu-item
                v-for="pet in petStore.pets"
                :key="pet.id"
                @click="handlePetChange(pet.id)"
              >
                <component :is="getPetIcon(pet.type)" :size="16" />
                <span style="margin-left: 8px">{{ pet.name }}</span>
              </a-menu-item>
              <a-menu-divider />
              <a-menu-item @click="router.push('/home')">
                <Plus :size="16" />
                <span style="margin-left: 8px">添加宠物</span>
              </a-menu-item>
            </a-menu>
          </template>
        </a-dropdown>
      </div>

      <!-- 桌面端导航 -->
      <nav class="desktop-nav">
        <a
          v-for="item in navItems"
          :key="item.path"
          class="nav-item al-icon-wrapper"
          :class="{ active: currentPath === item.path }"
          @click="navigateTo(item.path)"
        >
          <component :is="item.icon" :size="16" />
          <span class="nav-label">{{ item.label }}</span>
        </a>
      </nav>

      <!-- 右侧操作 -->
      <div class="header-actions">
        <a-button type="text" class="settings-btn" @click="router.push('/settings')">
          <template #icon><Settings :size="22" /></template>
        </a-button>
        <a-button type="text" class="mobile-menu-btn" @click="showMobileMenu = !showMobileMenu">
          <template #icon><Menu :size="22" /></template>
        </a-button>
      </div>
    </div>

    <!-- 移动端菜单 -->
    <div class="mobile-menu" :class="{ 'is-open': showMobileMenu }">
      <a
        v-for="item in navItems"
        :key="item.path"
        class="mobile-nav-item"
        :class="{ active: currentPath === item.path }"
        @click="navigateTo(item.path)"
      >
        <component :is="item.icon" :size="18" />
        <span class="nav-label">{{ item.label }}</span>
      </a>
    </div>
  </header>
</template>

<style scoped>
.app-header {
  position: sticky;
  top: 0;
  z-index: 100;
  background: rgba(255, 255, 255, 0.95);
  backdrop-filter: blur(10px);
  border-bottom: 2px solid var(--color-border, #f0ebe3);
  box-shadow: 0 1px 0 rgba(255, 140, 66, 0.08);
}

.header-content {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 0 24px;
  height: 64px;
  max-width: 1400px;
  margin: 0 auto;
}

.logo {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
  flex-shrink: 0;
  transition: all var(--duration-fast, 0.2s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
}

.logo:hover {
  transform: rotate(-2deg) scale(1.02);
}

.logo-icon {
  color: var(--color-primary, #ff8c42);
  filter: drop-shadow(1px 1px 0 rgba(255, 140, 66, 0.2));
}

.logo-text {
  font-size: 20px;
  font-weight: 800;
  color: var(--color-text, #2d3436);
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
  text-shadow: 1px 1px 0 rgba(255, 140, 66, 0.15);
}

/* 宠物选择器 */
.pet-selector {
  flex-shrink: 0;
}

.pet-dropdown-btn {
  display: flex;
  align-items: center;
  gap: 8px;
  height: 40px;
  padding: 0 16px;
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  background: var(--color-bg-warm, #fff8f0);
  border: 2px solid var(--color-border, #f0ebe3);
  transition: all var(--duration-fast, 0.2s) var(--ease-out, cubic-bezier(0.34, 1.56, 0.64, 1));
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.pet-dropdown-btn:hover {
  border-color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow-lg, 2px 3px 0 rgba(255, 140, 66, 0.18));
}

.pet-name {
  font-weight: 600;
  color: var(--color-text, #2d3436);
}

/* 桌面端导航 */
.desktop-nav {
  display: flex;
  align-items: center;
  gap: 6px;
  margin-left: auto;
  margin-right: auto;
  padding: 6px;
  background: var(--color-bg-warm, #fff8f0);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border, #f0ebe3);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.nav-item {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 16px;
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text-secondary, #636e72);
  text-decoration: none;
  transition: all var(--duration-fast, 0.2s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  cursor: pointer;
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
  border: 2px solid transparent;
}

.nav-item:hover {
  background: white;
  color: var(--color-primary, #ff8c42);
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  border-color: var(--color-border, #f0ebe3);
}

.nav-item.active {
  background: var(--color-primary, #ff8c42);
  color: white;
  box-shadow: var(--sketch-shadow-lg, 2px 3px 0 rgba(255, 140, 66, 0.18));
  border: 2px solid var(--color-primary-hover, #ffa366);
  transform: translateY(-1px);
}

.nav-label {
  font-size: 13px;
}

/* 右侧操作 */
.header-actions {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-shrink: 0;
}

.settings-btn {
  width: 40px;
  height: 40px;
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all var(--duration-fast, 0.2s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  border: 2px solid var(--color-border, #f0ebe3);
}

.settings-btn:hover {
  background: var(--color-primary-bg, #fff5eb);
  transform: rotate(90deg) scale(1.05);
  color: var(--color-primary, #ff8c42);
  border-color: var(--color-primary, #ff8c42);
}

.mobile-menu-btn {
  display: none;
  width: 40px;
  height: 40px;
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  align-items: center;
  justify-content: center;
  border: 2px solid var(--color-border, #f0ebe3);
}

.mobile-menu-btn:hover {
  background: var(--color-primary-bg, #fff5eb);
  color: var(--color-primary, #ff8c42);
}

/* 移动端菜单 */
.mobile-menu {
  padding: var(--space-sm, 10px);
  background: white;
  border-top: 2px solid var(--color-border, #f0ebe3);
  display: none;
  flex-direction: column;
}

.mobile-menu.is-open {
  display: flex;
}

.mobile-nav-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px 20px;
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  font-size: 15px;
  font-weight: 600;
  color: var(--color-text-secondary, #636e72);
  text-decoration: none;
  transition: all var(--duration-fast, 0.2s) var(--ease-out, cubic-bezier(0.34, 1.56, 0.64, 1));
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
  border: 2px solid transparent;
}

.mobile-nav-item:hover,
.mobile-nav-item.active {
  background: var(--color-primary-bg, #fff5eb);
  color: var(--color-primary, #ff8c42);
  border-color: var(--color-border, #f0ebe3);
}

.mobile-nav-item.active {
  background: var(--color-primary, #ff8c42);
  color: white;
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  border-color: var(--color-primary-hover, #ffa366);
}

/* 响应式 */
@media (max-width: 768px) {
  .header-content {
    padding: 0 16px;
  }

  .desktop-nav {
    display: none;
  }

  .mobile-menu-btn {
    display: flex;
  }

  .logo-text {
    display: none;
  }

  .pet-name {
    display: none;
  }
}
</style>
