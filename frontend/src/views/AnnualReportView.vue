<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import {
  Award,
  CalendarDays,
  Camera,
  CheckCircle2,
  Coins,
  Heart,
  NotebookTabs,
  PawPrint,
  RefreshCw,
  Scale,
  Share2,
  Sparkles,
  X,
} from 'lucide-vue-next'
import type { AnnualReportData, CategoryStat, MonthBucket } from '@/utils/report'
import { fetchAnnualReportData, fetchMockAnnualReportData } from '@/utils/report'
import { useAuthStore } from '@/stores/auth'
import ShareDialog from '@/components/share/ShareDialog.vue'
import YearPickerDialog from '@/components/report/YearPickerDialog.vue'
import { getAnnualReportLink } from '@/utils/share'

type ReportPage = {
  key: string
  kicker: string
  title: string
  body: string
}

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()

const currentPage = ref(0)
const direction = ref<1 | -1>(1)
const isLoading = ref(true)
const reportData = ref<AnnualReportData | null>(null)
const showShareDialog = ref(false)
const showYearPicker = ref(false)
const reportAvatarFailed = ref(false)
const shareLink = computed(() => {
  const petId = reportData.value?.petId || ''
  return getAnnualReportLink(petId, year.value)
})

const year = computed(() => {
  const yearParam = route.query.year
  return yearParam ? Number.parseInt(yearParam as string, 10) : new Date().getFullYear()
})

async function loadReport() {
  isLoading.value = true
  try {
    reportData.value = authStore.isDemo
      ? fetchMockAnnualReportData(year.value)
      : await fetchAnnualReportData(year.value)
    currentPage.value = 0
    reportAvatarFailed.value = false
  } catch (error) {
    console.error('Failed to load annual report:', error)
    reportData.value = fetchMockAnnualReportData(year.value)
    currentPage.value = 0
    reportAvatarFailed.value = false
  } finally {
    isLoading.value = false
  }
}

watch(year, () => {
  void loadReport()
}, { immediate: true })

onMounted(() => {
  if (!route.query.year) {
    showYearPicker.value = true
  }
})

const totalExpenseAmount = computed(() => {
  const data = reportData.value
  if (!data) return 0
  return data.topCategories.reduce((sum, item) => sum + item.amount, 0)
})

const activeAchievements = computed(() => {
  return reportData.value?.achievements.filter((item) => item.unlocked) ?? []
})

const favoriteCategory = computed(() => reportData.value?.topCategories[0] ?? null)
const reportAvatarSrc = computed(() => {
  const src = reportData.value?.petAvatar
  if (reportAvatarFailed.value || !src) return ''
  return src
})

const peakMonth = computed(() => {
  const data = reportData.value
  if (!data) return null
  return data.monthlyData.find((item) => item.month === data.peakMonth) ?? data.monthlyData[0] ?? null
})

const pages = computed<ReportPage[]>(() => {
  const data = reportData.value
  if (!data) return []

  return [
    {
      key: 'cover',
      kicker: '年度回顾',
      title: `${data.petName} 的 ${data.year} 成长小传`,
      body: `这一年，我们把日常、照顾、照片和小变化都收进了同一本手账。`,
    },
    {
      key: 'overview',
      kicker: '小脚印总览',
      title: `留下了 ${data.totalRecords} 个生活片段`,
      body: `${data.recordingDays} 天有记录，体重、花费、事件和照片一起拼出了 ${data.petName} 的一年。`,
    },
    {
      key: 'months',
      kicker: '月份手账',
      title: `${monthLabel(data.peakMonth)} 最热闹`,
      body: peakMonth.value
        ? `这个月留下了 ${peakMonth.value.records} 条记录，是今年最有存在感的一页。`
        : '今年还没有明显高峰，每个月都在慢慢积累。',
    },
    {
      key: 'weight',
      kicker: '体重小轨迹',
      title: `${data.totalWeights} 次体重观察`,
      body: data.totalWeights > 0
        ? `这些数字不是冷冰冰的曲线，而是你留意健康状态的证据。`
        : `今年还没有体重记录，明年可以从一次轻量称重开始。`,
    },
    {
      key: 'expense',
      kicker: '照顾成本地图',
      title: `记录了 ${data.totalExpenses} 笔花费`,
      body: favoriteCategory.value
        ? `最多投入在「${categoryName(favoriteCategory.value.category)}」，占今年照顾预算的 ${favoriteCategory.value.percent.toFixed(0)}%。`
        : '今年还没有花费分类数据，口粮、医疗、玩具都可以慢慢补齐。',
    },
    {
      key: 'events',
      kicker: '生活事件簿',
      title: `${data.totalEvents} 件小事被记住`,
      body: data.topTags[0]
        ? `「${eventName(data.topTags[0].name)}」出现了 ${data.topTags[0].count} 次，是今年最常被记录的主题。`
        : '洗澡、体检、训练、打卡，这些小事以后都会成为成长线索。',
    },
    {
      key: 'moments',
      kicker: '被记住的瞬间',
      title: data.firstRecord ? `第一条记录在 ${formatDate(data.firstRecord.date)}` : '第一条记录还在路上',
      body: data.largestExpense
        ? `今年最明显的一次照顾投入，是 ${formatCurrency(data.largestExpense.amount)} 的「${categoryName(data.largestExpense.category)}」。`
        : `当第一条记录出现时，${data.petName} 的成长档案就正式开始了。`,
    },
    {
      key: 'finale',
      kicker: '年度称号',
      title: annualTitle(data),
      body: `谢谢你把这些普通日子保存下来。明年，${data.petName} 还会继续制造新的小故事。`,
    },
  ]
})

const current = computed(() => pages.value[currentPage.value])
const currentAccent = computed(() => {
  const key = current.value?.key
  const map: Record<string, string> = {
    cover: '#f5d56a',
    overview: '#8fc7f2',
    months: '#b9a8ef',
    weight: '#8ed7ad',
    expense: '#f5d56a',
    events: '#ee9ab0',
    moments: '#8fc7f2',
    finale: '#8ed7ad',
  }
  return map[key || 'cover'] || '#f5d56a'
})

const shareStats = computed(() => {
  const data = reportData.value
  if (!data) return []
  return [
    { label: '成长片段', value: String(data.totalRecords) },
    { label: '记录天数', value: `${data.recordingDays}` },
    { label: '生活事件', value: `${data.totalEvents}` },
    { label: '照片回忆', value: `${data.totalPhotos}` },
  ]
})

function goNext() {
  if (currentPage.value >= pages.value.length - 1) return
  direction.value = 1
  currentPage.value += 1
}

function goPrev() {
  if (currentPage.value <= 0) return
  direction.value = -1
  currentPage.value -= 1
}

function jumpTo(index: number) {
  direction.value = index >= currentPage.value ? 1 : -1
  currentPage.value = index
}

