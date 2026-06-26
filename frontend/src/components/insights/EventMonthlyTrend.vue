<script setup lang="ts">
import { ref, onMounted, nextTick, watch, watchEffect } from 'vue'
import { useI18n } from 'vue-i18n'
import * as echarts from 'echarts'

interface Props {
  data: Array<{ month: string; count: number }>
  height?: number
}

const props = withDefaults(defineProps<Props>(), {
  height: 220,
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
  const border = getCSSVar('--color-border')
  const borderSecondary = getCSSVar('--color-border-secondary')
  const bgWarm = getCSSVar('--color-bg-warm')
  const info = getCSSVar('--color-info') || '#74b9ff'

  return {
    tooltip: {
      trigger: 'axis',
      backgroundColor: bgWarm,
      borderColor: border,
      textStyle: { color: text, fontFamily: 'ZCOOL KuaiLe' },
      axisPointer: { type: 'shadow' },
    },
    grid: {
      top: 16,
      right: 12,
      bottom: 28,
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
      data: props.data.map(d => d.count),
      barWidth: '60%',
      itemStyle: {
        color: new echarts.graphic.LinearGradient(0, 0, 0, 1, [
          { offset: 0, color: info },
          { offset: 1, color: info + '40' },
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
  if (chart) updateChart()
})

onMounted(async () => {
  await nextTick()
  initChart()
  window.addEventListener('resize', () => chart?.resize())
})
</script>

<template>
  <div class="event-monthly-trend">
    <div class="trend-header">
      <span class="trend-title">{{ t('insights.event.monthlyTrend') }}</span>
    </div>
    <div ref="chartRef" :style="{ height: height + 'px', width: '100%' }" />
  </div>
</template>

<style scoped>
.event-monthly-trend {
  display: flex;
  flex-direction: column;
}

.trend-header {
  padding: 14px 16px 0;
}

.trend-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}
</style>
