<script setup lang="ts">
import { ref, onMounted, watch, computed } from 'vue'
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

function initChart() {
  if (!chartRef.value) return
  chart = echarts.init(chartRef.value)
  updateChart()
}

function updateChart() {
  if (!chart) return

  chart.setOption({
    tooltip: {
      trigger: 'axis',
      backgroundColor: 'rgba(255,255,255,0.95)',
      borderColor: '#f0ebe3',
      textStyle: { color: '#2d3436', fontFamily: 'ZCOOL KuaiLe' },
      axisPointer: { type: 'shadow' },
    },
    legend: {
      bottom: 0,
      textStyle: { color: '#636e72', fontSize: 11, fontFamily: 'ZCOOL KuaiLe' },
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
      axisLine: { lineStyle: { color: '#f0ebe3' } },
      axisLabel: { color: '#636e72', fontSize: 10, fontFamily: 'ZCOOL KuaiLe' },
    },
    yAxis: [
      {
        type: 'value',
        name: t('insights.chart.weightKg'),
        position: 'left',
        axisLine: { show: false },
        splitLine: { lineStyle: { color: '#f5f0ea' } },
        axisLabel: { color: '#636e72', fontSize: 10 },
      },
      {
        type: 'value',
        name: t('insights.chart.expenseYuan'),
        position: 'right',
        axisLine: { show: false },
        splitLine: { show: false },
        axisLabel: { color: '#636e72', fontSize: 10 },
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
        lineStyle: { color: '#10b981', width: 2 },
        itemStyle: { color: '#10b981' },
        areaStyle: {
          color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
            { offset: 0, color: '#10b98120' },
            { offset: 1, color: '#10b98105' },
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
            { offset: 0, color: '#8b5cf6' },
            { offset: 1, color: '#8b5cf640' },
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
            { offset: 0, color: '#3b82f6' },
            { offset: 1, color: '#3b82f640' },
          ]),
          borderRadius: [4, 4, 0, 0],
        },
      },
    ],
  })
}

watch(() => props.data, updateChart, { deep: true })

onMounted(() => {
  initChart()
  window.addEventListener('resize', () => chart?.resize())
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
