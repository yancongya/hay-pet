<script setup lang="ts">
import { computed, ref } from 'vue'
import { Check, ClipboardList, Download, HeartPulse, Link, ReceiptText, Share2, Stethoscope, Weight, X } from 'lucide-vue-next'
import { copyToClipboard, downloadImage, exportToPng, shareContent } from '@/utils/share'
import QRCode from './QRCode.vue'

type ReportType = 'weight' | 'expense' | 'event'
type Scope = 'month' | 'quarter' | 'year' | 'all'

interface StatItem {
  label: string
  value: string
}

interface RankItem {
  name: string
  amount?: number
  count: number
}

interface ExpenseItem {
  category: string
  amount: number
  date: string
  description?: string
}

const props = withDefaults(defineProps<{
  visible: boolean
  type: ReportType
  year: number
  month: number
  scope: Scope
  petName: string
  petAvatar?: string
  stats: StatItem[]
  weightTrend?: Array<{ date: string; value: number }>
  categoryRanking?: RankItem[]
  eventRanking?: RankItem[]
  expenseTotal?: number
  expenseBenchmark?: { min: number; max: number; average: number } | null
  topExpenses?: ExpenseItem[]
  taskStats?: { total: number; totalCheckins: number; totalMissed: number; avgStreak: number; completionRate: number }
  shareLink?: string
  usedFallback?: boolean
}>(), {
  petAvatar: '',
  stats: () => [],
  weightTrend: () => [],
  categoryRanking: () => [],
  eventRanking: () => [],
  expenseTotal: 0,
  expenseBenchmark: null,
  topExpenses: () => [],
  taskStats: () => ({ total: 0, totalCheckins: 0, totalMissed: 0, avgStreak: 0, completionRate: 0 }),
  shareLink: 'https://github.com/haypet/haypet-2.0',
  usedFallback: false,
})

const emit = defineEmits<{
  'update:visible': [value: boolean]
}>()

const posterRef = ref<HTMLElement>()
const downloading = ref(false)
const copied = ref(false)
const avatarFailed = ref(false)

const title = computed(() => {
  if (props.type === 'expense') return '照顾花费收据'
  if (props.type === 'event') return '生活事件笔记'
  return '体重健康报告'
})

const fileName = computed(() => `haypet-${props.type}-${props.year}-${props.month}.png`)
const periodLabel = computed(() => {
  if (props.scope === 'month') return `${props.year}.${String(props.month).padStart(2, '0')}`
  if (props.scope === 'quarter') return `${props.year} Q${Math.ceil(props.month / 3)}`
  if (props.scope === 'year') return `${props.year}`
  return '全部记录'
})

const receiptRows = computed(() => {
  const ranked = props.categoryRanking.slice(0, 6)
  if (ranked.length > 0) {
    return ranked.map(item => ({
      name: item.name,
      count: item.count,
      amount: item.amount || 0,
    }))
  }
  return props.topExpenses.slice(0, 6).map(item => ({
    name: item.category,
    count: 1,
    amount: item.amount,
  }))
})

const maxExpense = computed(() => Math.max(...receiptRows.value.map(item => item.amount), 1))
const expenseBenchmarkLabel = computed(() => {
  const benchmark = props.expenseBenchmark
  if (!benchmark || (!benchmark.min && !benchmark.max)) return ''
  return `月均参考 ¥${benchmark.min}-${benchmark.max}`
})
const topEvent = computed(() => props.eventRanking[0] || { name: '暂无事件', count: 0 })
const maxWeightPoint = computed(() => Math.max(...props.weightTrend.map(item => item.value), 1))
const dataScopeLabel = computed(() => props.usedFallback ? '当前周期无记录，已使用最近记录' : '当前筛选周期')
const avatarSrc = computed(() => avatarFailed.value ? '' : props.petAvatar)
const avatarInitial = computed(() => props.petName.slice(0, 1) || '宠')
const barcodeBars = computed(() => {
  const seed = `${props.petName}-${props.type}-${props.year}-${props.month}-${props.expenseTotal || 0}`
  return Array.from({ length: 78 }, (_, index) => {
    const code = seed.charCodeAt(index % seed.length) || 31
    return {
      width: 1 + ((code + index) % 4),
      tall: index < 3 || index > 74 || index % 17 === 0,
    }
  })
})
const barcodeNumber = computed(() => {
  const raw = `${props.year}${String(props.month).padStart(2, '0')}${Math.round(props.expenseTotal || 0)}${receiptRows.value.length}${props.petName.length}`
  return raw.padEnd(13, '0').slice(0, 13).replace(/(\d{1})(\d{6})(\d{6})/, '$1 $2 $3')
})

