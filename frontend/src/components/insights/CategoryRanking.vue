<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'

interface CategoryItem {
  name: string
  amount: number
  count: number
  color: string
}

interface Props {
  categories: CategoryItem[]
  title?: string
}

const props = withDefaults(defineProps<Props>(), {
  title: 'insights.category.title',
})

const { t } = useI18n()

const total = computed(() => props.categories.reduce((sum, c) => sum + c.amount, 0))

const sortedCategories = computed(() =>
  [...props.categories].sort((a, b) => b.amount - a.amount).slice(0, 6)
)
</script>

<template>
  <div class="category-ranking">
    <div class="ranking-header">
      <span class="ranking-title">{{ t(title) }}</span>
      <span class="ranking-total">{{ t('insights.category.total', { amount: total.toLocaleString() }) }}</span>
    </div>
    <div class="ranking-list">
      <div
        v-for="(cat, index) in sortedCategories"
        :key="cat.name"
        class="ranking-item"
      >
        <div class="ranking-rank" :style="{ color: index < 3 ? cat.color : 'var(--color-text-tertiary)' }">
          {{ index + 1 }}
        </div>
        <div class="ranking-info">
          <div class="ranking-name-row">
            <span class="ranking-name">{{ cat.name }}</span>
            <span class="ranking-amount">¥{{ cat.amount.toLocaleString() }}</span>
          </div>
          <div class="ranking-bar">
            <div
              class="ranking-bar-fill"
              :style="{
                width: (total > 0 ? (cat.amount / total * 100) : 0) + '%',
                background: cat.color,
              }"
            />
          </div>
          <div class="ranking-meta">
            <span>{{ cat.count }} {{ t('common.unit.transactions') }}</span>
            <span>{{ total > 0 ? (cat.amount / total * 100).toFixed(1) : 0 }}%</span>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.category-ranking {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  padding: 14px;
}

.ranking-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 12px;
}

.ranking-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.ranking-total {
  font-size: 12px;
  color: var(--color-text-tertiary);
  font-family: var(--font-handwrite);
}

.ranking-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.ranking-item {
  display: flex;
  align-items: flex-start;
  gap: 10px;
}

.ranking-rank {
  width: 20px;
  font-size: 13px;
  font-weight: 800;
  text-align: center;
  flex-shrink: 0;
  padding-top: 2px;
  font-family: var(--font-handwrite);
}

.ranking-info {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.ranking-name-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.ranking-name {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text);
}

.ranking-amount {
  font-size: 13px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.ranking-bar {
  height: 4px;
  background: var(--color-border);
  border-radius: 2px;
  overflow: hidden;
}

.ranking-bar-fill {
  height: 100%;
  border-radius: 2px;
  transition: width 0.6s var(--ease-bounce);
}

.ranking-meta {
  display: flex;
  justify-content: space-between;
  font-size: 11px;
  color: var(--color-text-tertiary);
}
</style>
