<script setup lang="ts">
import { acquisitionExpense, acquisitionDate } from '@/utils/acquisitionExpense'
import { computed, onMounted, ref } from 'vue'
import { exportAndDownloadPng } from '@/utils/share'
import { message } from 'ant-design-vue'
import { useRoute, useRouter } from 'vue-router'
import '@/styles/report-poster.css'
import {
  Activity,
  ArrowDownRight,
  ArrowUpRight,
  ClipboardCheck,
  Coins,
  Download,
  FileText,
  NotebookTabs,
  Ruler,
  Scale,
  ShieldCheck,
  Sparkles,
  TrendingUp,
  X,
} from 'lucide-vue-next'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { usePetStore } from '@/stores/pet'
import { usePetConfig } from '@/composables/usePetConfig'
import { getAgeStage, getCommonEvents, getMonthlyExpenseRange, isWeightInBreedRange } from '@/utils/breedLookup'

type ReportType = 'weight' | 'expense' | 'event'

const route = useRoute()
const router = useRouter()
const petStore = usePetStore()
const weightStore = useWeightStore()
const expensesStore = useExpensesStore()
const eventsStore = useEventsStore()
const {
  config: petConfig,
  loadPetConfig,
  getExpenseCategoryLabel,
  getEventTypeLabel,
} = usePetConfig()
const posterRef = ref<HTMLElement | null>(null)
const downloading = ref(false)

onMounted(async () => {
  await Promise.all([petStore.refreshPets(), loadPetConfig()])
  await Promise.all([
    weightStore.fetchRecords(),
    expensesStore.fetchRecords(),
    eventsStore.fetchRecords(),
  ])
})

const reportType = computed<ReportType>(() => {
  const type = route.params.type
  return type === 'expense' || type === 'event' || type === 'weight' ? type : 'weight'
})

const petName = computed(() => petStore.currentPet?.name || '小朋友')

const scopeText = computed(() => {
  const scope = route.query.scope
  const year = route.query.year || new Date().getFullYear()
  const month = route.query.month || new Date().getMonth() + 1
  if (scope === 'year') return `${year} 年`
  if (scope === 'quarter') return `${year} 年第 ${Math.ceil(Number(month) / 3)} 季度`
  if (scope === 'all') return '全部记录'
  return `${year} 年 ${month} 月`
})

function formatDate(date: string) {
  return new Date(date).toLocaleDateString('zh-CN', { month: '2-digit', day: '2-digit' })
}

function inSelectedScope(date: string) {
  const scope = route.query.scope || 'month'
  if (scope === 'all') return true

  const recordDate = new Date(date)
  const year = Number(route.query.year || new Date().getFullYear())
  const month = Number(route.query.month || new Date().getMonth() + 1)

  if (scope === 'year') return recordDate.getFullYear() === year
  if (scope === 'quarter') {
    const targetQuarter = Math.ceil(month / 3)
    return recordDate.getFullYear() === year && Math.ceil((recordDate.getMonth() + 1) / 3) === targetQuarter
  }
  return recordDate.getFullYear() === year && recordDate.getMonth() + 1 === month
}