let wheelLocked = false
function handleWheel(event: WheelEvent) {
  if (wheelLocked || Math.abs(event.deltaY) < 30) return
  wheelLocked = true
  if (event.deltaY > 0) goNext()
  else goPrev()
  window.setTimeout(() => {
    wheelLocked = false
  }, 420)
}

let touchStartY = 0
function handleTouchStart(event: TouchEvent) {
  touchStartY = event.touches[0].clientY
}

function handleTouchEnd(event: TouchEvent) {
  const deltaY = touchStartY - event.changedTouches[0].clientY
  if (Math.abs(deltaY) < 50) return
  if (deltaY > 0) goNext()
  else goPrev()
}

function handleKeydown(event: KeyboardEvent) {
  if (event.key === 'ArrowRight' || event.key === 'ArrowDown') goNext()
  if (event.key === 'ArrowLeft' || event.key === 'ArrowUp') goPrev()
  if (event.key === 'Escape') handleClose()
}

function handleClose() {
  router.back()
}

function handleRestart() {
  direction.value = -1
  currentPage.value = 0
}

function handleSelectYear(selectedYear: number) {
  showYearPicker.value = false
  void router.replace({
    path: '/annual-report',
    query: {
      ...route.query,
      year: String(selectedYear),
    },
  })
}

function formatDate(value?: string): string {
  if (!value) return '某一天'
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return value.slice(0, 10)
  return `${date.getMonth() + 1} 月 ${date.getDate()} 日`
}

function formatCurrency(value: number): string {
  return `¥${Math.round(value).toLocaleString('zh-CN')}`
}

function monthLabel(month: number): string {
  return `${month} 月`
}

function categoryName(category: string): string {
  const map: Record<string, string> = {
    cage: '笼舍',
    perch: '栖木',
    birdFood: '鸟粮',
    bird_food: '鸟粮',
    supplement: '营养品',
    wingClipping: '剪羽',
    food: '口粮',
    medical: '医疗',
    grooming: '护理',
    toys: '玩具',
    toy: '玩具',
    supplies: '日用品',
    other: '其他',
  }
  return map[category] ?? category
}

function eventName(name: string): string {
  const map: Record<string, string> = {
    checkup: '体检',
    bathing: '洗澡',
    nail_trimming: '修甲',
    nailTrimming: '修甲',
    wing_clipping: '剪羽',
    wingClipping: '剪羽',
    training: '训练',
    medication: '用药',
    vaccination: '疫苗',
    deworming: '驱虫',
    grooming: '护理',
    profile_change: '档案更新',
    settings_change: '设置更新',
    other: '其他',
  }
  return map[name] ?? name
}

function monthlyTone(month: MonthBucket): string {
  if (month.records === 0) return 'quiet'
  if (month.month === reportData.value?.peakMonth) return 'peak'
  if (month.weights >= month.events && month.weights > 0) return 'weight'
  if (month.events >= month.weights && month.events > 0) return 'event'
  return 'expense'
}

function categoryPercentWidth(category: CategoryStat): string {
  return `${Math.max(6, Math.min(100, category.percent))}%`
}

function annualTitle(data: AnnualReportData): string {
  if (data.recordingDays >= 180) return '年度陪伴家'
  if (data.totalPhotos >= 30) return '回忆收藏家'
  if (data.totalEvents >= data.totalExpenses && data.totalEvents >= data.totalWeights) return '生活观察员'
  if (data.totalWeights >= data.totalExpenses) return '健康巡检员'
  return '口粮补给官'
}
</script>

