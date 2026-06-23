/**
 * ECharts统一配置
 * 解决多个组件重复注册ECharts组件的问题
 */

import { use } from 'echarts/core'
import { CanvasRenderer } from 'echarts/renderers'
import { 
  LineChart, 
  PieChart, 
  BarChart, 
  ScatterChart 
} from 'echarts/charts'
import {
  TitleComponent,
  TooltipComponent,
  LegendComponent,
  GridComponent,
  DatasetComponent,
  DataZoomComponent
} from 'echarts/components'

// 标记是否已经初始化
let isInitialized = false

/**
 * 初始化ECharts组件
 * 只会执行一次，避免重复注册
 */
export function initECharts() {
  if (isInitialized) {
    console.log('ECharts组件已经初始化，跳过重复注册')
    return
  }

  try {
    // 检查是否已经有ECharts实例存在
    if (typeof window !== 'undefined' && window.echarts) {
      console.log('检测到已存在的ECharts实例，跳过注册')
      isInitialized = true
      return
    }

    // 注册所有需要的ECharts组件
    use([
      // 渲染器
      CanvasRenderer,

      // 图表类型
      LineChart,
      PieChart,
      BarChart,
      ScatterChart,

      // 组件
      TitleComponent,
      TooltipComponent,
      LegendComponent,
      GridComponent,
      DatasetComponent,
      DataZoomComponent
    ])

    isInitialized = true
    console.log('ECharts组件初始化完成')
  } catch (error) {
    console.warn('ECharts组件初始化失败:', error)
    // 即使失败也标记为已初始化，避免重复尝试
    isInitialized = true
  }
}

/**
 * 获取初始化状态
 */
export function isEChartsInitialized() {
  return isInitialized
}

/**
 * 重置初始化状态（仅用于测试）
 */
export function resetEChartsInitialization() {
  isInitialized = false
}

// 禁用ECharts的重复注册警告
if (typeof window !== 'undefined') {
  // 重写console.warn来过滤ECharts警告
  const originalWarn = console.warn
  console.warn = function(...args) {
    const message = args.join(' ')
    // 过滤ECharts相关的警告
    if (message.includes('[ECharts]') ||
        message.includes('Already has an implementation') ||
        message.includes('exists.')) {
      return // 忽略这些警告
    }
    originalWarn.apply(console, args)
  }
}

// 自动初始化
initECharts()