const weightRecords = computed(() =>
  weightStore.sortedRecords.value.filter((record) => inSelectedScope(record.date))
)
const sortedWeightAsc = computed(() =>
  [...weightRecords.value].sort((a, b) => a.date.localeCompare(b.date))
)
const weightValues = computed(() => weightRecords.value.map((record) => record.weight))
const latestWeight = computed(() => weightRecords.value[0]?.weight ?? null)
const previousWeight = computed(() => weightRecords.value[1]?.weight ?? null)
const weightDelta = computed(() => {
  if (latestWeight.value === null || previousWeight.value === null) return 0
  return Number((latestWeight.value - previousWeight.value).toFixed(1))
})
const averageWeight = computed(() => {
  if (!weightValues.value.length) return 0
  return Number((weightValues.value.reduce((sum, value) => sum + value, 0) / weightValues.value.length).toFixed(1))
})
const minWeight = computed(() => (weightValues.value.length ? Math.min(...weightValues.value) : 0))
const maxWeight = computed(() => (weightValues.value.length ? Math.max(...weightValues.value) : 0))
const weightRange = computed(() => Number((maxWeight.value - minWeight.value).toFixed(1)))
const breedWeightRange = computed(() => {
  void petConfig.value?.version
  const pet = petStore.currentPet
  if (!pet?.species || !pet.birth_date || latestWeight.value === null) return null
  const stage = getAgeStage(pet.birth_date)
  const range = isWeightInBreedRange(latestWeight.value, pet.species, stage)
  if (!range || (!range.min && !range.max)) return null
  return { stage, ...range }
})
const firstWeight = computed(() => sortedWeightAsc.value[0]?.weight ?? null)
const trendDelta = computed(() => {
  if (latestWeight.value === null || firstWeight.value === null) return 0
  return Number((latestWeight.value - firstWeight.value).toFixed(1))
})
const stabilityScore = computed(() => {
  if (!averageWeight.value || weightValues.value.length < 2) return 92
  const ratio = weightRange.value / averageWeight.value
  return Math.max(62, Math.min(99, Math.round(100 - ratio * 180)))
})
const qualityGrade = computed(() => {
  if (breedWeightRange.value && !breedWeightRange.value.inRange) return 'C'
  if (stabilityScore.value >= 92) return 'A'
  if (stabilityScore.value >= 82) return 'B'
  return 'C'
})
const qualityLabel = computed(() => {
  if (qualityGrade.value === 'A') return '稳定合格'
  if (qualityGrade.value === 'B') return '轻微波动'
  return '建议复查'
})
const inspectorNote = computed(() => {
  if (!weightRecords.value.length) return '本周期还没有体重样本，质检报告等待第一次称重。'
  if (breedWeightRange.value && !breedWeightRange.value.inRange) {
    return `当前体重不在配置中心记录的品种基准 ${breedWeightRange.value.min}-${breedWeightRange.value.max}g 内，建议结合食量、精神状态和连续称重复核。`
  }
  if (qualityGrade.value === 'A') return '曲线平稳，波动处在可接受区间，继续保持现有喂养节奏。'
  if (qualityGrade.value === 'B') return '有小幅起伏，建议观察食量、活动量和称重时间是否一致。'
  return '波动偏大，建议补充连续称重记录，并结合饮食和精神状态复核。'
})
const weightPoints = computed(() => {
  const values = sortedWeightAsc.value.map((record) => record.weight)
  const min = values.length ? Math.min(...values) : 0
  const max = values.length ? Math.max(...values) : 0
  const span = Math.max(1, max - min)

  return sortedWeightAsc.value.map((record, index) => ({
    ...record,
    left: values.length <= 1 ? 50 : 8 + (index / (values.length - 1)) * 84,
    top: 80 - ((record.weight - min) / span) * 58,
  }))
})

const breedRangeLabel = computed(() => {
  const range = breedWeightRange.value
  if (!range) return '未配置'
  return `${range.min}-${range.max}g`
})

const expenseRecords = computed(() =>
  expensesStore.sortedRecords.value.filter((record) => inSelectedScope(record.date))
)
const periodAcquisition = computed(() => {
  const pet = petStore.currentPet
  if (route.query.scope === 'all') return acquisitionExpense(pet)
  const date = acquisitionDate(pet)
  return date && inSelectedScope(`${pet!.contract_date}T00:00:00`) ? acquisitionExpense(pet) : null
})
const totalExpense = computed(() =>
  expenseRecords.value.reduce((sum, record) => sum + Number(record.amount || 0), 0) + (periodAcquisition.value ?? 0)
)
const expenseBenchmark = computed(() => {
  void petConfig.value?.version
  const breed = petStore.currentPet?.species
  if (!breed) return null
  const range = getMonthlyExpenseRange(breed)
  if (!range || (!range.min && !range.max)) return null
  return range
})
const topExpenseCategories = computed(() => {
  const map = new Map<string, number>()
  expenseRecords.value.forEach((record) => map.set(record.category, (map.get(record.category) || 0) + record.amount))
  if (periodAcquisition.value !== null) map.set("acquisition_price", periodAcquisition.value)
  return [...map.entries()]
    .map(([category, amount]) => ({
      category,
      label: category === "acquisition_price" ? "身价" : getExpenseCategoryLabel(category),
      amount,
      ratio: totalExpense.value ? Math.round((amount / totalExpense.value) * 100) : 0,
    }))
    .sort((a, b) => b.amount - a.amount)
    .slice(0, 4)
})

