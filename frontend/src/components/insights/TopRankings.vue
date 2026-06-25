<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'

interface RankItem {
  name: string
  count: number
  value?: number
}

interface Props {
  expenseRanks: RankItem[]
  eventRanks: RankItem[]
}

const props = defineProps<Props>()

const { t } = useI18n()

const maxExpenseCount = computed(() => Math.max(...props.expenseRanks.map(r => r.count), 1))
const maxEventCount = computed(() => Math.max(...props.eventRanks.map(r => r.count), 1))
</script>

<template>
  <div class="top-rankings">
    <!-- 花费排行 -->
    <div class="ranking-section">
      <div class="section-header">
        <span class="section-title">{{ t('insights.ranking.expense') }}</span>
      </div>
      <div v-if="expenseRanks.length === 0" class="empty-hint">{{ t('common.empty.noData') }}</div>
      <div v-else class="rank-list">
        <div
          v-for="(item, index) in expenseRanks.slice(0, 5)"
          :key="item.name"
          class="rank-item"
        >
          <span class="rank-index" :class="{ top: index < 3 }">{{ index + 1 }}</span>
          <span class="rank-name">{{ item.name }}</span>
          <div class="rank-bar-wrapper">
            <div
              class="rank-bar"
              :style="{ width: (item.count / maxExpenseCount * 100) + '%' }"
            />
          </div>
          <span class="rank-count">{{ item.count }}{{ t('common.unit.transactions') }}</span>
          <span v-if="item.value !== undefined" class="rank-value">¥{{ item.value }}</span>
        </div>
      </div>
    </div>

    <!-- 事件排行 -->
    <div class="ranking-section">
      <div class="section-header">
        <span class="section-title">{{ t('insights.ranking.event') }}</span>
      </div>
      <div v-if="eventRanks.length === 0" class="empty-hint">{{ t('common.empty.noData') }}</div>
      <div v-else class="rank-list">
        <div
          v-for="(item, index) in eventRanks.slice(0, 5)"
          :key="item.name"
          class="rank-item"
        >
          <span class="rank-index" :class="{ top: index < 3 }">{{ index + 1 }}</span>
          <span class="rank-name">{{ item.name }}</span>
          <div class="rank-bar-wrapper">
            <div
              class="rank-bar event-bar"
              :style="{ width: (item.count / maxEventCount * 100) + '%' }"
            />
          </div>
          <span class="rank-count">{{ item.count }}{{ t('common.unit.times') }}</span>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.top-rankings {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 10px;
}

@media (max-width: 768px) {
  .top-rankings {
    grid-template-columns: 1fr;
  }
}

.ranking-section {
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  padding: 14px;
}

.section-header {
  margin-bottom: 10px;
}

.section-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.empty-hint {
  font-size: 13px;
  color: var(--color-text-tertiary);
  text-align: center;
  padding: 20px 0;
}

.rank-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.rank-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.rank-index {
  width: 18px;
  font-size: 12px;
  font-weight: 700;
  color: var(--color-text-tertiary);
  text-align: center;
  flex-shrink: 0;
  font-family: var(--font-handwrite);
}

.rank-index.top {
  color: var(--color-primary);
}

.rank-name {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text);
  min-width: 56px;
  max-width: 80px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  flex-shrink: 0;
}

.rank-bar-wrapper {
  flex: 1;
  height: 6px;
  background: var(--color-border);
  border-radius: 3px;
  overflow: hidden;
}

.rank-bar {
  height: 100%;
  background: var(--color-primary);
  border-radius: 3px;
  transition: width 0.6s var(--ease-bounce);
}

.rank-bar.event-bar {
  background: var(--color-info);
}

.rank-count {
  font-size: 11px;
  color: var(--color-text-tertiary);
  flex-shrink: 0;
  min-width: 30px;
  text-align: right;
}

.rank-value {
  font-size: 11px;
  font-weight: 700;
  color: var(--color-text-secondary);
  flex-shrink: 0;
  font-family: var(--font-handwrite);
}
</style>
