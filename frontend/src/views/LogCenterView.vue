<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { History, RefreshCw } from 'lucide-vue-next'
import client from '@/api/client'
import SettingsPageLayout from '@/components/layout/SettingsPageLayout.vue'

type Category = 'all' | 'system' | 'sync' | 'ai_mcp'
interface LogEntry {
  id: string
  category: Exclude<Category, 'all'>
  title: string
  detail: string
  status?: string
  timestamp: string
}

const loading = ref(false)
const error = ref('')
const selected = ref<Category>('all')
const entries = ref<LogEntry[]>([])
const counts = ref({ system: 0, sync: 0, ai_mcp: 0 })
const tabs: Array<{ value: Category; label: string }> = [
  { value: 'all', label: '全部' },
  { value: 'system', label: '系统审计' },
  { value: 'sync', label: '同步' },
  { value: 'ai_mcp', label: 'AI/MCP' },
]
const visibleEntries = computed(() => selected.value === 'all'
  ? entries.value
  : entries.value.filter(item => item.category === selected.value))

async function loadLogs() {
  loading.value = true
  error.value = ''
  try {
    const response = await client.get('/logs?limit=200') as any
    entries.value = response.items || []
    counts.value = response.counts || counts.value
  } catch (err: any) {
    error.value = err.response?.data?.detail || err.message || '日志加载失败'
  } finally {
    loading.value = false
  }
}

onMounted(loadLogs)
</script>

<template>
  <SettingsPageLayout title="日志中心" description="系统审计、同步和 AI/MCP 调用使用同一账号日志契约" :icon="History">
    <template #actions>
      <button class="log-button" :disabled="loading" @click="loadLogs">
        <RefreshCw :size="16" /> 刷新
      </button>
    </template>
    <div class="log-summary">
      <span>系统 {{ counts.system }}</span>
      <span>同步 {{ counts.sync }}</span>
      <span>AI/MCP {{ counts.ai_mcp }}</span>
    </div>
    <div class="log-tabs">
      <button v-for="tab in tabs" :key="tab.value" :class="{ active: selected === tab.value }" @click="selected = tab.value">
        {{ tab.label }}
      </button>
    </div>
    <p v-if="error" class="log-error">{{ error }}</p>
    <div v-if="loading" class="log-empty">正在读取日志...</div>
    <div v-else-if="!visibleEntries.length" class="log-empty">暂无此类日志</div>
    <div v-else class="log-list">
      <article v-for="item in visibleEntries" :key="item.id" class="log-row">
        <div>
          <strong>{{ item.title }}</strong>
          <p>{{ item.detail }}</p>
        </div>
        <div class="log-meta">
          <span>{{ item.status || 'info' }}</span>
          <time>{{ new Date(item.timestamp).toLocaleString('zh-CN') }}</time>
        </div>
      </article>
    </div>
  </SettingsPageLayout>
</template>

<style scoped>
.log-button,.log-tabs button{display:inline-flex;align-items:center;gap:6px;border:1px solid var(--color-border);background:var(--color-bg-elevated);color:var(--color-text);padding:8px 12px;border-radius:6px;cursor:pointer}.log-summary{display:flex;gap:12px;flex-wrap:wrap;margin-bottom:12px}.log-summary span{padding:8px 12px;border:1px solid var(--color-border);border-radius:6px;background:var(--color-bg-elevated)}.log-tabs{display:flex;gap:8px;overflow:auto;margin-bottom:12px}.log-tabs button.active{background:var(--color-primary);color:#fff;border-color:var(--color-primary)}.log-list{display:grid;gap:8px}.log-row{display:flex;justify-content:space-between;gap:16px;padding:14px;border:1px solid var(--color-border);border-radius:6px;background:var(--color-bg-elevated)}.log-row p{margin:4px 0 0;color:var(--color-text-secondary)}.log-meta{display:grid;justify-items:end;gap:4px;white-space:nowrap;color:var(--color-text-secondary);font-size:12px}.log-empty,.log-error{padding:24px;text-align:center;color:var(--color-text-secondary)}.log-error{color:var(--color-danger)}
</style>
