<script setup lang="ts">
import { Activity, MonitorSmartphone, Ruler } from 'lucide-vue-next'

defineProps<{ weightUnit: string; currencyUnit: string }>()
</script>

<template>
  <div class="health-guidance" role="note" aria-label="健康指标填写说明">
    <div><Ruler :size="16" /><span><strong>单位</strong>体重统一填 {{ weightUnit }}，月花费填 {{ currencyUnit }}；不要在数值中混入单位。</span></div>
    <div><Activity :size="16" /><span><strong>范围</strong>下限 ≤ 均值 ≤ 上限，且均为非负数；数值是品种参考，不代替临床判断。</span></div>
    <div><MonitorSmartphone :size="16" /><span><strong>客户端影响</strong>保存后 Web 与 Flutter 的健康分析、异常体重提示和报告基准将共用这些值。</span></div>
  </div>
</template>

<style scoped>
.health-guidance { display: grid; gap: 8px; margin: 0 0 16px; padding: 12px; border: 1px solid var(--border-color); border-radius: 8px; background: var(--bg-secondary); color: var(--text-secondary); font-size: 13px; }
.health-guidance div { display: flex; align-items: flex-start; gap: 8px; }
.health-guidance svg { flex: 0 0 auto; margin-top: 2px; color: var(--primary-color); }
.health-guidance strong { margin-right: 6px; color: var(--text-primary); }
</style>
