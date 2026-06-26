<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { Clock, CheckCircle, XCircle, ChevronLeft, ChevronRight } from 'lucide-vue-next'

interface MCPCallLog {
  id: string
  pat_id: string | null
  pat_prefix: string | null
  pat_name: string | null
  tool_name: string
  args_summary: string | null
  status: 'ok' | 'error'
  error_message: string | null
  duration_ms: number | null
  client_ip: string | null
  called_at: string | null
}

const { t } = useI18n()
const props = defineProps<{
  calls: MCPCallLog[]
  total: number
  page: number
  pageSize: number
  loading?: boolean
}>()

const emit = defineEmits<{
  'update:page': [page: number]
}>()

const totalPages = computed(() => Math.ceil(props.total / props.pageSize))

function formatTime(dateStr: string | null): string {
  if (!dateStr) return '-'
  const d = new Date(dateStr)
  const now = new Date()
  const diff = now.getTime() - d.getTime()
  
  // Less than 1 minute
  if (diff < 60000) return t('common.time.justNow')
  // Less than 1 hour
  if (diff < 3600000) return t('common.time.minutesAgo', { n: Math.floor(diff / 60000) })
  // Less than 24 hours
  if (diff < 86400000) return t('common.time.hoursAgo', { n: Math.floor(diff / 3600000) })
  // Otherwise show date
  return d.toLocaleString()
}

function formatDuration(ms: number | null): string {
  if (ms === null) return '-'
  if (ms < 1000) return `${ms}ms`
  return `${(ms / 1000).toFixed(1)}s`
}

function prevPage() {
  if (props.page > 1) {
    emit('update:page', props.page - 1)
  }
}

function nextPage() {
  if (props.page < totalPages.value) {
    emit('update:page', props.page + 1)
  }
}
</script>

<template>
  <div class="call-history">
    <div v-if="loading" class="call-loading">
      <div class="call-skeleton" v-for="i in 5" :key="i" />
    </div>
    <div v-else-if="calls.length === 0" class="call-empty">
      <Clock :size="32" />
      <p>{{ t('developer.calls.empty') }}</p>
    </div>
    <div v-else class="call-table-wrapper">
      <table class="call-table">
        <thead>
          <tr>
            <th>{{ t('developer.calls.tool') }}</th>
            <th>{{ t('developer.calls.status') }}</th>
            <th>{{ t('developer.calls.duration') }}</th>
            <th>{{ t('developer.calls.pat') }}</th>
            <th>{{ t('developer.calls.time') }}</th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="call in calls" :key="call.id">
            <td class="tool-name">
              <code>{{ call.tool_name }}</code>
              <span v-if="call.args_summary" class="args-hint" :title="call.args_summary">
                {{ call.args_summary.slice(0, 30) }}{{ call.args_summary.length > 30 ? '...' : '' }}
              </span>
            </td>
            <td>
              <span class="status-badge" :class="call.status">
                <CheckCircle v-if="call.status === 'ok'" :size="12" />
                <XCircle v-else :size="12" />
                {{ call.status === 'ok' ? t('developer.calls.ok') : t('developer.calls.error') }}
              </span>
            </td>
            <td class="duration">
              <span :class="{ slow: (call.duration_ms ?? 0) > 1000 }">
                {{ formatDuration(call.duration_ms) }}
              </span>
            </td>
            <td class="pat-info">
              <span v-if="call.pat_name" class="pat-name">{{ call.pat_name }}</span>
              <span v-if="call.pat_prefix" class="pat-prefix">{{ call.pat_prefix }}</span>
              <span v-else class="pat-unknown">-</span>
            </td>
            <td class="call-time">
              {{ formatTime(call.called_at) }}
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    
    <!-- Pagination -->
    <div v-if="total > pageSize" class="pagination">
      <button class="page-btn" :disabled="page <= 1" @click="prevPage">
        <ChevronLeft :size="14" />
      </button>
      <span class="page-info">
        {{ t('common.pagination.page', { page, total: totalPages }) }}
      </span>
      <button class="page-btn" :disabled="page >= totalPages" @click="nextPage">
        <ChevronRight :size="14" />
      </button>
    </div>
  </div>
</template>

<style scoped>
.call-history {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.call-loading {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.call-skeleton {
  height: 48px;
  background: var(--color-bg);
  border-radius: var(--sketch-radius);
  animation: pulse 1.5s ease-in-out infinite;
}

@keyframes pulse {
  0%, 100% { opacity: 0.6; }
  50% { opacity: 1; }
}

.call-empty {
  text-align: center;
  padding: 32px;
  color: var(--color-text-tertiary);
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
}

.call-table-wrapper {
  overflow-x: auto;
}

.call-table {
  width: 100%;
  border-collapse: collapse;
  font-size: 13px;
}

.call-table th {
  text-align: left;
  padding: 10px 12px;
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
  border-bottom: 1px solid var(--color-border);
}

.call-table td {
  padding: 10px 12px;
  border-bottom: 1px solid var(--color-border);
  vertical-align: middle;
}

.call-table tr:last-child td {
  border-bottom: none;
}

.call-table tr:hover td {
  background: var(--color-bg);
}

.tool-name {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.tool-name code {
  font-family: monospace;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-primary);
}

.args-hint {
  font-size: 11px;
  color: var(--color-text-tertiary);
  max-width: 200px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.status-badge {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 2px 8px;
  border-radius: 4px;
  font-size: 11px;
  font-weight: 600;
}

.status-badge.ok {
  background: var(--color-success-bg, rgba(16, 185, 129, 0.1));
  color: var(--color-success);
}

.status-badge.error {
  background: var(--color-error-bg, rgba(239, 68, 68, 0.1));
  color: var(--color-error);
}

.duration {
  font-family: monospace;
  font-size: 12px;
  color: var(--color-text-secondary);
}

.duration .slow {
  color: var(--color-warning);
  font-weight: 600;
}

.pat-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.pat-name {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text);
}

.pat-prefix {
  font-size: 10px;
  font-family: monospace;
  color: var(--color-text-tertiary);
}

.pat-unknown {
  color: var(--color-text-tertiary);
}

.call-time {
  font-size: 12px;
  color: var(--color-text-secondary);
  white-space: nowrap;
}

/* Pagination */
.pagination {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 12px;
  padding-top: 8px;
}

.page-btn {
  width: 32px;
  height: 32px;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.page-btn:hover:not(:disabled) {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.page-btn:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

.page-info {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

@media (max-width: 576px) {
  .call-table {
    font-size: 12px;
  }
  
  .call-table th,
  .call-table td {
    padding: 8px 6px;
  }
  
  .args-hint {
    display: none;
  }
}
</style>
