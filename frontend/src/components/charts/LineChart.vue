<script setup lang="ts">
import { ref, onMounted, nextTick, watch, watchEffect } from 'vue'
import * as echarts from 'echarts'

interface Props {
  data: Array<{ date: string; value: number }>
  color?: string
  height?: number
}

const props = withDefaults(defineProps<Props>(), {
  color: '#f59e0b',
  height: 300,
})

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
  const textSecondary = getCSSVar('--color-text-secondary') || '#78716c'
  const border = getCSSVar('--color-border') || '#e7e5e4'
  const borderSecondary = getCSSVar('--color-border-secondary') || '#f5f5f4'
  const bgWarm = getCSSVar('--color-bg-warm') || '#fff'
  const text = getCSSVar('--color-text') || '#1c1917'

  return {
    tooltip: {
      trigger: 'axis',
      backgroundColor: bgWarm,
      borderColor: border,
      textStyle: { color: text },
    },
    grid: {
      top: 20,
      right: 20,
      bottom: 30,
      left: 50,
    },
    xAxis: {
      type: 'category',
      data: props.data.map(d => d.date),
      axisLine: { lineStyle: { color: border } },
      axisLabel: { color: textSecondary, fontSize: 11 },
    },
    yAxis: {
      type: 'value',
      axisLine: { show: false },
      splitLine: { lineStyle: { color: borderSecondary } },
      axisLabel: { color: textSecondary, fontSize: 11 },
    },
    series: [{
      type: 'line',
      data: props.data.map(d => d.value),
      smooth: true,
      symbol: 'circle',
      symbolSize: 6,
      lineStyle: { color: props.color, width: 2 },
      itemStyle: { color: props.color },
      areaStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: props.color + '30' },
          { offset: 1, color: props.color + '05' },
        ]),
      },
    }],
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
  <div ref="chartRef" :style="{ height: height + 'px', width: '100%' }" />
</template>
