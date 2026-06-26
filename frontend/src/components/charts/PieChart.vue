<script setup lang="ts">
import { ref, onMounted, nextTick, watch, watchEffect } from 'vue'
import * as echarts from 'echarts'

interface Props {
  data: Array<{ name: string; value: number }>
  colors?: string[]
  height?: number
}

const props = withDefaults(defineProps<Props>(), {
  colors: () => ['#f59e0b', '#3b82f6', '#10b981', '#ef4444', '#8b5cf6', '#ec4899'],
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
  const border = getCSSVar('--color-border') || '#f0f0f0'
  const bgWarm = getCSSVar('--color-bg-warm') || '#fff'
  const text = getCSSVar('--color-text') || '#1c1917'
  const bgElevated = getCSSVar('--color-bg-elevated') || '#fff'

  return {
    tooltip: {
      trigger: 'item',
      backgroundColor: bgWarm,
      borderColor: border,
      textStyle: { color: text },
    },
    legend: {
      bottom: 0,
      textStyle: { color: textSecondary, fontSize: 11 },
    },
    series: [{
      type: 'pie',
      radius: ['40%', '70%'],
      center: ['50%', '45%'],
      avoidLabelOverlap: false,
      itemStyle: { borderRadius: 6, borderColor: bgElevated, borderWidth: 2 },
      label: { show: false },
      emphasis: {
        label: { show: true, fontSize: 14, fontWeight: 'bold' },
      },
      data: props.data.map((d, i) => ({
        ...d,
        itemStyle: { color: props.colors[i % props.colors.length] },
      })),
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
