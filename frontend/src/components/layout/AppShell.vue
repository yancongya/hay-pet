<script setup lang="ts">
import { ref, onMounted, onUnmounted } from 'vue'
import AppHeader from './AppHeader.vue'
import MobileBottomNav from './MobileBottomNav.vue'
import RecordForm from '@/components/record/RecordForm.vue'
import { useRecordForm } from '@/composables/useRecordForm'
import { useAiOverlay } from '@/composables/useAiOverlay'

const isMobile = ref(false)
const { isOpen: formOpen, editRecord, editType, defaultType: formDefaultType, closeForm } = useRecordForm()
const { isAiOverlayOpen } = useAiOverlay()

function checkMobile() {
  isMobile.value = window.innerWidth <= 768
}

onMounted(() => {
  checkMobile()
  window.addEventListener('resize', checkMobile)
})

onUnmounted(() => {
  window.removeEventListener('resize', checkMobile)
})
</script>

<template>
  <div class="app-shell" :class="{ 'is-mobile': isMobile, 'ai-overlay-open': isAiOverlayOpen }">
    <AppHeader />
    <main class="main-content">
      <router-view v-slot="{ Component }">
        <transition name="fade" mode="out-in">
          <component :is="Component" />
        </transition>
      </router-view>
    </main>
    <MobileBottomNav />

    <!-- Global RecordForm - available on all pages -->
    <RecordForm
      v-model:open="formOpen"
      :edit-record="editRecord"
      :edit-type="editType"
      :default-type="formDefaultType"
      @saved="closeForm"
    />
  </div>
</template>

<style scoped>
.app-shell {
  height: 100vh;
  height: 100dvh; /* 动态视口高度，移动端更准确 */
  display: flex;
  flex-direction: column;
  background: var(--color-bg);
  overflow: clip;
}

.main-content {
  flex: 1;
  overflow-y: auto;
  overflow-x: clip;
  width: 100%;
  padding: 24px;
  -webkit-overflow-scrolling: touch; /* iOS 滚动加速 */
}

/* 移动端适配 */
@media (max-width: 768px) {
  .main-content {
    padding: 16px;
    padding-bottom: calc(90px + env(safe-area-inset-bottom));
  }
}

/* AI 覆盖层打开时移除底部内边距和隐藏底部导航 */
.app-shell.ai-overlay-open .main-content {
  padding-bottom: 0 !important;
}

.app-shell.ai-overlay-open .bottom-nav {
  display: none !important;
}

/* 页面过渡动画 */
.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.15s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}

/* 减少动画偏好 */
@media (prefers-reduced-motion: reduce) {
  .fade-enter-active,
  .fade-leave-active {
    transition: none;
  }
}
</style>