<template>
  <div
    class="annual-report"
    tabindex="0"
    @wheel="handleWheel"
    @keydown="handleKeydown"
    @touchstart="handleTouchStart"
    @touchend="handleTouchEnd"
  >
    <div class="paper-texture" />
    <img class="report-doodle doodle-sprout" src="/report-doodles/sprout.svg" alt="" aria-hidden="true" />
    <img class="report-doodle doodle-feather" src="/report-doodles/feather.svg" alt="" aria-hidden="true" />
    <img class="report-doodle doodle-paperclip" src="/report-doodles/paperclip.svg" alt="" aria-hidden="true" />
    <img class="report-doodle doodle-sparkle" src="/report-doodles/sparkle.svg" alt="" aria-hidden="true" />
    <div class="floating-sticker sticker-paw"><PawPrint :size="34" /></div>
    <div class="floating-sticker sticker-heart"><Heart :size="28" /></div>

    <header class="report-topbar">
      <button class="icon-btn" type="button" title="返回" @click="handleClose">
        <X :size="18" />
      </button>
      <div v-if="pages.length" class="progress-track" :style="{ '--active-doodle': currentAccent }" aria-label="报告进度">
        <button
          v-for="(_, index) in pages"
          :key="index"
          type="button"
          class="progress-dot"
          :class="{ active: index === currentPage, passed: index < currentPage }"
          :aria-label="`第 ${index + 1} 页`"
          @click="jumpTo(index)"
        />
      </div>
      <button class="year-switch" type="button" @click="showYearPicker = true">
        <CalendarDays :size="16" />
        <span>{{ year }} 年度小传</span>
      </button>
      <button
        class="icon-btn share-trigger"
        type="button"
        title="分享"
        :disabled="!reportData"
        @click="showShareDialog = true"
      >
        <Share2 :size="18" />
      </button>
    </header>

    <main v-if="isLoading" class="loading-state">
      <div class="loading-card">
        <Sparkles :size="30" />
        <span>正在整理这一年的成长手账...</span>
      </div>
    </main>

    <main v-else-if="reportData && current" class="report-stage">
      <Transition :name="direction > 0 ? 'page-next' : 'page-prev'" mode="out-in">
        <section :key="current.key" class="story-page" :class="`page-${current.key}`">
          <div class="scene-bg" aria-hidden="true" />
          <div class="story-copy">
            <span class="kicker">{{ current.kicker }}</span>
            <h1>{{ current.title }}</h1>
            <p>{{ current.body }}</p>
          </div>

          <div v-if="current.key === 'cover'" class="cover-layout visual-panel">
            <div class="avatar-orbit">
              <div class="avatar-frame">
                <img v-if="reportAvatarSrc" :src="reportAvatarSrc" :alt="reportData.petName" @error="reportAvatarFailed = true" />
                <PawPrint v-else :size="52" />
              </div>
              <span class="orbit-note note-a">成长中</span>
              <span class="orbit-note note-b">{{ reportData.year }}</span>
            </div>
            <div class="cover-ticket">
              <span>Hay!Pet 年度手账</span>
              <strong>{{ annualTitle(reportData) }}</strong>
            </div>
          </div>

          <div v-else-if="current.key === 'overview'" class="footprint-scene visual-panel">
            <div class="big-count">
              <span>这一年</span>
              <strong>{{ reportData.totalRecords }}</strong>
              <em>生活片段</em>
            </div>
            <div class="footprint-path" aria-hidden="true">
              <i v-for="index in 9" :key="index" :style="{ '--step': index }" />
            </div>
            <div class="memory-strip">
              <span><Scale :size="16" />{{ reportData.totalWeights }} 次体重</span>
              <span><Coins :size="16" />{{ reportData.totalExpenses }} 笔花费</span>
              <span><NotebookTabs :size="16" />{{ reportData.totalEvents }} 件小事</span>
              <span><Camera :size="16" />{{ reportData.totalPhotos }} 张照片</span>
            </div>
          </div>

          <div v-else-if="current.key === 'months'" class="month-film visual-panel">
            <div class="film-rail top" />
            <div class="film-track">
              <article
              v-for="month in reportData.monthlyData"
              :key="month.month"
              class="film-frame"
              :class="monthlyTone(month)"
            >
                <span>{{ month.month }} 月</span>
                <strong>{{ month.records }}</strong>
                <small>{{ month.month === reportData.peakMonth ? '最热闹' : '记录' }}</small>
              </article>
            </div>
            <div class="film-rail bottom" />
          </div>

          <div v-else-if="current.key === 'weight'" class="health-certificate visual-panel">
            <div class="cert-header">
              <span>体重观察单</span>
              <strong>{{ reportData.petName }}</strong>
            </div>
            <div class="cert-meter">
              <div class="meter-arc">
                <Scale :size="42" />
              </div>
              <strong>{{ reportData.totalWeights }}</strong>
              <span>体重记录</span>
            </div>
            <div class="cert-footer">
              <div>
                <small>连续记录</small>
                <strong>{{ reportData.maxConsecutiveDays }} 天</strong>
              </div>
              <div class="cert-stamp">
                <CheckCircle2 :size="18" />
                {{ reportData.totalWeights >= 10 ? '基础良好' : '继续观察' }}
              </div>
            </div>
          </div>

          <div v-else-if="current.key === 'expense'" class="care-ledger visual-panel">
            <div class="ledger-cover">
              <span>照顾账本</span>
              <strong>{{ formatCurrency(totalExpenseAmount) }}</strong>
              <small>年度照顾投入</small>
            </div>
            <div class="ledger-lines">
              <article v-for="item in reportData.topCategories.slice(0, 4)" :key="item.category">
                <div>
                  <span>{{ categoryName(item.category) }}</span>
                  <small>{{ item.count }} 笔</small>
                </div>
                <strong>{{ item.percent.toFixed(0) }}%</strong>
                <i :style="{ width: categoryPercentWidth(item) }" />
              </article>
            </div>
          </div>

          <div v-else-if="current.key === 'events'" class="journal-spread visual-panel">
            <div class="journal-page main-note">
              <NotebookTabs :size="24" />
              <span>最常记录</span>
              <strong>{{ reportData.topTags[0] ? eventName(reportData.topTags[0].name) : '第一则小日记' }}</strong>
              <small>{{ reportData.topTags[0] ? `${reportData.topTags[0].count} 次出现` : '从体检、洗澡或训练开始' }}</small>
            </div>
            <div class="journal-tabs">
              <span v-for="tag in reportData.topTags.slice(1, 5)" :key="tag.name">
                {{ eventName(tag.name) }} / {{ tag.count }}
              </span>
            </div>
          </div>

          <div v-else-if="current.key === 'moments'" class="memory-tickets visual-panel">
            <article class="moment-card">
              <CalendarDays :size="20" />
              <span>第一条记录</span>
              <strong>{{ reportData.firstRecord ? formatDate(reportData.firstRecord.date) : '还未开始' }}</strong>
            </article>
            <article class="moment-card">
              <Coins :size="20" />
              <span>最大单笔照顾</span>
              <strong>{{ reportData.largestExpense ? formatCurrency(reportData.largestExpense.amount) : '暂无' }}</strong>
            </article>
            <article class="moment-card">
              <Award :size="20" />
              <span>已解锁徽章</span>
              <strong>{{ activeAchievements.length }} 枚</strong>
            </article>
          </div>

          <div v-else class="finale-card visual-panel">
            <div class="badge-ring">
              <Award :size="54" />
            </div>
            <strong>{{ annualTitle(reportData) }}</strong>
            <span>{{ reportData.petName }} 的 {{ reportData.year }} 年度称号</span>
            <div class="final-actions">
              <button type="button" class="report-btn secondary" @click="handleRestart">
                <RefreshCw :size="17" />
                再看一遍
              </button>
              <button type="button" class="report-btn primary" @click="showShareDialog = true">
                <Share2 :size="17" />
                生成海报
              </button>
            </div>
          </div>
          <div v-if="currentPage < pages.length - 1" class="swipe-cue">滑动继续</div>
        </section>
      </Transition>
    </main>

    <main v-else class="loading-state">
      <div class="loading-card">
        <span>无法加载年度报告数据</span>
        <button type="button" class="report-btn primary" @click="handleClose">返回</button>
      </div>
    </main>

    <ShareDialog
      v-if="reportData"
      v-model:visible="showShareDialog"
      :year="reportData.year"
      :pet-name="reportData.petName"
      :pet-avatar="reportData.petAvatar"
      pet-type="parrot"
      :stats="shareStats"
      :achievements="[annualTitle(reportData), ...activeAchievements.slice(0, 3).map((item) => item.nameKey)]"
      :share-link="shareLink"
    />

    <YearPickerDialog
      :visible="showYearPicker"
      @close="showYearPicker = false"
      @select="handleSelectYear"
    />
  </div>
</template>

<style scoped>
.annual-report {
  --report-panel-bg: color-mix(in srgb, var(--color-bg-elevated) 82%, transparent);
  --report-soft-bg: color-mix(in srgb, var(--color-bg-elevated) 72%, transparent);
  --report-grid-line: rgba(22, 22, 22, 0.06);
  --report-muted-fill: color-mix(in srgb, var(--color-text-secondary) 16%, transparent);
  --report-ink: #171717;
  --report-paper: #f7f4ef;
  --report-paper-deep: #ebe6dd;
  --doodle-yellow: #f5d56a;
  --doodle-blue: #8fc7f2;
  --doodle-mint: #8ed7ad;
  --doodle-rose: #ee9ab0;
  --doodle-lilac: #b9a8ef;
  --color-primary: #171717;
  --color-primary-hover: #000;
  --color-primary-bg: rgba(23, 23, 23, 0.07);
  --color-warning: #4a4a4a;
  --color-success: #353535;
  --color-border: rgba(23, 23, 23, 0.24);
  --color-text: #171717;
  --color-text-secondary: #5a5a5a;
  --color-bg: var(--report-paper);
  --color-bg-elevated: rgba(255, 255, 255, 0.86);
  --color-bg-secondary: var(--report-paper-deep);

  position: fixed;
  inset: 0;
  z-index: 1000;
  overflow: hidden;
  color: var(--color-text);
  background:
    linear-gradient(90deg, rgba(23, 23, 23, 0.025) 0 1px, transparent 1px),
    linear-gradient(0deg, rgba(23, 23, 23, 0.025) 0 1px, transparent 1px),
    var(--report-paper);
  background-size: 24px 24px, 24px 24px, auto;
  outline: none;
  font-family: var(--font-handwrite, var(--font-family, sans-serif));
}

