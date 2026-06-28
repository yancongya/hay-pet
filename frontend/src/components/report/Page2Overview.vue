<script setup lang="ts">
import type { AnnualReportData } from '@/utils/report'
import { overviewInsight } from '@/utils/report'
import BigNumber from './BigNumber.vue'
import InsightLine from './InsightLine.vue'

const props = defineProps<{
  data: AnnualReportData
}>()

const insight = overviewInsight(props.data)
</script>

<template>
  <div class="page-overview">
    <div class="bg-gradient" />

    <div class="content">
      <h2 class="section-title">年度总览</h2>

      <div class="stats-grid">
        <div class="stat-item">
          <div class="stat-label">总记录</div>
          <div class="stat-value">
            <BigNumber :value="data.totalRecords" :size="56" class-name="text-white" />
          </div>
        </div>

        <div class="stat-item">
          <div class="stat-label">记录天数</div>
          <div class="stat-value">
            <BigNumber :value="data.recordingDays" :suffix="`/${data.totalDays}`" :size="56" class-name="text-white" />
          </div>
        </div>

        <div class="stat-item">
          <div class="stat-label">花费记录</div>
          <div class="stat-value">
            <BigNumber :value="data.totalExpenses" :size="48" class-name="text-emerald" />
          </div>
        </div>

        <div class="stat-item">
          <div class="stat-label">事件记录</div>
          <div class="stat-value">
            <BigNumber :value="data.totalEvents" :size="48" class-name="text-blue" />
          </div>
        </div>
      </div>

      <div class="insight">
        <InsightLine :text-key="insight.textKey" :args="insight.args" :delay="0.6" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.page-overview {
  position: relative;
  height: 100%;
  width: 100%;
  display: flex;
  align-items: center;
  overflow: hidden;
  background: #1a1510;
}

.bg-gradient {
  position: absolute;
  inset: 0;
  background: radial-gradient(ellipse at 30% 60%, rgba(255, 140, 66, 0.1) 0%, transparent 60%);
}

.content {
  position: relative;
  z-index: 2;
  padding: 0 8vw;
  max-width: 64rem;
}

.section-title {
  font-size: clamp(1.75rem, 4vw, 3rem);
  font-weight: 700;
  color: rgba(255, 255, 255, 0.9);
  margin: 0 0 3rem 0;
  font-family: var(--font-handwrite, sans-serif);
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 2.5rem 4rem;
}

.stat-item {
  display: flex;
  flex-direction: column;
  gap: 0.5rem;
}

.stat-label {
  font-size: 0.65rem;
  letter-spacing: 0.25em;
  text-transform: uppercase;
  color: rgba(255, 255, 255, 0.35);
}

.insight {
  margin-top: 3.5rem;
  max-width: 40rem;
  font-size: clamp(1rem, 2vw, 1.25rem);
  line-height: 1.7;
  color: rgba(255, 255, 255, 0.65);
}

.text-emerald {
  color: #6ee7b7;
}

.text-blue {
  color: #93c5fd;
}

@media (max-width: 640px) {
  .content {
    padding: 0 6vw;
  }

  .section-title {
    margin-bottom: 2rem;
  }

  .stats-grid {
    gap: 2rem 2.5rem;
  }

  .insight {
    margin-top: 2.5rem;
  }
}
</style>
