<script setup lang="ts">
import AppHeader from './AppHeader.vue'
import MobileBottomNav from './MobileBottomNav.vue'
</script>

<template>
  <div class="app-shell">
    <AppHeader />
    <main class="main-content">
      <router-view v-slot="{ Component }">
        <transition name="fade" mode="out-in">
          <component :is="Component" />
        </transition>
      </router-view>
    </main>
    <MobileBottomNav />
  </div>
</template>

<style scoped>
.app-shell {
  min-height: 100vh;
  background: #fafafa;
}

.main-content {
  max-width: 1400px;
  margin: 0 auto;
  padding: 24px;
  padding-bottom: 24px;
}

@media (max-width: 768px) {
  .main-content {
    padding: 16px;
    padding-bottom: 80px; /* 为底部导航留空间 */
  }
}

.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.15s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}
</style>