:global(.dark) .annual-report {
  --report-panel-bg: color-mix(in srgb, var(--color-bg-elevated) 88%, transparent);
  --report-soft-bg: color-mix(in srgb, var(--color-bg-secondary) 76%, transparent);
  --report-grid-line: rgba(23, 23, 23, 0.06);
  --report-muted-fill: color-mix(in srgb, var(--color-text-secondary) 22%, transparent);

  background:
    linear-gradient(90deg, rgba(23, 23, 23, 0.025) 0 1px, transparent 1px),
    linear-gradient(0deg, rgba(23, 23, 23, 0.025) 0 1px, transparent 1px),
    var(--report-paper);
  background-size: 24px 24px, 24px 24px, auto;
}

.paper-texture {
  position: absolute;
  inset: 0;
  pointer-events: none;
  opacity: 0.28;
  background-image:
    linear-gradient(var(--report-grid-line) 1px, transparent 1px),
    linear-gradient(90deg, var(--report-grid-line) 1px, transparent 1px);
  background-size: 24px 24px;
}

.report-doodle {
  position: absolute;
  z-index: 1;
  width: clamp(4.5rem, 10vw, 9rem);
  pointer-events: none;
  opacity: 0.76;
  filter: saturate(0.72) contrast(1.08) drop-shadow(0 10px 18px rgba(0, 0, 0, 0.08));
  animation: doodleDrift 7s ease-in-out infinite;
}

.doodle-sprout {
  left: clamp(1rem, 6vw, 5rem);
  top: clamp(7rem, 18vh, 12rem);
  transform: rotate(-12deg);
}

.doodle-feather {
  right: clamp(1.5rem, 7vw, 6rem);
  bottom: clamp(5rem, 14vh, 9rem);
  transform: rotate(13deg);
  animation-delay: 1.3s;
}

.doodle-paperclip {
  right: clamp(4.5rem, 18vw, 16rem);
  top: clamp(5.2rem, 12vh, 8rem);
  width: clamp(3.6rem, 7vw, 6rem);
  transform: rotate(18deg);
  animation-delay: 2.1s;
}

.doodle-sparkle {
  left: clamp(2rem, 16vw, 14rem);
  bottom: clamp(4rem, 10vh, 7rem);
  width: clamp(3.8rem, 8vw, 6.5rem);
  transform: rotate(-6deg);
  animation-delay: 0.7s;
}

.floating-sticker {
  position: absolute;
  z-index: 1;
  display: grid;
  place-items: center;
  color: var(--doodle-rose);
  opacity: 0.32;
  animation: floatSticker 5s ease-in-out infinite;
}

.sticker-paw {
  left: 7vw;
  bottom: 16vh;
}

.sticker-heart {
  right: 9vw;
  top: 22vh;
  color: var(--doodle-blue);
  animation-delay: 1.2s;
}

.report-topbar {
  position: absolute;
  z-index: 20;
  inset: 0;
  pointer-events: none;
}

.year-switch {
  position: absolute;
  top: max(1rem, env(safe-area-inset-top));
  left: 50%;
  display: inline-flex;
  min-height: 44px;
  align-items: center;
  gap: 0.45rem;
  padding: 0 1rem;
  border: 2px solid var(--color-border);
  border-radius: var(--radius-full);
  background: color-mix(in srgb, var(--color-bg-elevated) 92%, transparent);
  color: var(--color-text);
  font-weight: 900;
  box-shadow: var(--sketch-shadow);
  cursor: pointer;
  pointer-events: auto;
  transform: translateX(-50%) rotate(-1deg);
  transition: transform var(--duration-fast) var(--ease-out), border-color var(--duration-fast) var(--ease-out);
}

.year-switch svg {
  color: var(--color-primary);
}

.year-switch:hover {
  border-color: var(--color-primary);
  transform: translateX(-50%) translateY(-1px) rotate(1deg);
}

.icon-btn,
.report-btn {
  min-height: auto;
  font-family: var(--font-handwrite, sans-serif);
}

.icon-btn {
  position: absolute;
  top: max(1rem, env(safe-area-inset-top));
  width: 44px;
  height: 44px;
  display: grid;
  place-items: center;
  border-radius: var(--radius-full);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
  box-shadow: var(--sketch-shadow);
  cursor: pointer;
  pointer-events: auto;
  transition: all var(--duration-fast) var(--ease-out);
}

.icon-btn:first-child {
  left: 1rem;
}

.share-trigger {
  right: 1rem;
}

.icon-btn:hover:not(:disabled) {
  color: var(--color-primary);
  border-color: var(--color-primary);
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow-lg);
}

.icon-btn:disabled {
  opacity: 0.45;
  cursor: not-allowed;
}

.progress-track {
  position: absolute;
  left: 50%;
  bottom: max(1.75rem, calc(env(safe-area-inset-bottom) + 1rem));
  width: auto;
  min-height: auto;
  display: flex;
  flex-direction: row;
  align-items: center;
  justify-content: center;
  gap: 0.4rem;
  padding: 0.42rem 0.62rem;
  border-radius: var(--radius-full);
  border: 2px solid var(--color-border);
  background: color-mix(in srgb, var(--color-bg-elevated) 62%, transparent);
  backdrop-filter: blur(12px);
  box-shadow: var(--sketch-shadow);
  pointer-events: auto;
  transform: translateX(-50%);
}

.progress-dot {
  width: 0.9rem;
  height: 0.45rem;
  flex: 0 0 auto;
  min-height: auto;
  border: 0;
  border-radius: var(--radius-full);
  background: rgba(99, 110, 114, 0.18);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
}

.progress-dot.active,
.progress-dot.passed {
  background: var(--active-doodle, var(--color-primary));
}

.progress-dot.active {
  width: 2rem;
  height: 0.45rem;
}

.loading-state,
.report-stage {
  position: relative;
  z-index: 2;
  min-height: 100dvh;
}

.loading-state {
  display: grid;
  place-items: center;
  padding: 1.5rem;
}

.loading-card {
  display: flex;
  align-items: center;
  gap: 0.8rem;
  padding: 1rem 1.25rem;
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  box-shadow: var(--sketch-shadow-lg);
  color: var(--color-text);
}

.story-page {
  position: relative;
  min-height: 100dvh;
  width: 100vw;
  display: block;
  overflow: hidden;
  padding: 0;
  --active-doodle: var(--doodle-yellow);
}