const weightValues = computed(() => props.weightTrend.map(item => item.value).filter(value => Number.isFinite(value)))
const minWeightPoint = computed(() => Math.min(...weightValues.value, maxWeightPoint.value))
const weightDelta = computed(() => {
  const values = weightValues.value
  if (values.length < 2) return 0
  return values[values.length - 1] - values[0]
})
const weightStatus = computed(() => {
  const delta = weightDelta.value
  if (Math.abs(delta) < 0.6) return { label: '状态稳定', tone: 'stable', text: '近期体重波动较小，记录节奏稳定。' }
  if (delta > 0) return { label: '缓慢上升', tone: 'up', text: '近期体重有上升趋势，建议结合饮食和活动记录一起观察。' }
  return { label: '轻微下降', tone: 'down', text: '近期体重有下降趋势，建议关注食量、精神状态和异常事件。' }
})
const weightCurvePoints = computed(() => {
  const points = props.weightTrend.slice(-12)
  if (points.length === 0) return ''
  const min = Math.min(...points.map(point => point.value))
  const max = Math.max(...points.map(point => point.value))
  const range = Math.max(1, max - min)
  return points.map((point, index) => {
    const x = points.length === 1 ? 150 : 16 + (index / (points.length - 1)) * 268
    const y = 86 - ((point.value - min) / range) * 66
    return `${x.toFixed(1)},${y.toFixed(1)}`
  }).join(' ')
})
const weightSummaryItems = computed(() => [
  { label: '样本', value: `${props.weightTrend.length} 次` },
  { label: '变化', value: `${weightDelta.value > 0 ? '+' : ''}${weightDelta.value.toFixed(1)}g` },
  { label: '区间', value: `${minWeightPoint.value.toFixed(0)}-${maxWeightPoint.value.toFixed(0)}g` },
])
const eventDisplayItems = computed(() => props.eventRanking.slice(0, 4))
const eventHiddenCount = computed(() => Math.max(0, props.eventRanking.length - eventDisplayItems.value.length))

function close() {
  emit('update:visible', false)
}

async function handleDownload() {
  if (!posterRef.value) return
  downloading.value = true
  try {
    const dataUrl = await exportToPng(posterRef.value, {
      pixelRatio: 2,
      backgroundColor: '#f5f1e8',
      fileName: fileName.value,
    })
    downloadImage(dataUrl, fileName.value)
  } catch (error) {
    console.error('Failed to download insight report:', error)
  } finally {
    downloading.value = false
  }
}

async function handleCopyLink() {
  const success = await copyToClipboard(props.shareLink || '')
  if (!success) return
  copied.value = true
  window.setTimeout(() => {
    copied.value = false
  }, 1800)
}

async function handleShare() {
  const ok = await shareContent({
    title: `${props.petName} 的${title.value}`,
    text: `看看 ${props.petName} 的${title.value}`,
    url: props.shareLink,
  })
  if (!ok) await handleDownload()
}
</script>