const eventRecords = computed(() =>
  eventsStore.sortedRecords.value.filter((record) => inSelectedScope(record.date) && record.event_category !== 'system')
)
const eventHighlight = computed(() => eventRecords.value[0]?.description || '还没有写下本期高光事件')
const commonEventHits = computed(() => {
  void petConfig.value?.version
  const breed = petStore.currentPet?.species
  if (!breed) return []
  const common = new Set(getCommonEvents(breed))
  if (!common.size) return []
  return eventRecords.value
    .filter((record) => common.has(record.record_type))
    .map((record) => getEventTypeLabel(record.record_type))
})
const eventBaselineNote = computed(() => {
  const uniqueHits = [...new Set(commonEventHits.value)]
  if (!uniqueHits.length) return '本期事件以个性化记录为主，配置中心暂无命中常见护理项。'
  return `命中常见护理项：${uniqueHits.slice(0, 3).join('、')}`
})

async function downloadPoster() {
  if (!posterRef.value || downloading.value) return
  downloading.value = true
  try {
    await exportAndDownloadPng(posterRef.value, {
      pixelRatio: 2,
      backgroundColor: getComputedStyle(posterRef.value).backgroundColor,
      fileName: `haypet-${reportType.value}-report.png`,
    })
  } catch {
    message.error('报告导出失败，请重试')
  } finally {
    downloading.value = false
  }
}
</script>

<template>
  <main class="poster-page" :class="reportType">
    <div class="poster-actions">
      <button class="action-btn" type="button" title="下载图片" :disabled="downloading" @click="downloadPoster">
        <Download :size="17" />
      </button>
      <button class="action-btn" type="button" title="返回" @click="router.back()">
        <X :size="18" />
      </button>
    </div>

    <section ref="posterRef" class="share-poster" :class="reportType">
      <template v-if="reportType === 'weight'">
        <div class="poster-mark">QC</div>
        <header class="poster-header">
          <div>
            <span class="poster-kicker">HEYPET WEIGHT INSPECTION</span>
            <h1>{{ petName }}<br>体重质检报告</h1>
          </div>
          <div class="grade-stamp">
            <ShieldCheck :size="36" />
            <strong>{{ qualityGrade }}</strong>
            <span>{{ qualityLabel }}</span>
          </div>
        </header>

        <div class="poster-main">
          <div class="hero-number">
            <span>最新称重</span>
            <strong>{{ latestWeight ?? '--' }}</strong>
            <em>g</em>
          </div>
          <div class="delta-chip" :class="{ up: weightDelta > 0, down: weightDelta < 0 }">
            <component :is="weightDelta >= 0 ? ArrowUpRight : ArrowDownRight" :size="18" />
            较上次 {{ weightDelta > 0 ? '+' : '' }}{{ weightDelta }}g
          </div>
        </div>

        <div class="spec-grid">
          <div class="spec-item">
            <Scale :size="22" />
            <span>样本数</span>
            <strong>{{ weightRecords.length }} 份</strong>
          </div>
          <div class="spec-item">
            <Ruler :size="22" />
            <span>平均值</span>
            <strong>{{ averageWeight }}g</strong>
          </div>
          <div class="spec-item">
            <Activity :size="22" />
            <span>波动</span>
            <strong>{{ weightRange }}g</strong>
          </div>
          <div class="spec-item">
            <TrendingUp :size="22" />
            <span>趋势</span>
            <strong>{{ trendDelta > 0 ? '+' : '' }}{{ trendDelta }}g</strong>
          </div>
          <div class="spec-item spec-item-wide">
            <ShieldCheck :size="22" />
            <span>品种基准</span>
            <strong>{{ breedRangeLabel }}</strong>
          </div>
        </div>

        <div class="poster-chart">
          <div class="chart-title">WEIGHT TRACE / {{ scopeText }}</div>
          <template v-if="weightPoints.length">
            <span
              v-for="point in weightPoints"
              :key="point.id"
              class="chart-point"
              :style="{ left: `${point.left}%`, top: `${point.top}%` }"
            >
              <i>{{ point.weight }}</i>
            </span>
          </template>
          <span v-else class="empty-copy">暂无样本</span>
        </div>

        <footer class="poster-footer">
          <div class="verdict">
            <ClipboardCheck :size="24" />
            <p>{{ inspectorNote }}</p>
          </div>
          <div class="sample-strip">
            <span v-for="record in weightRecords.slice(0, 4)" :key="record.id">
              {{ formatDate(record.date) }} / {{ record.weight }}g
            </span>
          </div>
        </footer>
      </template>

      <template v-else-if="reportType === 'expense'">
        <div class="poster-mark">¥</div>
        <header class="poster-header">
          <div>
            <span class="poster-kicker">CARE FINANCE BRIEF</span>
            <h1>{{ petName }}<br>口粮财务报告</h1>
          </div>
          <Coins :size="64" class="poster-symbol" />
        </header>
        <div class="finance-number">
          <span>{{ scopeText }}总投入</span>
          <strong>¥{{ totalExpense }}</strong>
          <em v-if="expenseBenchmark">月均参考 ¥{{ expenseBenchmark.min }}-{{ expenseBenchmark.max }}</em>
        </div>
        <div class="finance-ranks">
          <div v-for="item in topExpenseCategories" :key="item.category" class="rank-row">
            <span>{{ item.label }}</span>
            <i><b :style="{ width: `${item.ratio}%` }"></b></i>
            <strong>¥{{ item.amount }}</strong>
          </div>
        </div>
      </template>

      <template v-else>
        <div class="poster-mark">NOTE</div>
        <header class="poster-header">
          <div>
            <span class="poster-kicker">LIFE NOTE POSTER</span>
            <h1>{{ petName }}<br>笔记事件画报</h1>
          </div>
          <NotebookTabs :size="64" class="poster-symbol" />
        </header>
        <div class="note-highlight">
          <FileText :size="28" />
          <span>本期封面事件</span>
          <strong>{{ eventHighlight }}</strong>
          <p>{{ eventBaselineNote }}</p>
        </div>
        <div class="note-list">
          <div v-for="record in eventRecords.slice(0, 5)" :key="record.id" class="note-row">
            <span>{{ formatDate(record.date) }}</span>
            <strong>{{ record.description }}</strong>
            <p>{{ record.notes || getEventTypeLabel(record.record_type) }}</p>
          </div>
        </div>
      </template>
    </section>
  </main>
