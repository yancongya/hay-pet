<script setup lang="ts">
import { ref, onMounted, nextTick, watch, watchEffect } from 'vue'
import { useI18n } from 'vue-i18n'
import * as echarts from 'echarts'
import { mean } from '@/utils/stats'

interface MonthData {
  month: string
  weight: number
}

interface Props {
  data: MonthData[]
  height?: number
}

const props = withDefaults(defineProps<Props>(), {
  height: 260,
})

const { t } = useI18n()
const chartRef = ref<HTMLElement>()
let chart: echarts.ECharts | null = null

const getCSSVar = (name: string): string => {
  return getComputedStyle(document.documentElement).getPropertyValue(name).trim()
}

function initChart() {
  if (!chartRef.value) return
  chart = echarts.init(chartRef.value)
  updateChart()
}

function buildChartOption() {
  const text = getCSSVar('--color-text')
  const textSecondary = getCSSVar('--color-text-secondary')
  const textTertiary = getCSSVar('--color-text-tertiary')
  const border = getCSSVar('--color-border')
  const borderSecondary = getCSSVar('--color-border-secondary')
  const bgWarm = getCSSVar('--color-bg-warm')
  const success = getCSSVar('--color-success') || '#7ec8a0'
  const error = getCSSVar('--color-error') || '#ff6b6b'
  const primary = getCSSVar('--color-primary') || '#ff8c42'

  const weights = props.data.map(d => d.weight).filter(w => w > 0)
  const avgWeight = weights.length > 0 ? mean(weights) : 0
  const minWeight = weights.length > 0 ? Math.min(...weights) : 0
  const maxWeight = weights.length > 0 ? Math.max(...weights) : 0
  const minIdx = props.data.findIndex(d => d.weight === minWeight)
  const maxIdx = props.data.findIndex(d => d.weight === maxWeight)

  return {
    tooltip: {
      trigger: 'axis',
      backgroundColor: bgWarm,
      borderColor: border,
      textStyle: { color: text },
    },
    grid: {
      top: 70,
      right: 20,
      bottom: 30,
      left: 46,
      containLabel: false,
    },
    xAxis: {
      type: 'category',
      data: props.data.map(d => d.month),
      axisLine: { lineStyle: { color: border } },
      axisLabel: { color: textSecondary, fontSize: 10 },
    },
    yAxis: {
      type: 'value',
      axisLine: { show: false },
      splitLine: { lineStyle: { color: borderSecondary } },
      axisLabel: { color: textSecondary, fontSize: 10 },
    },
    series: [
      {
        type: 'line',
        data: props.data.map(d => d.weight || null),
        smooth: true,
        symbol: 'circle',
        symbolSize: 6,
        connectNulls: false,
        lineStyle: { color: success, width: 2 },
        itemStyle: { color: success },
        areaStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: success + '25' },
            { offset: 1, color: success + '05' },
          ]),
        },
        markPoint: {
          data: [
            ...(minIdx >= 0 ? [{ type: 'min', name: 'Min', itemStyle: { color: error } }] : []),
            ...(maxIdx >= 0 ? [{ type: 'max', name: 'Max', itemStyle: { color: primary } }] : []),
          ],
          symbolSize: 24,
          symbolOffset: [0, '-50%'],
          label: {
            fontSize: 10,
            fontWeight: 'bold',
            position: 'top',
            distance: 8,
            formatter: '{c}',
          },
        },
        markLine: {
          silent: true,
          data: [
            {
              yAxis: avgWeight,
              lineStyle: { color: textTertiary, type: 'dashed', width: 1 },
              label: {
                formatter: `{c} ${t('insights.weightAnalysis.mean30d')}`,
                color: textTertiary,
                fontSize: 10,
              },
            },
          ],
        },
      },
    ],
  }
}

function updateChart() {
  if (!chart) return
  chart.setOption(buildChartOption())
}

watch(() => props.data, updateChart, { deep: true })

watchEffect(() => {
  getCSSVar('--color-text')
  if (chart) updateChart()
})

onMounted(async () => {
  await nextTick()
  initChart()
  window.addEventListener('resize', () => chart?.resize())
})
</script>

<template>
  <div class="card">
    <div class="card-head">
      <span class="card-title">{{ t('insights.weightAnalysis.yearCurve') }}</span>
    </div>
    <div class="card-body">
      <div ref="chartRef" :style="{ height: height + 'px', width: '100%' }" />
    </div>
  </div>
</template>

<style scoped>
.card {
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  transition: all var(--duration-normal) var(--ease-bounce);
  overflow: visible;
}
.card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
  border-color: var(--color-primary);
}
.card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}
.card-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px 0;
}
.card-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
.card-body {
  padding: 12px 16px 16px;
  overflow: visible;
}
</style>