<template>
  <Teleport to="body">
    <div v-if="visible" class="print-overlay" @click.self="close">
      <div class="print-dialog" :class="`mode-${type}`">
        <button class="close-btn" type="button" title="关闭" @click="close">
          <X :size="20" />
        </button>

        <div class="printer" aria-hidden="true">
          <div class="printer-body">
            <span class="printer-light" />
          </div>
          <div class="printer-slot" />
        </div>

        <div class="paper-wrap">
          <div class="paper-window">
            <article ref="posterRef" class="print-paper" :class="`paper-${type}`">
              <template v-if="type === 'expense'">
              <div class="receipt-head">
                <div class="poster-identity receipt-identity">
                  <div class="poster-avatar">
                    <img v-if="avatarSrc" :src="avatarSrc" :alt="petName" @error="avatarFailed = true" />
                    <span v-else>{{ avatarInitial }}</span>
                  </div>
                  <div>
                    <span>Hay!Pet CARE RECEIPT</span>
                    <strong>照顾花费收据</strong>
                    <small>{{ petName }} / {{ periodLabel }}</small>
                  </div>
                </div>
              </div>
              <p v-if="usedFallback" class="paper-alert">{{ dataScopeLabel }}</p>
              <div class="receipt-meta">
                <span>项目</span>
                <span>笔数</span>
                <span>金额</span>
              </div>
              <div class="receipt-lines">
                <div v-for="row in receiptRows" :key="row.name" class="receipt-row">
                  <span>{{ row.name }}</span>
                  <em>{{ row.count }}</em>
                  <strong>¥{{ row.amount.toLocaleString() }}</strong>
                  <i :style="{ width: `${Math.max(12, row.amount / maxExpense * 100)}%` }" />
                </div>
              </div>
              <div class="receipt-total">
                <span>TOTAL</span>
                <strong>¥{{ (expenseTotal || 0).toLocaleString() }}</strong>
              </div>
              <p v-if="expenseBenchmarkLabel" class="receipt-benchmark">{{ expenseBenchmarkLabel }}</p>
              <div class="barcode" aria-hidden="true">
                <i v-for="(bar, index) in barcodeBars" :key="index" :class="{ tall: bar.tall }" :style="{ width: `${bar.width}px` }" />
              </div>
              <div class="barcode-number">{{ barcodeNumber }}</div>
              <div class="poster-footer">
                <span>扫码查看记录</span>
                <QRCode :text="shareLink" :size="62" />
              </div>
              <p class="receipt-thanks">谢谢你认真记录每一次照顾。</p>
              </template>

              <template v-else-if="type === 'weight'">
              <div class="health-cover">
                <div class="poster-identity">
                  <div class="poster-avatar health-avatar">
                    <img v-if="avatarSrc" :src="avatarSrc" :alt="petName" @error="avatarFailed = true" />
                    <span v-else>{{ avatarInitial }}</span>
                  </div>
                  <div>
                    <span>健康报告</span>
                    <strong>{{ petName }} 体重观察</strong>
                    <small>生成时间 / {{ periodLabel }}</small>
                  </div>
                </div>
              </div>
              <p v-if="usedFallback" class="paper-alert">{{ dataScopeLabel }}</p>
              <div class="health-grid">
                <section class="health-card main">
                  <Weight :size="26" />
                  <span>最新体重</span>
                  <strong>{{ stats[0]?.value || '0g' }}</strong>
                </section>
                <section class="health-card">
                  <HeartPulse :size="24" />
                  <span>最高</span>
                  <strong>{{ stats[1]?.value || '0g' }}</strong>
                </section>
                <section class="health-card">
                  <Stethoscope :size="24" />
                  <span>最低</span>
                  <strong>{{ stats[2]?.value || '0g' }}</strong>
                </section>
                <section class="health-card">
                  <span>平均</span>
                  <strong>{{ stats[3]?.value || '0g' }}</strong>
                </section>
              </div>
              <div class="health-trend">
                <div class="health-trend-head">
                  <span>观察曲线</span>
                  <strong :class="`tone-${weightStatus.tone}`">{{ weightStatus.label }}</strong>
                </div>
                <svg class="weight-line-chart" viewBox="0 0 300 108" role="img" aria-label="体重趋势曲线">
                  <line x1="16" y1="86" x2="284" y2="86" />
                  <line x1="16" y1="54" x2="284" y2="54" />
                  <polyline v-if="weightCurvePoints" :points="weightCurvePoints" />
                  <circle
                    v-for="(point, index) in weightTrend.slice(-12)"
                    :key="`dot-${point.date}-${index}`"
                    :cx="weightTrend.slice(-12).length === 1 ? 150 : 16 + (index / Math.max(1, weightTrend.slice(-12).length - 1)) * 268"
                    :cy="86 - ((point.value - Math.min(...weightTrend.slice(-12).map(p => p.value))) / Math.max(1, Math.max(...weightTrend.slice(-12).map(p => p.value)) - Math.min(...weightTrend.slice(-12).map(p => p.value)))) * 66"
                    r="3.2"
                  />
                </svg>
                <div class="weight-summary">
                  <span v-for="item in weightSummaryItems" :key="item.label">
                    <em>{{ item.label }}</em>
                    <strong>{{ item.value }}</strong>
                  </span>
                </div>
              </div>
              <p class="health-note">{{ weightStatus.text }} 报告建议：异常波动时结合饮食、活动和事件记录一起判断。</p>
              <div class="poster-footer health-footer">
                <span>扫码查看体重明细</span>
                <QRCode :text="shareLink" :size="62" />
              </div>
              </template>

              <template v-else>
              <div class="note-holes" aria-hidden="true">
                <i v-for="n in 10" :key="n" />
              </div>
              <div class="note-title">
                <div class="poster-identity note-identity">
                  <div class="poster-avatar">
                    <img v-if="avatarSrc" :src="avatarSrc" :alt="petName" @error="avatarFailed = true" />
                    <span v-else>{{ avatarInitial }}</span>
                  </div>
                  <div>
                    <ClipboardList :size="24" />
                    <span>{{ periodLabel }}</span>
                    <strong>{{ petName }} 的事件笔记</strong>
                  </div>
                </div>
              </div>
              <p v-if="usedFallback" class="paper-alert note-alert">{{ dataScopeLabel }}</p>
              <div class="note-highlight">
                <span>最常出现</span>
                <strong>{{ topEvent.name }}</strong>
                <em>{{ topEvent.count }} 次</em>
              </div>
              <div class="note-list">
                <p v-for="item in eventDisplayItems" :key="item.name">
                  <span>{{ item.name }}</span>
                  <strong>{{ item.count }} 次</strong>
                </p>
                <p v-if="eventHiddenCount > 0" class="note-more">
                  <span>其他事件</span>
                  <strong>{{ eventHiddenCount }} 类</strong>
                </p>
              </div>
              <div class="note-task">
                <span>打卡任务 {{ taskStats.total }} 个</span>
                <strong>完成率 {{ taskStats.completionRate }}%</strong>
                <small>补卡/逾期也会进入事件记录。</small>
              </div>
              <p class="note-footer">这不是流水账，是你和它一起生活的边角料。</p>
              <div class="poster-footer note-qr">
                <span>扫码回看事件</span>
                <QRCode :text="shareLink" :size="62" />
              </div>
              </template>
            </article>
          </div>
        </div>

        <div class="share-actions">
          <button class="action-btn primary" type="button" :disabled="downloading" @click="handleDownload">
            <Download :size="18" />
            <span>{{ downloading ? '生成中...' : '下载图片' }}</span>
          </button>
          <button class="action-btn secondary" type="button" @click="handleCopyLink">
            <Check v-if="copied" :size="18" />
            <Link v-else :size="18" />
            <span>{{ copied ? '已复制' : '复制链接' }}</span>
          </button>
          <button class="action-btn secondary" type="button" @click="handleShare">
            <Share2 :size="18" />
            <span>系统分享</span>
          </button>
        </div>
      </div>
    </div>
  </Teleport>
