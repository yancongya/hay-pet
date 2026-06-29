<script setup lang="ts">
import { ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { useDatabaseStats } from '@/composables/useDatabaseStats'
import { Database } from 'lucide-vue-next'

const { t } = useI18n()
const { categories, totalSizeKB, recordCount, globalStats } = useDatabaseStats()

const hoveredName = ref<string | null>(null)

function formatBytes(bytes: number): string {
  if (bytes < 1024) return bytes + ' B'
  if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + ' KB'
  return (bytes / (1024 * 1024)).toFixed(2) + ' MB'
}
</script>

<template>
  <div class="db-panel">
    <div class="db-header">
      <div class="db-header-left">
        <Database :size="14" />
        <span>{{ t('database.title') }}</span>
      </div>
      <span class="db-total">{{ totalSizeKB }} KB</span>
    </div>

    <!-- 堆叠横条 -->
    <div class="db-bar">
      <div
        v-for="cat in categories"
        :key="cat.name"
        class="db-bar-seg"
        :class="{ dimmed: hoveredName && hoveredName !== cat.name }"
        :style="{ width: cat.percentage + '%', background: cat.color }"
        @mouseenter="hoveredName = cat.name"
        @mouseleave="hoveredName = null"
      />
    </div>

    <!-- 分类明细 -->
    <div class="db-list">
      <div
        v-for="cat in categories"
        :key="cat.name"
        class="db-row"
        :class="{ active: hoveredName === cat.name }"
        @mouseenter="hoveredName = cat.name"
        @mouseleave="hoveredName = null"
      >
        <span class="db-row-color" :style="{ background: cat.color }" />
        <span class="db-row-icon">{{ cat.icon }}</span>
        <span class="db-row-name">{{ cat.name }}</span>
        <span class="db-row-meta">{{ cat.count }}{{ t('common.unit.records') }}</span>
        <span class="db-row-size">{{ formatBytes(cat.sizeBytes) }}</span>
        <span class="db-row-pct">{{ cat.percentage }}%</span>
      </div>
    </div>

    <div class="db-footer">
      {{ globalStats.petCount }} {{ t('common.unit.pets') }} · {{ recordCount }} {{ t('common.unit.records') }}
    </div>
  </div>
</template>

<style scoped>
.db-panel {
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding: 14px;
  background: var(--color-bg-warm);
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow);
}

.db-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
}

.db-header-left {
  display: flex;
  align-items: center;
  gap: 5px;
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text-secondary);
}

.db-total {
  font-size: 13px;
  font-weight: 700;
  color: var(--color-primary);
  font-family: monospace;
}

.db-bar {
  display: flex;
  height: 10px;
  border-radius: var(--radius-full);
  background: var(--color-border);
  overflow: hidden;
  gap: 1px;
}

.db-bar-seg {
  min-width: 8px;
  transition: opacity 0.2s ease, filter 0.2s ease;
  border-radius: 2px;
}

.db-bar-seg.dimmed {
  opacity: 0.35;
  filter: saturate(0.5);
}

.db-list {
  display: flex;
  flex-direction: column;
  gap: 1px;
}

.db-row {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 5px 8px;
  border-radius: 8px;
  font-size: 12px;
  color: var(--color-text-secondary);
  transition: background 0.15s ease;
  cursor: default;
}

.db-row.active {
  background: var(--color-border);
}

.db-row-color {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  flex-shrink: 0;
}

.db-row-icon {
  font-size: 12px;
  width: 16px;
  text-align: center;
  flex-shrink: 0;
}

.db-row-name {
  flex: 1;
  font-weight: 500;
  color: var(--color-text);
}

.db-row-meta {
  font-size: 11px;
  color: var(--color-text-tertiary);
}

.db-row-size {
  font-size: 11px;
  font-weight: 600;
  font-family: monospace;
  color: var(--color-text);
  min-width: 48px;
  text-align: right;
}

.db-row-pct {
  font-size: 10px;
  font-family: monospace;
  color: var(--color-text-tertiary);
  min-width: 28px;
  text-align: right;
}

.db-footer {
  font-size: 10px;
  color: var(--color-text-tertiary);
  padding-top: 6px;
  border-top: 1px solid var(--color-border);
  text-align: center;
}
</style>