</template>

<style scoped>
.poster-page {
  min-height: 100dvh;
  display: grid;
  place-items: center;
  padding: 32px;
  background:
    radial-gradient(circle at 18% 14%, color-mix(in srgb, var(--color-primary) 14%, transparent), transparent 28%),
    linear-gradient(135deg, var(--color-bg), var(--color-bg-warm));
  color: var(--color-text);
  font-family: var(--font-handwrite, var(--font-family, sans-serif));
}

.poster-actions {
  position: fixed;
  top: max(16px, env(safe-area-inset-top));
  right: 16px;
  z-index: 10;
  display: flex;
  gap: 8px;
}

.action-btn {
  width: 42px;
  height: 42px;
  min-height: auto;
  display: grid;
  place-items: center;
  border: 2px solid var(--color-border);
  border-radius: var(--radius-full);
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
  box-shadow: var(--sketch-shadow);
  cursor: pointer;
}

.share-poster {
  position: relative;
  width: min(430px, calc(100vw - 32px));
  aspect-ratio: 3 / 4;
  overflow: hidden;
  border: 2px solid var(--color-border);
  border-radius: 30px;
  background:
    linear-gradient(90deg, color-mix(in srgb, var(--color-success) 10%, transparent) 1px, transparent 1px),
    linear-gradient(0deg, color-mix(in srgb, var(--color-success) 10%, transparent) 1px, transparent 1px),
    var(--color-bg-elevated);
  background-size: 24px 24px;
  box-shadow: var(--sketch-shadow-lg);
  padding: 28px;
}

.share-poster.expense {
  background:
    radial-gradient(circle at 75% 20%, color-mix(in srgb, var(--color-warning) 28%, transparent), transparent 28%),
    var(--color-bg-elevated);
}

