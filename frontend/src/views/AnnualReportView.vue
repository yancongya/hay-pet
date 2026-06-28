<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { useI18n } from 'vue-i18n'
import type { AnnualReportData } from '@/utils/report'
import { fetchAnnualReportData, fetchMockAnnualReportData } from '@/utils/report'
import { useAuthStore } from '@/stores/auth'
import { X, ChevronLeft, ChevronRight } from 'lucide-vue-next'

import ProgressDots from '@/components/report/ProgressDots.vue'
import Page1Welcome from '@/components/report/Page1Welcome.vue'
import Page2Overview from '@/components/report/Page2Overview.vue'
import Page3YoY from '@/components/report/Page3YoY.vue'
import Page4MonthlyTrend from '@/components/report/Page4MonthlyTrend.vue'
import Page5Categories from '@/components/report/Page5Categories.vue'
import Page6Hours from '@/components/report/Page6Hours.vue'
import Page7Weekday from '@/components/report/Page7Weekday.vue'
import Page8Extremes from '@/components/report/Page8Extremes.vue'
import Page9Habits from '@/components/report/Page9Habits.vue'
import Page10Tags from '@/components/report/Page10Tags.vue'
import Page11Achievements from '@/components/report/Page11Achievements.vue'
import Page12Outro from '@/components/report/Page12Outro.vue'
import ShareDialog from '@/components/share/ShareDialog.vue'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()

const currentPage = ref(0)
const direction = ref<1 | -1>(1)
const isLoading = ref(true)
const reportData = ref<AnnualReportData | null>(null)
const showShareDialog = ref(false)
const totalPages = 12

const year = computed(() => {
  const yearParam = route.query.year
  return yearParam ? parseInt(yearParam as string) : new Date().getFullYear()
})

onMounted(async () => {
  try {
    if (authStore.isDemoMode) {
      reportData.value = fetchMockAnnualReportData(year.value)
    } else {
      reportData.value = await fetchAnnualReportData(year.value)
    }
  } catch (error) {
    console.error('Failed to load report data:', error)
    reportData.value = fetchMockAnnualReportData(year.value)
  } finally {
    isLoading.value = false
  }
})

function goNext() {
  if (currentPage.value < totalPages - 1) {
    direction.value = 1
    currentPage.value++
  }
}

function goPrev() {
  if (currentPage.value > 0) {
    direction.value = -1
    currentPage.value--
  }
}

function jumpTo(idx: number) {
  direction.value = idx >= currentPage.value ? 1 : -1
  currentPage.value = idx
}

let scrollLock = false
function handleWheel(e: WheelEvent) {
  if (scrollLock) return
  if (Math.abs(e.deltaY) < 30) return
  scrollLock = true
  if (e.deltaY > 0) goNext()
  else goPrev()
  setTimeout(() => { scrollLock = false }, 380)
}

function handleKeydown(e: KeyboardEvent) {
  if (e.key === 'ArrowRight' || e.key === 'ArrowDown') goNext()
  else if (e.key === 'ArrowLeft' || e.key === 'ArrowUp') goPrev()
  else if (e.key === 'Escape') handleClose()
}

let touchStartY = 0
function handleTouchStart(e: TouchEvent) {
  touchStartY = e.touches[0].clientY
}

function handleTouchEnd(e: TouchEvent) {
  const deltaY = touchStartY - e.changedTouches[0].clientY
  if (Math.abs(deltaY) > 50) {
    if (deltaY > 0) goNext()
    else goPrev()
  }
}

function handleClose() {
  router.back()
}

function handleRestart() {
  direction.value = 1
  currentPage.value = 0
}

function handleShare() {
  showShareDialog.value = true
}

const shareStats = computed(() => {
  if (!reportData.value) return []
  return [
    { label: '总记录', value: `${reportData.value.totalRecords}` },
    { label: '记录天数', value: `${reportData.value.recordingDays}` },
    { label: '总花费', value: `${reportData.value.totalExpenses}` },
    { label: '总事件', value: `${reportData.value.totalEvents}` },
  ]
})

const shareLink = ref('https://github.com/haypet/haypet-2.0')
</script>

