<script setup lang="ts">
import { computed, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { useDatabaseStats, type StorageMeasurementStatus } from '@/composables/useDatabaseStats'
import { Database, RefreshCw } from 'lucide-vue-next'
import { formatBytes } from '@/utils/formatBytes'

const { t, te } = useI18n({
  useScope: 'local',
  fallbackWarn: false,
  missingWarn: false,
  messages: {
    'zh-CN': {
      storage: {
        unavailable: '暂不可用', measured: '已统计 {value}', unverifiedValue: '未确认 {value}', noPet: '未选择宠物',
        currentPet: '当前宠物', account: '账号服务端逻辑用量（含上传中）', structured: '全部结构化数据（逻辑 JSON）',
        accountStructured: '其中：账号配置/日志等',
        structuredHint: 'JSON 行数据的字节合计，不是数据库文件或分配块占用。',
        media: '全部媒体文件', files: '{count} 个文件', unassigned: '其中：未归属宠物媒体', pending: '待完成上传内容',
        totalHint: '总计 = 全部结构化数据 + 全部媒体文件 + 待完成上传内容。',
        browser: '浏览器源 localStorage 内容',
        browserHint: '本站点所有账号共享的 UTF-8 键值字节合计，非账号缓存或配额，也非浏览器磁盘占用。',
        scope: { pet: '当前宠物', account: '账号', browser: '浏览器本地存储' },
        warning: {
          unavailable: '统计暂不可用，请稍后刷新。',
          partial: '统计不完整，容量和数量仅包含已统计部分。',
          unverified: '服务端未提供完整测量状态，容量尚未确认。',
          limit: '已达到统计上限，部分数据未计入。',
          structured: '部分结构化数据无法读取或解析。',
          ownership: '部分媒体引用或归属无法确认，未计入统计。',
          changed: '统计期间文件发生变化，请刷新。',
          media: '部分媒体文件或目录无法安全读取，未计入统计。',
          pending: '部分上传中的内容无法核实。',
          unsupported: '当前服务端不支持安全文件扫描，媒体统计不完整。',
        },
        mediaCategory: '照片/视频/音频',
      },
    },
    en: {
      storage: {
        unavailable: 'Unavailable', measured: '{value} counted so far', unverifiedValue: '{value} unverified', noPet: 'No pet selected',
        currentPet: 'Current pet', account: 'Account server logical usage (including pending uploads)', structured: 'All structured data (logical JSON)',
        accountStructured: 'Of which: account configuration/logs',
        structuredHint: 'Bytes of JSON row data, not database file size or allocated blocks.',
        media: 'All media files', files: '{count} files', unassigned: 'Of which: media without a pet', pending: 'Pending upload content',
        totalHint: 'Total = all structured data + all media files + pending upload content.',
        browser: 'Browser-origin localStorage content',
        browserHint: 'UTF-8 key/value bytes shared by all accounts on this origin, not account cache, quota or browser disk usage.',
        scope: { pet: 'Current pet', account: 'Account', browser: 'Browser storage' },
        warning: {
          unavailable: 'Statistics are unavailable. Refresh to retry.',
          partial: 'Incomplete measurement; sizes and counts include only the measured portion.',
          unverified: 'The server did not provide a complete measurement status; byte totals are unverified.',
          limit: 'A measurement limit was reached; some data is not included.',
          structured: 'Some structured data could not be read or parsed.',
          ownership: 'Some media references or ownership could not be verified and were excluded.',
          changed: 'Files changed during measurement. Refresh to retry.',
          media: 'Some media files or directories could not be read safely and were excluded.',
          pending: 'Some pending upload content could not be verified.',
          unsupported: 'The server does not support safe file scanning; media statistics are incomplete.',
        },
        mediaCategory: 'Photos/Videos/Audio',
      },
    },
  },
})
const {
  categories, totalSizeBytes, recordCount, mediaFileCount, globalStats, loading,
  warnings, petMeasurementComplete, petMeasurementStatus, accountMeasurementStatus, hasPet, canRefresh, reload,
} = useDatabaseStats()

const hoveredName = ref<string | null>(null)
const categoryKeys: Record<string, string> = {
  weights: 'weightRecords', expenses: 'expenseRecords', events: 'eventRecords',
  profile: 'petProfile', reminders: 'reminders', pet_config: 'petConfig',
}

function categoryName(key: string) {
  return key === 'media' ? t('storage.mediaCategory') : t(`database.category.${categoryKeys[key] ?? 'otherData'}`)
}

function valueLabel(value: string | null, status: StorageMeasurementStatus) {
  if (value === null) return t('storage.unavailable')
  return status === 'complete' ? value : t(status === 'unverified' ? 'storage.unverifiedValue' : 'storage.measured', { value })
}

function sizeLabel(value: number | null, status: StorageMeasurementStatus) {
  return valueLabel(value === null ? null : formatBytes(value), status)
}

function countLabel(value: number | null, status: StorageMeasurementStatus) {
  return valueLabel(value === null ? null : String(value), status)
}

function fileCountLabel(value: number | null, status: StorageMeasurementStatus) {
  return valueLabel(value === null ? null : t('storage.files', { count: value }), status)
}

const warningKeys: Record<string, string> = {
  structured_row_limit: 'limit', reference_scan_limit: 'limit', file_scan_limit: 'limit',
  structured_read_failed: 'structured', invalid_structured_json: 'structured',
  unverified_media_ownership: 'ownership', invalid_media_reference: 'ownership',
  inventory_changed: 'changed', unsafe_or_unreadable_directory: 'media',
  directory_scan_failed: 'media', unsafe_or_unreadable_file: 'media',
  invalid_upload_session: 'pending', unknown_upload_session_entry: 'pending',
  secure_inventory_unsupported: 'unsupported',
}

const warningLabels = computed(() => [...new Set(warnings.value.map(warning => {
  const key = `storage.warning.${warningKeys[warning.code] ?? warning.code}`
  return `${t(`storage.scope.${warning.scope}`)}: ${t(te(key) ? key : 'storage.warning.partial')}`
}))])

</script>

<template>
  <div class="db-panel" :aria-busy="loading">
    <div class="db-header">
      <div class="db-header-left">
        <Database :size="14" />
        <span>{{ t('database.title') }}</span>
      </div>
      <button
        type="button" class="db-refresh" :title="t('common.refresh')" :aria-label="t('common.refresh')"
        :disabled="loading || !canRefresh" @click="reload"
      >
        <RefreshCw :size="14" />
      </button>
    </div>

    <div v-if="loading" class="db-note" role="status">{{ t('common.status.loading') }}</div>
    <div class="db-summary-row">
      <span>{{ t('storage.currentPet') }}</span>
      <span class="db-total">{{ hasPet ? sizeLabel(totalSizeBytes, petMeasurementStatus) : t('storage.noPet') }}</span>
    </div>

    <!-- 堆叠横条 -->
    <div v-if="petMeasurementComplete && categories.length" class="db-bar" aria-hidden="true">
      <div
        v-for="cat in categories"
        :key="cat.key"
        class="db-bar-seg"
        :class="{ dimmed: hoveredName && hoveredName !== cat.key }"
        :style="{ width: (cat.percentage ?? 0) + '%', background: cat.color }"
        @mouseenter="hoveredName = cat.key"
        @mouseleave="hoveredName = null"
      />
    </div>

    <!-- 分类明细 -->
    <div class="db-list">
      <div
        v-for="cat in categories"
        :key="cat.key"
        class="db-row"
        :class="{ active: hoveredName === cat.key }"
        :data-category="cat.key"
        @mouseenter="hoveredName = cat.key"
        @mouseleave="hoveredName = null"
      >
        <span class="db-row-color" :style="{ background: cat.color }" />
        <span class="db-row-icon">{{ cat.icon }}</span>
        <span class="db-row-name">{{ categoryName(cat.key) }}</span>
        <span class="db-row-meta">{{ countLabel(cat.count, petMeasurementStatus) }} {{ t('common.unit.records') }}</span>
        <span class="db-row-size">{{ sizeLabel(cat.sizeBytes, petMeasurementStatus) }}</span>
        <span class="db-row-pct">{{ cat.percentage === null ? '' : `${cat.percentage}%` }}</span>
      </div>
    </div>

    <div v-if="hasPet" class="db-note">
      {{ countLabel(recordCount, petMeasurementStatus) }} {{ t('common.unit.records') }} ·
      {{ fileCountLabel(mediaFileCount, petMeasurementStatus) }}
    </div>

    <div class="db-summary-row" data-stat="account-total">
      <span>{{ t('storage.account') }}</span>
      <span>{{ sizeLabel(globalStats.serverTotalBytes, accountMeasurementStatus) }}</span>
    </div>
    <div class="db-summary-row" :title="t('storage.structuredHint')">
      <span>{{ t('storage.structured') }}</span>
      <span>{{ sizeLabel(globalStats.structuredBytes, accountMeasurementStatus) }}</span>
    </div>
    <div class="db-summary-row" data-stat="account-structured">
      <span>{{ t('storage.accountStructured') }}</span>
      <span>{{ sizeLabel(globalStats.accountStructuredBytes, accountMeasurementStatus) }}</span>
    </div>
    <div class="db-summary-row">
      <span>{{ t('storage.media') }}</span>
      <span>{{ sizeLabel(globalStats.mediaBytes, accountMeasurementStatus) }} · {{ fileCountLabel(globalStats.mediaFileCount, accountMeasurementStatus) }}</span>
    </div>
    <div class="db-summary-row">
      <span>{{ t('storage.unassigned') }}</span>
      <span>{{ sizeLabel(globalStats.unassignedMediaBytes, accountMeasurementStatus) }}</span>
    </div>
    <div class="db-summary-row">
      <span>{{ t('storage.pending') }}</span>
      <span>{{ sizeLabel(globalStats.pendingUploadBytes, accountMeasurementStatus) }}</span>
    </div>
    <div class="db-note">{{ t('storage.totalHint') }}</div>
    <div class="db-summary-row" data-stat="browser-storage">
      <span>{{ t('storage.browser') }}</span>
      <span>{{ sizeLabel(globalStats.browserOriginLocalStorageBytes, 'complete') }}</span>
    </div>
    <div class="db-note">{{ t('storage.browserHint') }}</div>

    <ul v-if="warningLabels.length" class="db-warnings" role="status">
      <li v-for="warning in warningLabels" :key="warning">{{ warning }}</li>
    </ul>

    <div class="db-footer">
      {{ countLabel(globalStats.petCount, accountMeasurementStatus) }} {{ t('common.unit.pets') }} ·
      {{ countLabel(globalStats.recordCount, accountMeasurementStatus) }} {{ t('common.unit.records') }}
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

.db-refresh {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 28px;
  height: 28px;
  border: 1px solid var(--color-border);
  border-radius: 6px;
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  flex-shrink: 0;
}

.db-refresh:disabled { opacity: 0.5; cursor: default; }
.db-refresh:focus-visible { outline: 2px solid var(--color-primary); outline-offset: 2px; }

.db-summary-row {
  display: flex;
  justify-content: space-between;
  flex-wrap: wrap;
  gap: 4px 12px;
  font-size: 12px;
  color: var(--color-text-secondary);
  overflow-wrap: anywhere;
}

.db-note, .db-warnings {
  font-size: 11px;
  line-height: 1.5;
  color: var(--color-text-secondary);
  overflow-wrap: anywhere;
}

.db-warnings { margin: 0; padding-left: 16px; }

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
  flex-wrap: wrap;
  overflow-wrap: anywhere;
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
  min-width: 72px;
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
