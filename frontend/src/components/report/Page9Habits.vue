<script setup lang="ts">
import { ref, onMounted } from 'vue'
import type { AnnualReportData } from '@/utils/report'
import { habitsInsight } from '@/utils/report'
import BigNumber from './BigNumber.vue'
import InsightLine from './InsightLine.vue'
import { Flame, DollarSign, FileText } from 'lucide-vue-next'

const props = defineProps<{
  data: AnnualReportData
}>()

const insight = habitsInsight(props.data)
const isVisible = ref(false)

onMounted(() => {
  setTimeout(() => {
    isVisible.value = true
  }, 200)
})

const streakPercent = Math.min((props.data.maxConsecutiveDays / 100) * 100, 100)
</script>

<template>
  <div class="habits-page">
    <h2 class="page-title">习惯画像</h2>

    <div class="streak-section">
      <div class="streak-header">
        <div class="streak-icon">
          <Flame :size="24" />
        </div>
        <div class="streak-label">最长连续记录</div>
      </div>
      <div class="streak-bar-track">
        <div
          class="streak-bar-fill"
          :class="{ visible: isVisible }"
          :style="{ width: isVisible ? `${streakPercent}%` : '0%' }"
        />
      </div>
      <div class="streak-value">
        <BigNumber :value="data.maxConsecutiveDays" suffix="天" />
      </div>
    </div>

    <div class="habits-grid">
      <div class="habit-card">
        <div class="habit-icon">
          <DollarSign :size="24" />
        </div>
        <BigNumber :value="data.avgDailyExpense" prefix="¥" :decimals="0" />
        <div class="habit-label">日均花费</div>
      </div>

      <div class="habit-card">
        <div class="habit-icon">
          <FileText :size="24" />
        </div>
        <BigNumber :value="data.recordsPerWeekAvg" suffix="笔" :decimals="1" />
        <div class="habit-label">周均记录</div>
      </div>
    </div>

    <div class="insight-container">
      <InsightLine :text-key="insight.textKey" :args="insight.args" />
    </div>
  </div>
</template>

<style scoped>
.habits-page {
  padding: 2rem;
}

.page-title {
  text-align: center;
  font-size: 1.5rem;
  font-weight: 700;
  margin-bottom: 2rem;
  font-family: var(--font-handwrite, sans-serif);
}

.streak-section {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  padding: 1.5rem;
  margin-bottom: 1.5rem;
}

.streak-header {
  display: flex;
  align-items: center;
  gap: 0.75rem;
  margin-bottom: 1rem;
}

.streak-icon {
  width: 40px;
  height: 40px;
  background: linear-gradient(135deg, var(--color-warning), var(--color-error));
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  justify-content: center;
  color: white;
}

.streak-label {
  font-size: 0.875rem;
  font-weight: 600;
}

.streak-bar-track {
  width: 100%;
  height: 12px;
  background: var(--color-bg-secondary);
  border-radius: 6px;
  overflow: hidden;
  margin-bottom: 1rem;
}

.streak-bar-fill {
  height: 100%;
  border-radius: 6px;
  background: linear-gradient(90deg, var(--color-warning), var(--color-error));
  width: 0%;
  transition: width 1.5s cubic-bezier(0.16, 1, 0.3, 1);
}

.streak-bar-fill.visible {
  width: var(--target-width, 0%);
}

.streak-value {
  text-align: center;
}

.habits-grid {
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 1rem;
}

.habit-card {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  padding: 1.5rem;
  text-align: center;
  transition: all var(--duration-normal) var(--ease-out);
}

.habit-card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg);
}

.habit-icon {
  width: 48px;
  height: 48px;
  background: var(--color-primary-bg);
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  justify-content: center;
  margin: 0 auto 0.5rem;
  color: var(--color-primary);
}

.habit-label {
  font-size: 0.75rem;
  color: var(--color-text-secondary);
  margin-top: 0.5rem;
}

.insight-container {
  margin-top: 2rem;
  text-align: center;
  padding: 1rem;
  background: var(--color-bg-secondary);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
}

@media (max-width: 768px) {
  .habits-page {
    padding: 1rem;
  }

  .habits-grid {
    gap: 0.75rem;
  }

  .habit-card {
    padding: 1rem;
  }
}
</style>
