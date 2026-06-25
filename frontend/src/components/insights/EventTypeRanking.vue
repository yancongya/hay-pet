<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'

interface Props {
  data: Array<{ name: string; count: number }>
}

const props = defineProps<Props>()
const { t } = useI18n()

const total = computed(() => props.data.reduce((sum, d) => sum + d.count, 0))
</script>

<template>
  <div class="event-type-ranking">
    <div class="ranking-header">
      <span class="ranking-title">{{ t('insights.event.typeRanking') }}</span>
    </div>
    <div class="rank-list">
      <div v-for="(r, i) in data" :key="r.name" class="rank-item">
        <span class="rank-idx" :class="{ top: i < 3 }">{{ i + 1 }}</span>
        <span class="rank-name">{{ r.name }}</span>
        <div class="rank-bar-bg">
          <div
            class="rank-bar"
            :style="{ width: (total > 0 ? r.count / total * 100 : 0) + '%', background: 'var(--color-info)' }"
          />
        </div>
        <span class="rank-val">{{ r.count }}{{ t('common.unit.times') }}</span>
        <span class="rank-pct">{{ total > 0 ? (r.count / total * 100).toFixed(1) : 0 }}%</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.event-type-ranking {
  display: flex;
  flex-direction: column;
}

.ranking-header {
  padding: 14px 16px 0;
}

.ranking-title {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.rank-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding: 12px 16px 16px;
}

.rank-item {
  display: flex;
  align-items: center;
  gap: 8px;
}

.rank-idx {
  width: 18px;
  font-size: 12px;
  font-weight: 700;
  color: var(--color-text-tertiary);
  text-align: center;
  font-family: var(--font-handwrite);
}

.rank-idx.top {
  color: var(--color-primary);
}

.rank-name {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text);
  min-width: 48px;
}

.rank-bar-bg {
  flex: 1;
  height: 6px;
  background: var(--color-border);
  border-radius: 3px;
  overflow: hidden;
}

.rank-bar {
  height: 100%;
  border-radius: 3px;
  transition: width var(--duration-normal) var(--ease-bounce);
}

.rank-val {
  font-size: 12px;
  font-weight: 700;
  color: var(--color-text);
  min-width: 48px;
  text-align: right;
  font-family: var(--font-handwrite);
}

.rank-pct {
  font-size: 11px;
  color: var(--color-text-tertiary);
  min-width: 36px;
  text-align: right;
}
</style>