<template>
  <div
    class="annual-report"
    @wheel="handleWheel"
    @keydown="handleKeydown"
    @touchstart="handleTouchStart"
    @touchend="handleTouchEnd"
    tabindex="0"
  >
    <!-- Top Bar -->
    <div class="top-bar">
      <ProgressDots
        v-if="reportData"
        :current="currentPage"
        :total="totalPages"
        @jump="jumpTo"
      />
      <button class="close-btn" @click="handleClose">
        <X :size="18" />
      </button>
    </div>

    <!-- Loading -->
    <div v-if="isLoading" class="loading">
      <div class="loading-spinner" />
    </div>

    <!-- Pages -->
    <template v-else-if="reportData">
      <div class="pages-wrapper">
        <Transition :name="direction > 0 ? 'slide-up' : 'slide-down'" mode="out-in">
          <div :key="currentPage" class="page-slot">
            <Page1Welcome v-if="currentPage === 0" :data="reportData" />
            <Page2Overview v-else-if="currentPage === 1" :data="reportData" />
            <Page3YoY v-else-if="currentPage === 2" :data="reportData" />
            <Page4MonthlyTrend v-else-if="currentPage === 3" :data="reportData" />
            <Page5Categories v-else-if="currentPage === 4" :data="reportData" />
            <Page6Hours v-else-if="currentPage === 5" :data="reportData" />
            <Page7Weekday v-else-if="currentPage === 6" :data="reportData" />
            <Page8Extremes v-else-if="currentPage === 7" :data="reportData" />
            <Page9Habits v-else-if="currentPage === 8" :data="reportData" />
            <Page10Tags v-else-if="currentPage === 9" :data="reportData" />
            <Page11Achievements v-else-if="currentPage === 10" :data="reportData" />
            <Page12Outro
              v-else
              :pet-name="reportData.petName"
              :year="reportData.year"
              @restart="handleRestart"
              @close="handleClose"
              @share="handleShare"
            />
          </div>
        </Transition>
      </div>

      <!-- Nav Buttons -->
      <button
        v-if="currentPage > 0"
        class="nav-btn nav-prev"
        @click="goPrev"
      >
        <ChevronLeft :size="20" />
      </button>
      <button
        v-if="currentPage < totalPages - 1"
        class="nav-btn nav-next"
        @click="goNext"
      >
        <ChevronRight :size="20" />
      </button>
    </template>

    <!-- Error -->
    <div v-else class="error">
      <p>无法加载报告数据</p>
      <button @click="handleClose">返回</button>
    </div>

    <!-- 分享对话框 -->
    <ShareDialog
      v-if="reportData"
      v-model:visible="showShareDialog"
      :year="reportData.year"
      :pet-name="reportData.petName"
      :pet-avatar="reportData.petAvatar"
      :pet-type="'parrot'"
      :stats="shareStats"
      :share-link="shareLink"
    />
  </div>
</template>

<style scoped>
.annual-report {
  position: fixed;
  inset: 0;
  z-index: 1000;
  background: #1a1510;
  color: white;
  outline: none;
  overflow: hidden;
}

.top-bar {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  z-index: 50;
  display: flex;
  align-items: center;
  gap: 1rem;
  padding: 1.25rem 1.5rem;
}

.close-btn {
  width: 36px;
  height: 36px;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.08);
  border: none;
  color: rgba(255, 255, 255, 0.6);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
  flex-shrink: 0;
}

.close-btn:hover {
  background: rgba(255, 255, 255, 0.15);
  color: white;
}

.loading {
  display: flex;
  align-items: center;
  justify-content: center;
  height: 100%;
}

.loading-spinner {
  width: 32px;
  height: 32px;
  border: 2px solid rgba(255, 255, 255, 0.1);
  border-top-color: #ff8c42;
  border-radius: 50%;
  animation: spin 0.8s linear infinite;
}

@keyframes spin {
  to { transform: rotate(360deg); }
}

.pages-wrapper {
  position: absolute;
  inset: 0;
}

.page-slot {
  position: absolute;
  inset: 0;
}

/* Slide transitions */
.slide-up-enter-active,
.slide-up-leave-active,
.slide-down-enter-active,
.slide-down-leave-active {
  transition: all 0.45s cubic-bezier(0.4, 0, 0.2, 1);
}

.slide-up-enter-from {
  opacity: 0;
  transform: translateY(40px);
}

.slide-up-leave-to {
  opacity: 0;
  transform: translateY(-40px);
}

.slide-down-enter-from {
  opacity: 0;
  transform: translateY(-40px);
}

.slide-down-leave-to {
  opacity: 0;
  transform: translateY(40px);
}

.nav-btn {
  position: absolute;
  top: 50%;
  transform: translateY(-50%);
  z-index: 40;
  width: 44px;
  height: 44px;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.06);
  border: 1px solid rgba(255, 255, 255, 0.08);
  color: rgba(255, 255, 255, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
}

.nav-btn:hover {
  background: rgba(255, 255, 255, 0.12);
  color: white;
}

.nav-prev {
  left: 1rem;
}

.nav-next {
  right: 1rem;
}

.error {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  height: 100%;
  gap: 1rem;
}

.error button {
  padding: 0.5rem 1.5rem;
  background: #ff8c42;
  color: white;
  border: none;
  border-radius: 6px;
  cursor: pointer;
}

@media (max-width: 640px) {
  .top-bar {
    padding: 1rem;
  }

  .nav-btn {
    display: none;
  }
}
</style>
