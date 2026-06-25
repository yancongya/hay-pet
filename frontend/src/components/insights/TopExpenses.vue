<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'

interface ExpenseItem {
  category: string
  amount: number
  date: string
  description?: string
}

interface Props {
  records: ExpenseItem[]
}

const props = defineProps<Props>()

const { t } = useI18n()

const maxAmount = computed(() => {
  return props.records.length > 0 ? props.records[0].amount : 1
})
</script>

<template>
  <div class="top-expenses">
    <div v-for="(item, i) in records" :key="i" class="top-item">
      <span class="top-rank" :class="{ top: i < 3 }">{{ i + 1 }}</span>
      <div class="top-info">
        <div class="top-row">
          <span class="top-category">{{ item.category }}</span>
          <span class="top-amount">¥{{ item.amount.toLocaleString() }}</span>
        </div>
        <div class="top-row">
          <span class="top-date">{{ item.date.slice(0, 10) }}</span>
          <span v-if="item.description" class="top-desc">{{ item.description }}</span>
        </div>
        <div class="top-bar-bg">
          <div
            class="top-bar"
            :style="{ width: (maxAmount > 0 ? item.amount / maxAmount * 100 : 0) + '%' }"
          />
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.top-expenses {
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.top-item {
  display: flex;
  align-items: flex-start;
  gap: 10px;
}
.top-rank {
  width: 20px;
  font-size: 13px;
  font-weight: 800;
  color: var(--color-text-tertiary);
  text-align: center;
  font-family: var(--font-handwrite);
  flex-shrink: 0;
  padding-top: 1px;
}
.top-rank.top { color: var(--color-error); }
.top-info {
  flex: 1;
  min-width: 0;
}
.top-row {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: 8px;
}
.top-category {
  font-size: 13px;
  font-weight: 700;
  color: var(--color-text);
}
.top-amount {
  font-size: 14px;
  font-weight: 800;
  color: var(--color-error);
  font-family: var(--font-handwrite);
  flex-shrink: 0;
}
.top-date {
  font-size: 11px;
  color: var(--color-text-tertiary);
}
.top-desc {
  font-size: 11px;
  color: var(--color-text-tertiary);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  max-width: 120px;
}
.top-bar-bg {
  height: 5px;
  background: var(--color-border);
  border-radius: 3px;
  overflow: hidden;
  margin-top: 4px;
}
.top-bar {
  height: 100%;
  background: var(--color-error);
  border-radius: 3px;
  transition: width var(--duration-normal) var(--ease-bounce);
}
</style>