.share-poster.event {
  background:
    radial-gradient(circle at 70% 18%, color-mix(in srgb, var(--color-info) 26%, transparent), transparent 28%),
    var(--color-bg-elevated);
}

.poster-mark {
  position: absolute;
  right: -8px;
  bottom: -24px;
  color: color-mix(in srgb, var(--color-success) 12%, transparent);
  font-size: 112px;
  font-weight: 900;
  line-height: 1;
}

.expense .poster-mark {
  color: color-mix(in srgb, var(--color-warning) 18%, transparent);
}

.event .poster-mark {
  color: color-mix(in srgb, var(--color-info) 18%, transparent);
  font-size: 76px;
}

.poster-header {
  position: relative;
  z-index: 1;
  display: flex;
  justify-content: space-between;
  gap: 16px;
}

.poster-kicker,
.hero-number span,
.spec-item span,
.chart-title,
.finance-number span,
.note-highlight span {
  color: var(--color-text-secondary);
  font-size: 11px;
  font-weight: 900;
  letter-spacing: 0.12em;
  text-transform: uppercase;
}

h1 {
  margin: 8px 0 0;
  color: var(--color-text);
  font-size: 38px;
  line-height: 1.04;
  letter-spacing: 0;
}

.grade-stamp {
  width: 96px;
  height: 96px;
  display: grid;
  place-items: center;
  align-content: center;
  flex: 0 0 auto;
  border: 3px solid var(--color-success);
  border-radius: 50%;
  background: color-mix(in srgb, var(--color-success) 12%, var(--color-bg-elevated));
  color: var(--color-success);
  transform: rotate(-7deg);
}

.grade-stamp strong {
  font-size: 36px;
  line-height: 0.9;
}

.grade-stamp span {
  font-size: 12px;
  font-weight: 900;
}

.poster-main {
  position: relative;
  z-index: 1;
  margin-top: 28px;
  padding: 20px;
  border: 2px solid var(--color-success);
  border-radius: 22px;
  background: color-mix(in srgb, var(--color-success) 10%, var(--color-bg-elevated));
}

.hero-number {
  display: flex;
  align-items: baseline;
  gap: 8px;
  flex-wrap: wrap;
}

.hero-number span {
  flex: 0 0 100%;
}

.hero-number strong {
  color: var(--color-text);
  font-size: 88px;
  line-height: 0.9;
}

.hero-number em {
  color: var(--color-text-secondary);
  font-size: 22px;
  font-style: normal;
  font-weight: 900;
}

.delta-chip {
  width: fit-content;
  display: inline-flex;
  align-items: center;
  gap: 5px;
  margin-top: 10px;
  padding: 7px 10px;
  border-radius: 999px;
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
  font-size: 13px;
  font-weight: 900;
}

.delta-chip.up {
  color: var(--color-success);
}

.delta-chip.down {
  color: var(--color-error);
}

.spec-grid {
  position: relative;
  z-index: 1;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
  margin-top: 12px;
}

.spec-item {
  min-width: 0;
  min-height: 84px;
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  padding: 12px;
  border: 2px solid var(--color-border);
  border-radius: 16px;
  background: var(--color-bg-elevated);
  box-shadow: var(--sketch-shadow);
}

.spec-item-wide {
  grid-column: 1 / -1;
  min-height: 68px;
}

.spec-item svg {
  color: var(--color-success);
}

.spec-item strong {
  overflow-wrap: anywhere;
  color: var(--color-text);
  font-size: 20px;
  line-height: 1.1;
}

.poster-chart {
  position: relative;
  z-index: 1;
  height: 122px;
  margin-top: 12px;
  border: 2px solid var(--color-border);
  border-radius: 18px;
  background:
    linear-gradient(0deg, color-mix(in srgb, var(--color-text) 8%, transparent) 1px, transparent 1px),
    var(--color-bg);
  background-size: 100% 25%;
}

.chart-title {
  position: absolute;
  top: 10px;
  left: 12px;
}

.chart-point {
  position: absolute;
  width: 12px;
  height: 12px;
  border: 3px solid var(--color-success);
  border-radius: 50%;
  background: var(--color-bg-elevated);
  transform: translate(-50%, -50%);
}

