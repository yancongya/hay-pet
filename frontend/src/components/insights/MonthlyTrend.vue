<script setup lang="ts">
import { ref, onMounted, onBeforeUnmount, nextTick, watch, watchEffect } from 'vue'
import { useI18n } from 'vue-i18n'
import * as echarts from 'echarts'

interface TrendData {
  month: string
  weight: number
  expense: number
  events: number
}

interface Props {
  data: TrendData[]
  height?: number
}

const props = withDefaults(defineProps<Props>(), {
  height: 260,
})

const { t } = useI18n()

const chartRef = ref<HTMLElement>()
let chart: echarts.ECharts | null = null
let resizeObserver: ResizeObserver | null = null

function initChart() {
  if (!chartRef.value) return
  if (chartRef.value.clientWidth === 0 || chartRef.value.clientHeight === 0) return
  chart = echarts.init(chartRef.value)
  updateChart()
}

const getCSSVar = (name: string): string => {
  return getComputedStyle(document.documentElement).getPropertyValue(name).trim()
}

function buildChartOption() {
  const text = getCSSVar('--color-text')
  const textSecondary = getCSSVar('--color-text-secondary')
  const border = getCSSVar('--color-border')
  const borderSecondary = getCSSVar('--color-border-secondary')
  const bgWarm = getCSSVar('--color-bg-warm')
  const primary = getCSSVar('--color-primary')
  const success = getCSSVar('--color-success')
  const info = getCSSVar('--color-info')

  return {
    tooltip: {
      trigger: 'axis',
      backgroundColor: bgWarm,
      borderColor: border,
      textStyle: { color: text, fontFamily: 'ZCOOL KuaiLe' },
      axisPointer: { type: 'shadow' },
    },
    legend: {
      bottom: 0,
      textStyle: { color: textSecondary, fontSize: 11, fontFamily: 'ZCOOL KuaiLe' },
      itemWidth: 12,
      itemHeight: 8,
    },
    grid: {
      top: 16,
      right: 12,
      bottom: 36,
      left: 40,
    },
    xAxis: {
      type: 'category',
      data: props.data.map(d => d.month),
      axisLine: { lineStyle: { color: border } },
      axisLabel: { color: textSecondary, fontSize: 10, fontFamily: 'ZCOOL KuaiLe' },
    },
    yAxis: [
      {
        type: 'value',
        name: t('insights.chart.weightKg'),
        position: 'left',
        axisLine: { show: false },
        splitLine: { lineStyle: { color: borderSecondary } },
        axisLabel: { color: textSecondary, fontSize: 10 },
      },
      {
        type: 'value',
        name: t('insights.chart.expenseYuan'),
        position: 'right',
        axisLine: { show: false },
        splitLine: { show: false },
        axisLabel: { color: textSecondary, fontSize: 10 },
      },
    ],
    series: [
      {
        name: t('insights.tab.weight'),
        type: 'line',
        data: props.data.map(d => d.weight),
        smooth: true,
        symbol: 'circle',
        symbolSize: 5,
        lineStyle: { color: success, width: 2 },
        itemStyle: { color: success },
        areaStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: success + '20' },
            { offset: 1, color: success + '05' },
          ]),
        },
      },
      {
        name: t('insights.tab.expense'),
        type: 'bar',
        yAxisIndex: 1,
        data: props.data.map(d => d.expense),
        barWidth: '40%',
        itemStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: primary },
            { offset: 1, color: primary + '40' },
          ]),
          borderRadius: [4, 4, 0, 0],
        },
      },
      {
        name: t('insights.tab.event'),
        type: 'bar',
        data: props.data.map(d => d.events),
        barWidth: '40%',
        itemStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: info },
            { offset: 1, color: info + '40' },
          ]),
          borderRadius: [4, 4, 0, 0],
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
  if (chart) {
    chart.setOption(buildChartOption())
  }
})

onMounted(async () => {
  await nextTick()
  if (chartRef.value && chartRef.value.clientWidth > 0 && chartRef.value.clientHeight > 0) {
    initChart()
  } else if (chartRef.value) {
    resizeObserver = new ResizeObserver(() => {
      if (chartRef.value && chartRef.value.clientWidth > 0 && chartRef.value.clientHeight > 0 && !chart) {
        initChart()
        resizeObserver?.disconnect()
        resizeObserver = null
      }
    })
    resizeObserver.observe(chartRef.value)
  }
  window.addEventListener('resize', () => chart?.resize())
})

onBeforeUnmount(() => {
  resizeObserver?.disconnect()
  resizeObserver = null
  chart?.dispose()
  chart = null
})
</script>

<template>
  <div class="monthly-trend">
    <div class="trend-header">
      <span class="trend-title">{{ t('insights.trend.monthlyTrend') }}</span>
    </div>
    <div ref="chartRef" :style="{ height: height + 'px', width: '100%' }" />
  </div>
</template>

<style scoped>
.monthly-trend {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  padding: 14px;
}

.trend-header {
  margin-bottom: 8px;
}

.trend-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
</style>
