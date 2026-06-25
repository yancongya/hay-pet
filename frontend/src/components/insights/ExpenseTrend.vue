<script setup lang="ts">
import { ref, onMounted, watch, watchEffect } from 'vue'
import { useI18n } from 'vue-i18n'
import * as echarts from 'echarts'

interface Props {
  data: Array<{ month: string; amount: number }>
  height?: number
}

const props = withDefaults(defineProps<Props>(), {
  height: 220,
})

const { t } = useI18n()

const chartRef = ref<HTMLElement>()
let chart: echarts.ECharts | null = null

function initChart() {
  if (!chartRef.value) return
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

  return {
    tooltip: {
      trigger: 'axis',
      backgroundColor: bgWarm,
      borderColor: border,
      textStyle: { color: text, fontFamily: 'ZCOOL KuaiLe' },
      axisPointer: { type: 'shadow' },
    },
    grid: {
      top: 12,
      right: 12,
      bottom: 24,
      left: 40,
    },
    xAxis: {
      type: 'category',
      data: props.data.map(d => d.month),
      axisLine: { lineStyle: { color: border } },
      axisLabel: { color: textSecondary, fontSize: 10, fontFamily: 'ZCOOL KuaiLe' },
    },
    yAxis: {
      type: 'value',
      axisLine: { show: false },
      splitLine: { lineStyle: { color: borderSecondary } },
      axisLabel: { color: textSecondary, fontSize: 10 },
    },
    series: [{
      type: 'bar',
      data: props.data.map(d => d.amount),
      barWidth: '50%',
      itemStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: primary },
          { offset: 1, color: primary + '40' },
        ]),
        borderRadius: [4, 4, 0, 0],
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
  if (chart) {
    chart.setOption(buildChartOption())
  }
})

onMounted(() => {
  initChart()
  window.addEventListener('resize', () => chart?.resize())
})
</script>

<template>
  <div ref="chartRef" :style="{ height: height + 'px', width: '100%' }" />
</template>