.chart-point i {
  position: absolute;
  left: 50%;
  bottom: 12px;
  transform: translateX(-50%);
  color: var(--color-text);
  font-size: 10px;
  font-style: normal;
  font-weight: 900;
}

.empty-copy {
  position: absolute;
  inset: 0;
  display: grid;
  place-items: center;
  color: var(--color-text-tertiary);
  font-weight: 900;
}

.poster-footer {
  position: relative;
  z-index: 1;
  margin-top: 12px;
}

.verdict {
  display: flex;
  gap: 10px;
  padding: 12px;
  border: 2px solid var(--color-border);
  border-radius: 16px;
  background: var(--color-bg-elevated);
}

.verdict svg {
  flex: 0 0 auto;
  color: var(--color-success);
}

.verdict p {
  margin: 0;
  color: var(--color-text-secondary);
  font-size: 13px;
  line-height: 1.55;
}

.sample-strip {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin-top: 10px;
}

.sample-strip span {
  padding: 5px 8px;
  border-radius: 999px;
  background: color-mix(in srgb, var(--color-success) 12%, var(--color-bg-elevated));
  color: var(--color-success);
  font-size: 11px;
  font-weight: 900;
}

.poster-symbol {
  color: var(--color-text-secondary);
}

.finance-number {
  position: relative;
  z-index: 1;
  margin-top: 52px;
  padding: 22px;
  border: 2px solid var(--color-border);
  border-radius: 22px;
  background: var(--color-bg-elevated);
}

.finance-number strong {
  display: block;
  margin-top: 8px;
  color: var(--color-text);
  font-size: 72px;
  line-height: 1;
}

.finance-number em {
  display: block;
  margin-top: 8px;
  color: var(--color-text-secondary);
  font-size: 13px;
  font-style: normal;
  font-weight: 900;
}

.finance-ranks {
  position: relative;
  z-index: 1;
  display: grid;
  gap: 14px;
  margin-top: 28px;
}

.rank-row {
  display: grid;
  grid-template-columns: 82px 1fr 64px;
  gap: 10px;
  align-items: center;
}

.rank-row span,
.rank-row strong {
  font-size: 13px;
  font-weight: 900;
}

.rank-row i {
  height: 10px;
  overflow: hidden;
  border-radius: 999px;
  background: var(--color-bg);
}

.rank-row b {
  display: block;
  height: 100%;
  border-radius: inherit;
  background: var(--color-warning);
}

.note-highlight {
  position: relative;
  z-index: 1;
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin-top: 40px;
  padding: 18px;
  border: 2px solid var(--color-border);
  border-radius: 22px;
  background: var(--color-bg-elevated);
}

.note-highlight strong {
  color: var(--color-text);
  font-size: 26px;
  line-height: 1.15;
}

.note-highlight p {
  margin: 0;
  color: var(--color-text-secondary);
  font-size: 12px;
  font-weight: 800;
  line-height: 1.5;
}

.note-list {
  position: relative;
  z-index: 1;
  display: grid;
  gap: 10px;
  margin-top: 18px;
}

.note-row {
  padding: 12px;
  border: 2px solid var(--color-border);
  border-radius: 16px;
  background: var(--color-bg-elevated);
}

.note-row span {
  color: var(--color-text-secondary);
  font-size: 11px;
  font-weight: 900;
}

.note-row strong {
  display: block;
  margin-top: 4px;
  color: var(--color-text);
  font-size: 17px;
}

.note-row p {
  margin: 4px 0 0;
  color: var(--color-text-secondary);
  font-size: 12px;
}

@media (max-width: 520px) {
  .poster-page {
    padding: 12px;
    align-items: start;
  }

  .poster-actions {
    position: sticky;
    top: 8px;
    justify-self: end;
    margin-bottom: 10px;
  }

  .share-poster {
    width: min(430px, 100%);
    padding: 22px;
    border-radius: 24px;
  }

  h1 {
    font-size: 32px;
  }

  .grade-stamp {
    width: 82px;
    height: 82px;
  }

  .grade-stamp strong {
    font-size: 30px;
  }

  .hero-number strong {
    font-size: 72px;
  }
}
</style>
