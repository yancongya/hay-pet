<script setup lang="ts">
import { ref, computed } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import {
  HomeOutlined,
  UserOutlined,
  LineChartOutlined,
  CalendarOutlined,
  DollarOutlined,
  BellOutlined,
  PictureOutlined,
  SettingOutlined,
  DownOutlined,
  PlusOutlined,
  MenuOutlined,
} from '@ant-design/icons-vue'

const router = useRouter()
const route = useRoute()
const petStore = usePetStore()
const showMobileMenu = ref(false)

const currentPath = computed(() => route.path)

const navItems = [
  { path: '/home', label: '概览', icon: HomeOutlined },
  { path: '/profile', label: '档案', icon: UserOutlined },
  { path: '/weight', label: '体重', icon: LineChartOutlined },
  { path: '/events', label: '事件', icon: CalendarOutlined },
  { path: '/expenses', label: '花费', icon: DollarOutlined },
  { path: '/reminders', label: '提醒', icon: BellOutlined },
  { path: '/photos', label: '相册', icon: PictureOutlined },
]

function getPetEmoji(type: string) {
  const emojis: Record<string, string> = {
    cat: '🐱', dog: '🐶', bird: '🐦', fish: '🐟',
    rabbit: '🐰', hamster: '🐹', other: '🐾'
  }
  return emojis[type] || '🐾'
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
        <span class="logo-icon">🐾</span>
        <span class="logo-text">Hay!Pet</span>
      </div>

      <!-- 宠物选择器 -->
      <div class="pet-selector" v-if="petStore.hasPets">
        <a-dropdown>
          <a-button class="pet-dropdown-btn">
            <span class="pet-emoji">{{ getPetEmoji(petStore.currentPet?.type || '') }}</span>
            <span class="pet-name">{{ petStore.currentPet?.name || '选择宠物' }}</span>
            <DownOutlined />
          </a-button>
          <template #overlay>
            <a-menu>
              <a-menu-item
                v-for="pet in petStore.pets"
                :key="pet.id"
                @click="handlePetChange(pet.id)"
              >
                <span>{{ getPetEmoji(pet.type) }} {{ pet.name }}</span>
              </a-menu-item>
              <a-menu-divider />
              <a-menu-item @click="router.push('/home')">
                <PlusOutlined /> 添加宠物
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
          class="nav-item"
          :class="{ active: currentPath === item.path }"
          @click="navigateTo(item.path)"
        >
          <component :is="item.icon" />
          <span>{{ item.label }}</span>
        </a>
      </nav>

      <!-- 右侧操作 -->
      <div class="header-actions">
        <a-button type="text" @click="router.push('/settings')">
          <SettingOutlined />
        </a-button>
        <a-button type="text" class="mobile-menu-btn" @click="showMobileMenu = !showMobileMenu">
          <MenuOutlined />
        </a-button>
      </div>
    </div>

    <!-- 移动端菜单 -->
    <div class="mobile-menu" v-if="showMobileMenu">
      <a
        v-for="item in navItems"
        :key="item.path"
        class="mobile-nav-item"
        :class="{ active: currentPath === item.path }"
        @click="navigateTo(item.path)"
      >
        <component :is="item.icon" />
        <span>{{ item.label }}</span>
      </a>
    </div>
  </header>
</template>

<style scoped>
.app-header {
  position: sticky;
  top: 0;
  z-index: 100;
  background: #fff;
  border-bottom: 1px solid #f0f0f0;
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

.logo {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
  flex-shrink: 0;
}

.logo-icon {
  font-size: 24px;
}

.logo-text {
  font-size: 18px;
  font-weight: 700;
  color: #1c1917;
}

/* 宠物选择器 */
.pet-selector {
  flex-shrink: 0;
}

.pet-dropdown-btn {
  display: flex;
  align-items: center;
  gap: 8px;
  height: 36px;
  padding: 0 12px;
  border-radius: 8px;
}

.pet-emoji {
  font-size: 20px;
}

.pet-name {
  font-weight: 500;
}

/* 桌面端导航 */
.desktop-nav {
  display: flex;
  align-items: center;
  gap: 4px;
  margin-left: auto;
  margin-right: auto;
}

.nav-item {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 12px;
  border-radius: 8px;
  font-size: 14px;
  color: #78716c;
  text-decoration: none;
  transition: all 0.2s ease;
  cursor: pointer;
}

.nav-item:hover {
  background: #fafafa;
  color: #1c1917;
}

.nav-item.active {
  background: #fff7ed;
  color: #f59e0b;
  font-weight: 500;
}

/* 右侧操作 */
.header-actions {
  display: flex;
  align-items: center;
  gap: 4px;
  flex-shrink: 0;
}

.mobile-menu-btn {
  display: none;
}

/* 移动端菜单 */
.mobile-menu {
  display: none;
  padding: 8px;
  border-top: 1px solid #f0f0f0;
  background: #fff;
}

.mobile-nav-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  border-radius: 8px;
  font-size: 14px;
  color: #78716c;
  text-decoration: none;
}

.mobile-nav-item:hover,
.mobile-nav-item.active {
  background: #fff7ed;
  color: #f59e0b;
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

  .mobile-menu {
    display: flex;
    flex-direction: column;
  }

  .logo-text {
    display: none;
  }
}
</style>
