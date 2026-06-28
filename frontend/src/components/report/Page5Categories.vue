<script setup lang="ts">
import type { AnnualReportData } from '@/utils/report'
import { categoriesInsight } from '@/utils/report'
import InsightLine from './InsightLine.vue'
import { UtensilsCrossed, Stethoscope, Scissors, Package, MoreHorizontal } from 'lucide-vue-next'

const props = defineProps<{
  data: AnnualReportData
}>()

const insight = categoriesInsight(props.data)

const iconMap: Record<string, any> = {
  UtensilsCrossed,
  Stethoscope,
  Scissors,
  Package,
  MoreHorizontal,
}

function getIcon(iconName: string) {
  return iconMap[iconName] || MoreHorizontal
}
</script>

<template>
  <div class="page-categories">
    <div class="bg-gradient" />

    <div class="content">
      <h2 class="section-title">花费分类</h2>
      <p class="section-subtitle">Top 5 花费类别</p>

      <div class="categories-list">
        <div
          v-for="(cat, index) in data.topCategories"
          :key="cat.category"
          class="category-row"
        >
          <div class="category-rank">{{ index + 1 }}</div>
          <div class="category-icon">
            <component :is="getIcon(cat.icon || '')" :size="18" />
          </div>
          <div class="category-info">
            <div class="category-name">{{ cat.category }}</div>
            <div class="category-bar-track">
              <div
                class="category-bar-fill"
                :style="{ width: `${cat.percent}%` }"
              />
            </div>
          </div>
          <div class="category-amount">¥{{ cat.amount.toLocaleString() }}</div>
          <div class="category-percent">{{ cat.percent.toFixed(1) }}%</div>
        </div>
      </div>

      <div class="insight">
        <InsightLine :text-key="insight.textKey" :args="insight.args" :delay="0.5" />
      </div>
    </div>
  </div>
</template>

<style scoped>
.page-categories {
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
  background: radial-gradient(ellipse at 60% 50%, rgba(255, 140, 66, 0.06) 0%, transparent 60%);
}

.content {
  position: relative;
  z-index: 2;
  padding: 0 8vw;
  width: 100%;
  max-width: 48rem;
}

.section-title {
  font-size: clamp(1.75rem, 4vw, 3rem);
  font-weight: 700;
  color: rgba(255, 255, 255, 0.9);
  margin: 0;
  font-family: var(--font-handwrite, sans-serif);
}

.section-subtitle {
  font-size: 0.875rem;
  color: rgba(255, 255, 255, 0.35);
  margin: 0.5rem 0 2rem 0;
}

.categories-list {
  display: flex;
  flex-direction: column;
  gap: 0.75rem;
}

.category-row {
  display: flex;
  align-items: center;
  gap: 1rem;
  padding: 0.75rem 0;
  border-bottom: 1px solid rgba(255, 255, 255, 0.04);
}

.category-rank {
  font-size: 0.75rem;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.2);
  width: 1.5rem;
  text-align: center;
  font-family: var(--font-handwrite, monospace);
}

.category-icon {
  width: 36px;
  height: 36px;
  background: rgba(255, 140, 66, 0.1);
  border-radius: 8px;
  display: flex;
  align-items: center;
  justify-content: center;
  color: #ff8c42;
  flex-shrink: 0;
}

.category-info {
  flex: 1;
  min-width: 0;
}

.category-name {
  font-size: 0.875rem;
  font-weight: 500;
  color: rgba(255, 255, 255, 0.8);
  margin-bottom: 4px;
}

.category-bar-track {
  height: 4px;
  background: rgba(255, 255, 255, 0.06);
  border-radius: 2px;
  overflow: hidden;
}

.category-bar-fill {
  height: 100%;
  background: linear-gradient(90deg, #ff8c42, #ffa366);
  border-radius: 2px;
  transition: width 1s cubic-bezier(0.16, 1, 0.3, 1);
}

.category-amount {
  font-size: 0.875rem;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.7);
  font-family: var(--font-handwrite, monospace);
  min-width: 4rem;
  text-align: right;
}

.category-percent {
  font-size: 0.75rem;
  color: rgba(255, 255, 255, 0.35);
  min-width: 3rem;
  text-align: right;
}

.insight {
  margin-top: 2.5rem;
  font-size: 0.95rem;
  line-height: 1.7;
  color: rgba(255, 255, 255, 0.5);
}

@media (max-width: 640px) {
  .content {
    padding: 0 6vw;
  }

  .category-row {
    gap: 0.75rem;
  }

  .category-icon {
    width: 32px;
    height: 32px;
  }

  .category-amount {
    min-width: 3rem;
    font-size: 0.8rem;
  }

  .category-percent {
    display: none;
  }
}
</style>