</template>

<style scoped>
.print-overlay {
  position: fixed;
  inset: 0;
  z-index: 10000;
  display: flex;
  align-items: flex-start;
  justify-content: center;
  padding: 0 1rem 1rem;
  overflow-y: auto;
  background: rgba(16, 16, 16, 0.72);
  backdrop-filter: blur(12px);
}

.print-dialog {
  position: relative;
  width: min(418px, 100%);
  display: grid;
  justify-items: center;
  gap: 0;
  padding-top: 0;
  font-family: var(--font-handwrite, var(--font-family, sans-serif));
}

.close-btn {
  position: absolute;
  top: 46px;
  right: 2px;
  z-index: 10;
  width: 42px;
  height: 42px;
  display: grid;
  place-items: center;
  border: 2px solid #1a1a1a;
  border-radius: 50%;
  background: #f8f6ef;
  color: #1a1a1a;
  box-shadow: 4px 5px 0 rgba(0, 0, 0, 0.18);
  cursor: pointer;
}

.printer {
  position: relative;
  z-index: 7;
  width: min(404px, calc(100vw - 0.5rem));
  height: 86px;
  margin-top: -42px;
  margin-bottom: -43px;
  filter: drop-shadow(0 12px 16px rgba(0, 0, 0, 0.22));
  animation: printerEnter 0.78s cubic-bezier(0.18, 0.82, 0.22, 1) both;
}

