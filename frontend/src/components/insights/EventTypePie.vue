<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import PieChart from '@/components/charts/PieChart.vue'

interface Props {
  data: Array<{ name: string; value: number }>
}

const props = defineProps<Props>()
const { t } = useI18n()

const total = computed(() => props.data.reduce((sum, d) => sum + d.value, 0))
</script>

<template>
  <div class="event-type-pie">
    <div class="pie-header">
      <span class="pie-title">{{ t('insights.event.typeDistribution') }}</span>
      <span class="pie-meta">{{ t('insights.event.totalCount', { count: total }) }}</span>
    </div>
    <PieChart :data="data" :height="220" />
  </div>
</template>

<style scoped>
.event-type-pie {
  display: flex;
  flex-direction: column;
}

.pie-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px 0;
}

.pie-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.pie-meta {
  font-size: 11px;
  color: var(--color-text-tertiary);
}
</style>