.story-page::after {
  content: "";
  position: absolute;
  z-index: 1;
  right: clamp(1rem, 8vw, 7rem);
  top: clamp(7rem, 18vh, 11rem);
  width: clamp(5rem, 13vw, 9rem);
  height: 1.15rem;
  border-radius: 999px;
  background: color-mix(in srgb, var(--active-doodle) 48%, transparent);
  opacity: 0.38;
  transform: rotate(-7deg);
  pointer-events: none;
  animation: markerSwipe 0.7s cubic-bezier(0.34, 1, 0.64, 1) both;
}

.page-overview { --active-doodle: var(--doodle-blue); }
.page-months { --active-doodle: var(--doodle-lilac); }
.page-weight { --active-doodle: var(--doodle-mint); }
.page-expense { --active-doodle: var(--doodle-yellow); }
.page-events { --active-doodle: var(--doodle-rose); }
.page-moments { --active-doodle: var(--doodle-blue); }
.page-finale { --active-doodle: var(--doodle-mint); }

.scene-bg {
  position: absolute;
  inset: 0;
  z-index: 0;
  pointer-events: none;
  background:
    radial-gradient(circle at 22% 28%, rgba(23, 23, 23, 0.08), transparent 24%),
    radial-gradient(circle at 72% 68%, rgba(23, 23, 23, 0.06), transparent 28%);
}

.page-cover .scene-bg {
  background:
    radial-gradient(circle at 52% 42%, color-mix(in srgb, var(--doodle-yellow) 24%, transparent), transparent 30%),
    radial-gradient(circle at 72% 18%, color-mix(in srgb, var(--doodle-rose) 16%, transparent), transparent 26%);
}

.page-overview .scene-bg {
  background:
    radial-gradient(circle at 50% 45%, color-mix(in srgb, var(--doodle-blue) 28%, transparent), transparent 31%),
    radial-gradient(circle at 16% 74%, color-mix(in srgb, var(--doodle-mint) 16%, transparent), transparent 24%);
}

.page-months .scene-bg {
  background:
    linear-gradient(115deg, transparent 0 44%, color-mix(in srgb, var(--color-primary) 10%, transparent) 44% 56%, transparent 56%),
    radial-gradient(circle at 80% 20%, rgba(23, 23, 23, 0.06), transparent 26%);
}

.page-weight .scene-bg {
  background:
    radial-gradient(circle at 72% 48%, color-mix(in srgb, var(--doodle-mint) 24%, transparent), transparent 30%),
    linear-gradient(90deg, color-mix(in srgb, var(--color-success) 8%, transparent), transparent 45%);
}

.page-expense .scene-bg {
  background:
    radial-gradient(circle at 25% 52%, color-mix(in srgb, var(--doodle-yellow) 24%, transparent), transparent 28%),
    linear-gradient(135deg, transparent, color-mix(in srgb, var(--color-primary) 10%, transparent));
}

.page-events .scene-bg {
  background:
    radial-gradient(circle at 76% 34%, color-mix(in srgb, var(--doodle-rose) 24%, transparent), transparent 28%),
    radial-gradient(circle at 28% 78%, color-mix(in srgb, var(--doodle-yellow) 14%, transparent), transparent 24%);
}

.page-moments .scene-bg {
  background:
    radial-gradient(circle at 50% 50%, rgba(23, 23, 23, 0.07), transparent 32%),
    linear-gradient(180deg, transparent, color-mix(in srgb, var(--color-bg-secondary) 58%, transparent));
}

.page-finale .scene-bg {
  background:
    radial-gradient(circle at 50% 38%, rgba(23, 23, 23, 0.08), transparent 30%),
    radial-gradient(circle at 50% 76%, rgba(23, 23, 23, 0.05), transparent 24%);
}

.story-copy {
  position: absolute;
  z-index: 3;
  left: clamp(1.25rem, 7vw, 7rem);
  top: clamp(5.5rem, 13vh, 8rem);
  max-width: min(42rem, 78vw);
  animation: copySketchIn 0.56s cubic-bezier(0.34, 1, 0.64, 1) both;
}

.page-cover .story-copy,
.page-finale .story-copy {
  left: 50%;
  top: clamp(5.25rem, 11vh, 7rem);
  width: min(52rem, calc(100vw - 2rem));
  text-align: center;
  transform: translateX(-50%);
}

.page-overview .story-copy {
  left: 50%;
  top: clamp(5.4rem, 10vh, 7rem);
  max-width: min(54rem, calc(100vw - 2rem));
  text-align: center;
  transform: translateX(-50%);
}

.page-months .story-copy,
.page-events .story-copy {
  top: auto;
  bottom: clamp(4.8rem, 10vh, 7rem);
}

.page-weight .story-copy,
.page-expense .story-copy,
.page-moments .story-copy {
  left: auto;
  right: clamp(1.25rem, 7vw, 7rem);
  top: clamp(5.6rem, 14vh, 8rem);
  max-width: min(34rem, 74vw);
}

.kicker {
  position: relative;
  overflow: hidden;
  display: inline-flex;
  margin-bottom: 1rem;
  padding: 0.45rem 0.75rem;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-primary);
  font-size: 0.78rem;
  font-weight: 800;
  box-shadow: var(--sketch-shadow);
}

.kicker::before {
  content: "";
  position: absolute;
  inset: 58% 0.35rem 0.22rem;
  z-index: -1;
  border-radius: 999px;
  background: color-mix(in srgb, var(--active-doodle) 46%, transparent);
}

.story-copy h1 {
  margin: 0;
  color: var(--color-text);
  font-size: clamp(2.4rem, 6vw, 5.5rem);
  line-height: 1.02;
  letter-spacing: 0;
  text-wrap: balance;
}

.story-copy p {
  max-width: 29rem;
  margin: 1.25rem 0 0;
  color: var(--color-text-secondary);
  font-size: clamp(1rem, 1.8vw, 1.25rem);
  line-height: 1.8;
}

.visual-panel {
  position: relative;
  z-index: 2;
  border-radius: 0;
  border: 0;
  background: transparent;
  box-shadow: none;
  overflow: visible;
  animation: panelPasteIn 0.62s 0.08s cubic-bezier(0.34, 1.2, 0.64, 1) both;
}

.cover-layout {
  position: absolute;
  inset: 0;
  display: grid;
  place-items: center;
}

.avatar-orbit {
  position: relative;
  width: min(64vw, 23rem);
  aspect-ratio: 1;
  display: grid;
  place-items: center;
  border-radius: 52% 48% 46% 54%;
  background:
    radial-gradient(circle, var(--color-primary-bg), transparent 64%),
    var(--report-soft-bg);
}

.avatar-frame {
  width: 58%;
  aspect-ratio: 1;
  display: grid;
  place-items: center;
  border-radius: 44% 56% 50% 50%;
  border: 3px solid var(--color-primary);
  background: var(--color-bg-elevated);
  color: var(--color-primary);
  overflow: hidden;
  box-shadow: 0 18px 50px rgba(0, 0, 0, 0.12);
}