.printer-body {
  position: absolute;
  inset: 0;
  border-radius: 20px 20px 13px 13px;
  border: 2px solid rgba(20, 20, 20, 0.22);
  background: linear-gradient(#ffffff, #d8d8d8);
}

.printer-light {
  position: absolute;
  right: 24px;
  bottom: 15px;
  width: 12px;
  height: 12px;
  border-radius: 50%;
  background: #8ed7ad;
  box-shadow:
    0 0 0 3px rgba(142, 215, 173, 0.2),
    0 0 18px rgba(142, 215, 173, 0.78);
  animation: printerStatusPulse 1.15s ease-in-out infinite;
}

.printer-slot {
  position: absolute;
  left: 46px;
  right: 58px;
  bottom: 18px;
  height: 13px;
  border-radius: 999px;
  background: #101010;
  box-shadow: inset 0 2px 6px rgba(255, 255, 255, 0.2);
}

.paper-wrap {
  width: 100%;
  display: grid;
  justify-items: center;
  margin-top: 0;
  perspective: 1200px;
}

.paper-window {
  width: min(380px, calc(100vw - 1rem));
  max-height: 0;
  overflow: hidden;
  display: grid;
  justify-items: center;
  padding-top: 43px;
  animation:
    paperWindowPrint 3.05s 0.72s cubic-bezier(0.72, 0, 0.28, 1) both,
    paperMicroJitter 0.28s 0.9s ease-in-out 9;
}

.print-paper {
  position: relative;
  width: min(372px, calc(100vw - 1rem));
  overflow: hidden;
  color: #161616;
  background: #fbfaf4;
  border: 1px solid rgba(22, 22, 22, 0.18);
  box-shadow: 0 18px 28px rgba(0, 0, 0, 0.24);
  transform-origin: top center;
  animation: paperFeed 3.05s 0.72s cubic-bezier(0.72, 0, 0.28, 1) both;
}

.print-paper::before {
  content: "";
  position: absolute;
  inset: 0;
  z-index: 0;
  pointer-events: none;
  background: linear-gradient(180deg, rgba(255, 255, 255, 0.92), transparent 26%);
  animation: inkReveal 1.6s 1.2s ease-out both;
}

.print-paper > * {
  position: relative;
  z-index: 1;
  animation: contentDevelop 0.82s 1.42s ease-out both;
}

.paper-alert {
  margin: 12px 0 0;
  padding: 8px 10px;
  border: 1px dashed currentColor;
  border-radius: 10px;
  color: #665d50;
  background: rgba(255, 255, 255, 0.52);
  font-size: 0.76rem;
  font-weight: 900;
  line-height: 1.5;
}

.poster-identity {
  display: flex;
  align-items: center;
  gap: 12px;
}

.poster-avatar {
  width: 50px;
  height: 50px;
  flex: 0 0 auto;
  display: grid;
  place-items: center;
  overflow: hidden;
  border: 2px solid #161616;
  border-radius: 18px;
  background: #fff7e8;
  box-shadow: 4px 5px 0 rgba(0, 0, 0, 0.12);
  font-weight: 900;
}

.poster-avatar img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.poster-footer {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  margin-top: 16px;
  padding-top: 12px;
  border-top: 1px dashed rgba(22, 22, 22, 0.36);
  font-weight: 900;
}

.poster-footer span {
  color: #555;
  font-size: 0.8rem;
}

.poster-footer :deep(.qr-code) {
  width: 62px;
  height: 62px;
  padding: 5px;
  border: 1px solid rgba(22, 22, 22, 0.14);
  border-radius: 10px;
}

.paper-expense {
  min-height: 620px;
  padding: 30px 24px 26px;
  border-radius: 4px;
  background:
    linear-gradient(90deg, rgba(0, 0, 0, 0.035) 0 1px, transparent 1px),
    #fbfaf4;
  background-size: 5px 100%;
  font-family: "Courier New", monospace;
}

.paper-expense::after {
  content: "";
  position: absolute;
  left: 0;
  right: 0;
  bottom: -1px;
  height: 18px;
  background: radial-gradient(circle at 8px 0, transparent 8px, #fbfaf4 9px) repeat-x;
  background-size: 16px 18px;
}

.paper-expense::before {
  background:
    linear-gradient(180deg, rgba(255, 255, 255, 0.96), transparent 28%),
    repeating-linear-gradient(0deg, transparent 0 18px, rgba(0, 0, 0, 0.035) 18px 19px);
}

.receipt-head {
  text-align: left;
  border-bottom: 3px double #222;
  padding-bottom: 12px;
}

.receipt-identity {
  justify-content: center;
}

.receipt-head span,
.receipt-head small {
  display: block;
  color: #666;
  font-size: 0.8rem;
}

.receipt-head strong {
  display: block;
  margin: 6px 0;
  font-size: 1.45rem;
  letter-spacing: 0.08em;
}

.receipt-meta,
.receipt-row,
.receipt-total {
  display: grid;
  grid-template-columns: 1fr 46px 72px;
  gap: 10px;
  align-items: center;
}

.receipt-meta {
  margin-top: 14px;
  padding-bottom: 6px;
  border-bottom: 1px dashed #555;
  color: #555;
  font-size: 0.78rem;
  font-weight: 800;
}

.receipt-lines {
  display: grid;
  gap: 10px;
  margin-top: 12px;
}

.receipt-row {
  position: relative;
  min-height: 34px;
  font-size: 0.9rem;
}

.receipt-row span,
.receipt-row strong {
  font-weight: 900;
}

.receipt-row em {
  color: #666;
  font-style: normal;
}

.receipt-row i {
  position: absolute;
  left: 0;
  bottom: 0;
  height: 3px;
  background: #161616;
}

.receipt-total {
  margin-top: 18px;
  padding-top: 14px;
  border-top: 3px double #222;
}

.receipt-total span {
  grid-column: 1 / 3;
  font-size: 1.2rem;
  font-weight: 900;
}

.receipt-total strong {
  font-size: 1.35rem;
  text-align: right;
}

.receipt-benchmark {
  margin: 8px 0 0;
  color: #555;
  text-align: right;
  font-size: 0.78rem;
  font-weight: 800;
}

.barcode {
  display: flex;
  align-items: stretch;
  justify-content: center;
  gap: 0;
  height: 62px;
  margin-top: 18px;
  padding: 10px 10px 0;
  border-top: 1px solid #222;
}

.barcode i {
  display: block;
  height: 46px;
  background: #111;
  margin-right: 1px;
}

.barcode i.tall {
  height: 54px;
}

.barcode-number {
  margin-top: 3px;
  padding-bottom: 9px;
  border-bottom: 1px solid #222;
  color: #333;
  text-align: center;
  font-family: "Courier New", monospace;
  font-size: 0.72rem;
  letter-spacing: 0.12em;
  font-weight: 800;
}

.receipt-thanks {
  margin: 18px 0 0;
  text-align: center;
  font-weight: 900;
}

.paper-weight {
  min-height: 620px;
  padding: 20px 20px 18px;
  border-radius: 22px;
  background:
    radial-gradient(circle at 82% 8%, rgba(142, 215, 173, 0.42), transparent 30%),
    linear-gradient(160deg, #f7fff8, #f7fbff 52%, #ffffff);
}

.paper-weight::after {
  content: "";
  position: absolute;
  right: -34px;
  top: 40px;
  width: 120px;
  height: 120px;
  border-radius: 36px;
  background: rgba(15, 185, 129, 0.12);
  transform: rotate(18deg);
}

.health-cover {
  display: grid;
  gap: 4px;
  margin-bottom: 14px;
}

.health-cover .poster-identity {
  align-items: flex-start;
}

.health-cover .poster-avatar + div {
  display: grid;
  gap: 3px;
}

.health-avatar {
  border-radius: 50%;
  background: #e9fff2;
}

.health-cover span {
  width: fit-content;
  padding: 0.15rem 0.45rem;
  background: #8ed7ad;
  font-weight: 900;
}

.health-cover strong {
  font-size: 1.62rem;
  line-height: 1.1;
}

.health-cover small {
  color: #607068;
  font-weight: 800;
}

.health-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 9px;
}

.health-card {
  min-height: 70px;
  display: grid;
  align-content: center;
  gap: 7px;
  padding: 12px;
  border: 1px solid rgba(22, 22, 22, 0.12);
  border-radius: 16px;
  background: rgba(255, 255, 255, 0.78);
  box-shadow: 0 6px 16px rgba(30, 160, 106, 0.08);
}

.health-card.main {
  min-height: 70px;
}

.health-card svg {
  color: #109b73;
}

.health-card span {
  color: #59655f;
  font-weight: 800;
}

.health-card strong {
  font-size: 1.18rem;
}

.health-card.main strong {
  font-size: 1.35rem;
}

.health-trend {
  margin-top: 14px;
  padding: 12px;
  border-radius: 16px;
  background: rgba(255, 255, 255, 0.72);
}

.health-trend-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
}

.health-trend span,
.health-trend-head strong {
  font-weight: 900;
}

.health-trend-head strong {
  padding: 3px 8px;
  border-radius: 999px;
  background: #e9fff2;
  color: #0f7b5f;
  font-size: 0.78rem;
}

.health-trend-head .tone-up {
  color: #a45d13;
  background: #fff4d9;
}

.health-trend-head .tone-down {
  color: #2563a8;
  background: #e8f2ff;
}

.weight-line-chart {
  width: 100%;
  height: 90px;
  margin-top: 8px;
}

.weight-line-chart line {
  stroke: rgba(22, 22, 22, 0.12);
  stroke-width: 1;
}

.weight-line-chart polyline {
  fill: none;
  stroke: #109b73;
  stroke-width: 4;
  stroke-linecap: round;
  stroke-linejoin: round;
  filter: drop-shadow(0 5px 8px rgba(16, 155, 115, 0.22));
}

.weight-line-chart circle {
  fill: #ffffff;
  stroke: #109b73;
  stroke-width: 2.5;
}

.weight-summary {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 8px;
  margin-top: 8px;
}

.weight-summary span {
  display: grid;
  gap: 2px;
  padding: 8px;
  border-radius: 12px;
  background: rgba(16, 155, 115, 0.08);
}

.weight-summary em {
  color: #66726d;
  font-size: 0.72rem;
  font-style: normal;
}

.weight-summary strong {
  color: #17231d;
  font-size: 0.92rem;
  line-height: 1.1;
}

.health-note {
  margin: 10px 0 0;
  padding: 9px;
  border-radius: 14px;
  background: #f1fff7;
  color: #31443a;
  font-weight: 800;
  font-size: 0.82rem;
  line-height: 1.45;
}

.health-footer {
  margin-top: 10px;
}

.paper-event {
  min-height: 624px;
  padding: 34px 24px 20px;
  background:
    linear-gradient(#eee7d8 1px, transparent 1px),
    #fffdf3;
  background-size: 100% 34px;
}

.paper-event::after {
  content: "";
  position: absolute;
  right: 24px;
  bottom: 28px;
  width: 92px;
  height: 92px;
  border: 3px solid rgba(245, 158, 11, 0.34);
  border-radius: 50%;
  transform: rotate(-12deg);
}

.note-alert {
  display: inline-block;
  margin-top: 10px;
  background: rgba(255, 230, 160, 0.7);
  transform: rotate(-1.5deg);
}

.note-holes {
  position: absolute;
  top: 10px;
  left: 20px;
  right: 20px;
  display: flex;
  justify-content: space-between;
}

.note-holes i {
  width: 14px;
  height: 14px;
  border-radius: 50%;
  background: #d4d1c5;
  box-shadow: inset 0 2px 3px rgba(0, 0, 0, 0.12);
}

.note-title {
  display: grid;
  gap: 5px;
  margin-bottom: 18px;
}

.note-title svg {
  color: #111;
}

.note-title span {
  color: #777;
  font-weight: 900;
}

.note-title strong {
  font-size: 1.58rem;
  line-height: 1.1;
}

.note-identity {
  align-items: flex-start;
}

.note-identity .poster-avatar {
  width: 46px;
  height: 46px;
}

.note-highlight {
  padding: 14px 18px;
  border: 3px solid #111;
  border-radius: 18px 12px 22px 14px;
  background: rgba(238, 154, 176, 0.26);
  transform: rotate(-2deg);
}

.note-highlight span,
.note-highlight em {
  display: block;
  color: #555;
  font-style: normal;
  font-weight: 900;
}

.note-highlight strong {
  display: block;
  margin: 6px 0;
  font-size: 2.1rem;
  line-height: 1;
}

.note-list {
  display: grid;
  gap: 5px;
  margin-top: 16px;
}

.note-list p {
  display: flex;
  justify-content: space-between;
  margin: 0;
  padding: 6px 0;
  border-bottom: 1px dashed #bbb;
  font-weight: 900;
}

.note-more {
  color: #777;
}

.note-task {
  margin-top: 16px;
  padding: 12px;
  border-radius: 14px;
  background: rgba(245, 213, 106, 0.32);
}

.note-task span,
.note-task small {
  display: block;
  color: #555;
  font-weight: 800;
}

.note-task strong {
  display: block;
  margin: 5px 0;
  font-size: 1.25rem;
}

.note-footer {
  margin: 16px 0 0;
  font-weight: 900;
  transform: rotate(-1deg);
}

.note-qr {
  margin-top: 10px;
}

.share-actions {
  width: 100%;
  display: grid;
  gap: 10px;
  margin-top: 14px;
  animation: actionsReveal 0.36s 3.62s ease-out both;
}

.action-btn {
  min-height: 44px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 0.55rem;
  border-radius: 10px;
  border: 2px solid #111;
  font-weight: 900;
  box-shadow: 4px 5px 0 rgba(0, 0, 0, 0.18);
  cursor: pointer;
}

.action-btn.primary {
  color: #f8f6ef;
  background: #111;
}

.action-btn.secondary {
  color: #111;
  background: #f8f6ef;
}

@keyframes printerEnter {
  from {
    opacity: 0;
    transform: translateY(-78px) scale(0.98);
  }
  72% {
    opacity: 1;
    transform: translateY(3px) scale(1);
  }
  to {
    opacity: 1;
    transform: translateY(0) scale(1);
  }
}

@keyframes printerStatusPulse {
  0%,
  100% {
    opacity: 0.52;
    transform: scale(0.82);
  }
  45% {
    opacity: 1;
    transform: scale(1);
  }
}

@keyframes paperWindowPrint {
  0% {
    max-height: 0;
  }
  100% {
    max-height: 760px;
  }
}

@keyframes paperFeed {
  0% {
    opacity: 0.86;
    filter: brightness(1.18) contrast(0.88);
    transform: translateY(-72px);
  }
  18% {
    opacity: 0.92;
    filter: brightness(1.12) contrast(0.92);
    transform: translateY(-60px);
  }
  76% {
    filter: brightness(1.04) contrast(0.98);
    transform: translateY(-6px);
  }
  100% {
    opacity: 1;
    filter: brightness(1) contrast(1);
    transform: translateY(0);
  }
}

@keyframes paperMicroJitter {
  0%,
  100% {
    transform: translateX(0);
  }
  50% {
    transform: translateX(0.45px);
  }
}

@keyframes inkReveal {
  from {
    opacity: 1;
    transform: translateY(0);
  }
  to {
    opacity: 0;
    transform: translateY(55%);
  }
}

@keyframes contentDevelop {
  from {
    opacity: 0;
    filter: blur(5px) saturate(0);
    transform: translateY(-8px);
  }
  to {
    opacity: 1;
    filter: blur(0) saturate(1);
    transform: translateY(0);
  }
}

@keyframes actionsReveal {
  from {
    opacity: 0;
    transform: translateY(-10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

@media (max-width: 430px) {
  .print-dialog {
    width: 100%;
  }
}
</style>