.avatar-frame img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.orbit-note {
  position: absolute;
  padding: 0.5rem 0.75rem;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  font-weight: 800;
  box-shadow: var(--sketch-shadow);
}

.note-a {
  left: 5%;
  top: 18%;
  transform: rotate(-8deg);
}

.note-b {
  right: 6%;
  bottom: 17%;
  color: var(--color-primary);
  transform: rotate(7deg);
}

.cover-ticket {
  position: absolute;
  left: 50%;
  right: auto;
  bottom: clamp(4.5rem, 9vh, 6rem);
  width: min(31rem, calc(100vw - 2rem));
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 1rem;
  padding: 0.9rem 1rem;
  border-radius: var(--sketch-radius);
  background: var(--color-bg-elevated);
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow-lg);
  transform: translateX(-50%) rotate(-1deg);
}

.cover-ticket span {
  color: var(--color-text-secondary);
}

.cover-ticket strong {
  color: var(--color-primary);
}

.footprint-scene,
.month-film,
.health-certificate,
.care-ledger,
.journal-spread,
.memory-tickets,
.finale-card {
  position: absolute;
  inset: 0;
  padding: 0;
}

.footprint-scene {
  display: block;
}

.big-count {
  position: absolute;
  left: 50%;
  top: 54%;
  z-index: 2;
  display: flex;
  width: min(62vw, 34rem);
  aspect-ratio: 1;
  flex-direction: column;
  justify-content: center;
  align-items: center;
  border-radius: 42% 58% 52% 48%;
  background:
    radial-gradient(circle, var(--color-primary-bg), transparent 68%),
    var(--report-soft-bg);
  transform: translate(-50%, -50%);
}

.big-count span,
.big-count em {
  color: var(--color-text-secondary);
  font-size: 0.8rem;
  font-style: normal;
  font-weight: 900;
  letter-spacing: 0.12em;
  text-transform: uppercase;
}

.big-count strong {
  color: var(--color-primary);
  font-size: clamp(5rem, 14vw, 9rem);
  line-height: 0.85;
}

.footprint-path {
  position: absolute;
  inset: 0;
  pointer-events: none;
}

.footprint-path i {
  position: absolute;
  left: calc(10% + var(--step) * 9%);
  top: calc(84% - var(--step) * 7%);
  width: 1.15rem;
  height: 1.55rem;
  border-radius: 55% 45% 52% 48%;
  background: var(--color-primary);
  opacity: calc(0.13 + var(--step) * 0.035);
  transform: rotate(calc(-24deg + var(--step) * 8deg));
}

.memory-strip {
  position: absolute;
  z-index: 4;
  left: 50%;
  bottom: clamp(4.3rem, 8vh, 5.5rem);
  width: min(46rem, calc(100vw - 2rem));
  z-index: 2;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0.65rem;
  transform: translateX(-50%);
}

.memory-strip span {
  display: inline-flex;
  align-items: center;
  gap: 0.45rem;
  padding: 0.75rem;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text);
  font-weight: 800;
  animation: itemPopIn 0.46s cubic-bezier(0.34, 1.25, 0.64, 1) both;
}

.memory-strip svg {
  color: var(--color-primary);
}

.memory-strip span:nth-child(1),
.film-frame:nth-child(1),
.ledger-lines article:nth-child(1),
.journal-tabs span:nth-child(1),
.moment-card:nth-child(1) {
  animation-delay: 0.12s;
}

.memory-strip span:nth-child(2),
.film-frame:nth-child(2),
.ledger-lines article:nth-child(2),
.journal-tabs span:nth-child(2),
.moment-card:nth-child(2) {
  animation-delay: 0.17s;
}

.memory-strip span:nth-child(3),
.film-frame:nth-child(3),
.ledger-lines article:nth-child(3),
.journal-tabs span:nth-child(3),
.moment-card:nth-child(3) {
  animation-delay: 0.22s;
}

.memory-strip span:nth-child(4),
.film-frame:nth-child(4),
.ledger-lines article:nth-child(4),
.journal-tabs span:nth-child(4) {
  animation-delay: 0.27s;
}

.month-film {
  left: 50%;
  top: 46%;
  width: min(74rem, 112vw);
  height: min(45rem, 64vh);
  display: grid;
  align-content: center;
  gap: 1rem;
  background:
    linear-gradient(90deg, transparent 0 4%, var(--report-soft-bg) 4% 96%, transparent 96%),
    var(--report-panel-bg);
  transform: translate(-50%, -50%) rotate(-4deg);
}

.film-rail {
  height: 1.2rem;
  border-radius: var(--radius-full);
  background: repeating-linear-gradient(
    90deg,
    var(--color-border) 0 0.75rem,
    transparent 0.75rem 1.35rem
  );
  opacity: 0.8;
}

.film-track {
  display: grid;
  grid-template-columns: repeat(6, minmax(0, 1fr));
  gap: 0.65rem;
}

.film-frame {
  min-height: 7.3rem;
  display: flex;
  flex-direction: column;
  justify-content: center;
  align-items: center;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
  animation: itemPopIn 0.46s cubic-bezier(0.34, 1.25, 0.64, 1) both;
}

.film-frame strong {
  color: var(--color-text);
  font-size: 2.1rem;
  line-height: 1;
}

.film-frame span,
.film-frame small {
  font-weight: 800;
}

.film-frame.peak {
  color: var(--color-primary);
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
  transform: rotate(-2deg) scale(1.04);
}

.film-frame.weight {
  background: color-mix(in srgb, var(--color-success) 16%, var(--color-bg-elevated));
}

.film-frame.event {
  background: color-mix(in srgb, #5f8fc9 16%, var(--color-bg-elevated));
}

.film-frame.expense {
  background: color-mix(in srgb, var(--color-warning) 18%, var(--color-bg-elevated));
}

.film-frame.quiet {
  opacity: 0.48;
}

.health-certificate {
  left: clamp(1.25rem, 8vw, 8rem);
  top: 50%;
  width: min(36rem, 82vw);
  min-height: min(34rem, 68vh);
  display: grid;
  grid-template-rows: auto 1fr auto;
  gap: 1.2rem;
  padding: clamp(1.2rem, 3vw, 2rem);
  border-radius: var(--sketch-radius-lg);
  border: 2px solid var(--color-border);
  background: var(--report-panel-bg);
  box-shadow: var(--sketch-shadow-lg);
  transform: translateY(-45%) rotate(-1.5deg);
}

.cert-header,
.cert-footer {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 1rem;
  border-bottom: 2px solid var(--color-border);
}

.cert-header {
  padding-bottom: 0.9rem;
}

.cert-header span,
.cert-footer small {
  color: var(--color-text-secondary);
  font-weight: 900;
  letter-spacing: 0.1em;
  text-transform: uppercase;
}

.cert-header strong {
  color: var(--color-text);
}

.cert-meter {
  display: grid;
  place-items: center;
  text-align: center;
}

.meter-arc {
  width: min(44vw, 11rem);
  aspect-ratio: 1;
  display: grid;
  place-items: center;
  border-radius: 50%;
  border: 3px solid var(--color-success);
  color: var(--color-success);
  background: color-mix(in srgb, var(--color-success) 14%, var(--color-bg-elevated));
}

.cert-meter strong {
  margin-top: -0.35rem;
  color: var(--color-text);
  font-size: clamp(4rem, 12vw, 7rem);
  line-height: 0.9;
}

.cert-meter span {
  color: var(--color-text-secondary);
  font-weight: 900;
}

.cert-footer {
  padding-top: 1rem;
  border-top: 2px solid var(--color-border);
  border-bottom: 0;
}

.cert-footer div:first-child {
  display: flex;
  flex-direction: column;
  gap: 0.25rem;
}

.cert-footer strong {
  color: var(--color-text);
  font-size: 1.4rem;
}

.cert-stamp {
  display: flex;
  align-items: center;
  gap: 0.45rem;
  padding: 0.55rem 0.75rem;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-success);
  color: var(--color-success);
  font-weight: 900;
  transform: rotate(-4deg);
}

.care-ledger {
  left: clamp(1.25rem, 7vw, 7rem);
  top: 51%;
  width: min(42rem, 86vw);
  min-height: min(30rem, 64vh);
  display: grid;
  grid-template-columns: 0.85fr 1.15fr;
  gap: 1rem;
  align-items: stretch;
  padding: clamp(1rem, 2.6vw, 1.6rem);
  border-radius: var(--sketch-radius-lg);
  border: 2px solid var(--color-border);
  background: var(--report-panel-bg);
  box-shadow: var(--sketch-shadow-lg);
  transform: translateY(-45%) rotate(1.5deg);
}

.ledger-cover {
  display: flex;
  flex-direction: column;
  justify-content: center;
  padding: 1.1rem;
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-primary);
  background: var(--color-primary-bg);
  transform: rotate(-2deg);
}

.ledger-cover span,
.ledger-cover small {
  color: var(--color-text-secondary);
  font-weight: 900;
}

.ledger-cover strong {
  margin: 0.5rem 0;
  color: var(--color-primary);
  font-size: clamp(2.4rem, 6vw, 4.2rem);
  line-height: 1;
}

.ledger-lines {
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 0.8rem;
}

.ledger-lines article {
  position: relative;
  overflow: hidden;
  display: grid;
  grid-template-columns: 1fr auto;
  gap: 0.6rem;
  padding: 0.85rem;
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  animation: itemPopIn 0.42s cubic-bezier(0.34, 1.25, 0.64, 1) both;
}

.ledger-lines article i {
  position: absolute;
  left: 0;
  bottom: 0;
  height: 0.35rem;
  border-radius: var(--radius-full);
  background: linear-gradient(90deg, var(--color-primary), var(--color-warning));
}

.ledger-lines span,
.ledger-lines strong {
  color: var(--color-text);
  font-weight: 900;
}

.ledger-lines small {
  display: block;
  margin-top: 0.15rem;
  color: var(--color-text-secondary);
}

.journal-spread {
  right: clamp(1.25rem, 7vw, 7rem);
  top: 50%;
  width: min(43rem, 86vw);
  min-height: min(31rem, 66vh);
  display: grid;
  grid-template-columns: 1.15fr 0.85fr;
  gap: 1rem;
  align-items: center;
  transform: translateY(-48%);
}

.journal-page {
  min-height: 22rem;
  display: flex;
  flex-direction: column;
  justify-content: center;
  gap: 0.7rem;
  padding: 1.4rem;
  border-radius: var(--sketch-radius-lg);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  box-shadow: var(--sketch-shadow);
  transform: rotate(-2deg);
}

.journal-page svg {
  color: var(--color-primary);
}

.journal-page span,
.journal-page small {
  color: var(--color-text-secondary);
  font-weight: 900;
  text-transform: uppercase;
}

.journal-page strong {
  color: var(--color-text);
  font-size: clamp(2.2rem, 6vw, 4rem);
  line-height: 1.05;
}

.journal-tabs {
  display: grid;
  gap: 0.65rem;
}

.journal-tabs span {
  padding: 0.75rem;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-border);
  background: var(--report-soft-bg);
  color: var(--color-text);
  font-weight: 800;
  transform: rotate(1deg);
  animation: itemPopIn 0.42s cubic-bezier(0.34, 1.25, 0.64, 1) both;
}

.journal-tabs span:nth-child(even) {
  transform: rotate(-1.5deg);
}

.memory-tickets {
  left: clamp(1.25rem, 8vw, 8rem);
  top: 52%;
  width: min(34rem, 82vw);
  min-height: min(27rem, 58vh);
  display: grid;
  gap: 1rem;
  align-content: center;
  transform: translateY(-45%) rotate(-1deg);
}

.moment-card {
  display: grid;
  grid-template-columns: 2.5rem 1fr auto;
  align-items: center;
  gap: 0.8rem;
  padding: 1rem;
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  animation: itemPopIn 0.44s cubic-bezier(0.34, 1.25, 0.64, 1) both;
}

.moment-card svg {
  color: var(--color-primary);
}

.moment-card span {
  color: var(--color-text-secondary);
}

.moment-card strong {
  color: var(--color-text);
  font-size: 1.2rem;
}

.finale-card {
  position: absolute;
  inset: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  text-align: center;
  gap: 0.85rem;
}

.swipe-cue {
  position: absolute;
  z-index: 8;
  left: 50%;
  bottom: max(0.35rem, env(safe-area-inset-bottom));
  color: var(--color-text-secondary);
  font-size: 0.78rem;
  font-weight: 900;
  letter-spacing: 0.14em;
  transform: translateX(-50%);
  animation: cueFloat 1.8s ease-in-out infinite;
}

.badge-ring {
  width: 8rem;
  height: 8rem;
  display: grid;
  place-items: center;
  border-radius: 50%;
  border: 3px solid var(--color-primary);
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.finale-card > strong {
  font-size: clamp(2rem, 5vw, 4rem);
  color: var(--color-text);
}

.finale-card > span {
  color: var(--color-text-secondary);
}

.final-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 0.75rem;
  margin-top: 1rem;
}

.report-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 0.45rem;
  min-height: 40px;
  padding: 0.65rem 1rem;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow);
  cursor: pointer;
  font-weight: 800;
  transition: all var(--duration-fast) var(--ease-out);
}

.report-btn.primary {
  color: var(--color-bg-elevated);
  background: linear-gradient(135deg, var(--color-primary), var(--color-primary-hover));
  border-color: var(--color-primary-hover);
}

.report-btn.secondary {
  color: var(--color-text);
  background: var(--color-bg-elevated);
}

.report-btn:hover {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow-lg);
}

.page-next-enter-active,
.page-next-leave-active,
.page-prev-enter-active,
.page-prev-leave-active {
  transition: all 0.42s cubic-bezier(0.34, 1, 0.64, 1);
}

.page-next-enter-from,
.page-prev-leave-to {
  opacity: 0;
  transform: translateY(28px) rotate(1deg);
}

.page-next-leave-to,
.page-prev-enter-from {
  opacity: 0;
  transform: translateY(-28px) rotate(-1deg);
}

@keyframes floatSticker {
  0%, 100% { transform: translateY(0) rotate(-6deg); }
  50% { transform: translateY(-10px) rotate(4deg); }
}

@keyframes doodleDrift {
  0%, 100% { translate: 0 0; scale: 1; }
  50% { translate: 0 -8px; scale: 1.03; }
}

@keyframes markerSwipe {
  from { opacity: 0; clip-path: inset(0 100% 0 0); }
  to { opacity: 0.38; clip-path: inset(0 0 0 0); }
}

@keyframes copySketchIn {
  from {
    opacity: 0;
    translate: 0 18px;
  }
  to {
    opacity: 1;
    translate: 0 0;
  }
}

@keyframes panelPasteIn {
  from {
    opacity: 0;
    translate: 0 34px;
    scale: 0.98;
  }
  to {
    opacity: 1;
    translate: 0 0;
    scale: 1;
  }
}

@keyframes itemPopIn {
  from {
    opacity: 0;
    translate: 0 12px;
    scale: 0.98;
  }
  to {
    opacity: 1;
    translate: 0 0;
    scale: 1;
  }
}

@keyframes cueFloat {
  0%, 100% { opacity: 0.38; transform: translate(-50%, 0); }
  50% { opacity: 0.82; transform: translate(-50%, -5px); }
}

@media (prefers-reduced-motion: reduce) {
  .annual-report *,
  .annual-report *::before,
  .annual-report *::after {
    animation-duration: 0.001ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.001ms !important;
  }
}

@media (max-width: 820px) {
  .story-page {
    width: 100vw;
    padding-bottom: 5.5rem;
  }

  .story-copy {
    left: 1.1rem;
    right: 1.1rem;
    top: 5.4rem;
    max-width: none;
  }

  .page-cover .story-copy,
  .page-overview .story-copy,
  .page-finale .story-copy {
    left: 50%;
    right: auto;
  }

  .page-months .story-copy {
    top: auto;
    bottom: 4.5rem;
  }

  .page-events .story-copy {
    top: 5.4rem;
    bottom: auto;
  }

  .page-weight .story-copy,
  .page-expense .story-copy,
  .page-moments .story-copy {
    left: 1.1rem;
    right: 1.1rem;
    top: 5.4rem;
  }

  .visual-panel {
    min-height: auto;
  }

  .health-certificate,
  .care-ledger,
  .journal-spread,
  .memory-tickets {
    left: 50%;
    right: auto;
    width: min(36rem, calc(100vw - 2rem));
    transform: translateX(-50%);
  }

  .health-certificate {
    top: 45vh;
    bottom: auto;
    min-height: auto;
  }

  .journal-spread {
    top: 47vh;
    bottom: auto;
    min-height: auto;
  }

  .memory-tickets {
    top: 46vh;
    bottom: auto;
    min-height: auto;
  }

  .page-months .month-film {
    top: 44%;
    width: 120vw;
    height: 48vh;
  }

  .memory-strip {
    bottom: 4rem;
  }
}

@media (max-width: 560px) {
  .report-topbar {
    inset: 0;
  }

  .icon-btn {
    width: 40px;
    height: 40px;
  }

  .progress-track {
    left: 50%;
    right: auto;
    top: auto;
    bottom: max(3.2rem, calc(env(safe-area-inset-bottom) + 2.6rem));
    padding: 0.42rem 0.55rem;
    transform: translateX(-50%);
  }

  .progress-dot {
    width: 0.85rem;
    height: 0.42rem;
  }

  .progress-dot.active {
    width: 1.8rem;
    height: 0.42rem;
  }

  .story-page {
    width: 100vw;
    padding-bottom: 6.5rem;
  }

  .story-copy h1 {
    font-size: clamp(2rem, 12vw, 3.35rem);
  }

  .story-copy p {
    font-size: 0.98rem;
    line-height: 1.7;
  }

  .cover-layout {
    min-height: 100dvh;
  }

  .memory-strip,
  .care-ledger,
  .journal-spread {
    grid-template-columns: 1fr;
  }

  .footprint-scene,
  .month-film,
  .health-certificate,
  .care-ledger,
  .journal-spread,
  .memory-tickets {
    min-height: auto;
  }

  .film-track {
    grid-template-columns: repeat(3, minmax(0, 1fr));
  }

  .film-frame {
    min-height: 5.1rem;
  }

  .ledger-cover,
  .journal-page {
    min-height: 10.5rem;
  }

  .big-count {
    width: min(86vw, 23rem);
    top: 48%;
  }

  .memory-strip {
    grid-template-columns: 1fr 1fr;
    width: calc(100vw - 1.25rem);
    gap: 0.45rem;
  }

  .memory-strip span {
    padding: 0.55rem;
    font-size: 0.78rem;
  }

  .health-certificate,
  .care-ledger,
  .journal-spread,
  .memory-tickets {
    left: 50%;
    right: auto;
    width: calc(100vw - 2rem);
    transform: translateX(-50%);
  }

  .health-certificate {
    top: 45vh;
    padding: 1rem;
    gap: 0.75rem;
  }

  .care-ledger {
    top: 40vh;
    max-height: 40vh;
    overflow: hidden;
    padding: 0.9rem;
    gap: 0.7rem;
  }

  .journal-spread {
    top: 40vh;
    gap: 0.7rem;
  }

  .journal-page {
    min-height: 8.2rem;
    padding: 0.95rem;
  }

  .journal-page strong {
    font-size: clamp(1.9rem, 10vw, 3rem);
  }

  .journal-tabs {
    gap: 0.45rem;
  }

  .journal-tabs span {
    padding: 0.55rem 0.7rem;
    min-height: 2.35rem;
  }

  .ledger-cover {
    min-height: auto;
    padding: 0.85rem;
  }

  .ledger-cover strong {
    font-size: clamp(1.8rem, 8vw, 2.6rem);
  }

  .ledger-lines {
    gap: 0.5rem;
  }

  .ledger-lines article {
    padding: 0.58rem 0.7rem;
    min-height: 3.1rem;
  }

  .memory-tickets {
    top: 46vh;
    gap: 0.75rem;
  }

  .moment-card {
    grid-template-columns: 2rem 1fr;
  }

  .moment-card strong {
    grid-column: 2;
  }

}
</style>
