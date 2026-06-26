<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { Settings, Key, Clock, Plus, RefreshCw, AlertCircle, ArrowLeft } from 'lucide-vue-next'
import { message, Modal } from 'ant-design-vue'
import { useAuthStore } from '@/stores/auth'
import client from '@/api/client'
import { isDemoMode } from '@/api/client'
import PatList from '@/components/developer/PatList.vue'
import PatCreateDialog from '@/components/developer/PatCreateDialog.vue'
import CallHistoryTable from '@/components/developer/CallHistoryTable.vue'

const { t } = useI18n()
const router = useRouter()
const authStore = useAuthStore()
const isDemo = computed(() => isDemoMode())

interface PAT {
  id: string
  name: string
  prefix: string
  scopes: string[]
  expires_at: string | null
  last_used_at: string | null
  created_at: string
}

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

// PAT state
const pats = ref<PAT[]>([])
const patLoading = ref(false)
const showCreateDialog = ref(false)
const createDialogRef = ref<InstanceType<typeof PatCreateDialog> | null>(null)

// Call history state
const calls = ref<MCPCallLog[]>([])
const callsTotal = ref(0)
const callsPage = ref(1)
const callsPageSize = ref(20)
const callsLoading = ref(false)

// Stats
const stats = ref({
  total: 0,
  by_status: {} as Record<string, number>,
  by_tool: {} as Record<string, number>,
  recent_24h: 0,
  avg_duration_ms: 0,
})

// Load PATs
async function loadPATs() {
  if (isDemo.value) return
  
  patLoading.value = true
  try {
    const data = await client.get('/pats')
    pats.value = data as PAT[]
  } catch (error: any) {
    if (error.message !== 'DEMO_MODE_SKIP') {
      message.error(t('developer.pat.loadError'))
    }
  } finally {
    patLoading.value = false
  }
}

// Create PAT
async function handleCreatePAT(formData: { name: string; scopes: string[]; expires_in_days: number | null }) {
  if (isDemo.value) {
    message.warning(t('developer.pat.needLogin'))
    return
  }
  
  try {
    const data = await client.post('/pats', formData) as any
    
    // Show the token to the user
    if (createDialogRef.value) {
      createDialogRef.value.setCreatedToken(data.token)
    }
    
    // Refresh the list
    await loadPATs()
    message.success(t('developer.pat.created'))
  } catch (error: any) {
    if (error.message !== 'DEMO_MODE_SKIP') {
      message.error(t('developer.pat.createError'))
    }
  }
}

// Revoke PAT
async function handleRevokePAT(patId: string) {
  Modal.confirm({
    title: t('developer.pat.revokeConfirmTitle'),
    content: t('developer.pat.revokeConfirmContent'),
    okText: t('common.confirm'),
    cancelText: t('common.cancel'),
    okType: 'danger',
    async onOk() {
      try {
        await client.delete(`/pats/${patId}`)
        await loadPATs()
        message.success(t('developer.pat.revoked'))
      } catch (error: any) {
        message.error(t('developer.pat.revokeError'))
      }
    },
  })
}

// Load call history
async function loadCalls() {
  if (isDemo.value) return
  
  callsLoading.value = true
  try {
    const data = await client.get('/mcp-calls', {
      params: {
        page: callsPage.value,
        page_size: callsPageSize.value,
      },
    }) as any
    calls.value = data.items
    callsTotal.value = data.total
  } catch (error: any) {
    if (error.message !== 'DEMO_MODE_SKIP') {
      message.error(t('developer.calls.loadError'))
    }
  } finally {
    callsLoading.value = false
  }
}

// Load stats
async function loadStats() {
  if (isDemo.value) return
  
  try {
    const data = await client.get('/mcp-calls/stats') as any
    stats.value = data
  } catch (error: any) {
    // Stats are optional, don't show error
  }
}

// Refresh all
async function refreshAll() {
  await Promise.all([loadPATs(), loadCalls(), loadStats()])
}

// Handle page change
function handlePageChange(page: number) {
  callsPage.value = page
  loadCalls()
}

onMounted(() => {
  refreshAll()
})
</script>

<template>
  <div class="developer-settings">
    <!-- Back button -->
    <div class="page-nav">
      <button class="back-btn" @click="router.push('/settings')">
        <ArrowLeft :size="18" /> {{ t('nav.settings') }}
      </button>
    </div>

    <!-- Header -->
    <div class="page-header">
      <div class="header-info">
        <div class="header-badge">
          <Settings :size="14" />
          <span>{{ t('developer.title') }}</span>
        </div>
        <h1 class="header-title">{{ t('developer.title') }}</h1>
        <p class="header-desc">{{ t('developer.description') }}</p>
      </div>
      <button v-if="!isDemo" class="btn-refresh" @click="refreshAll">
        <RefreshCw :size="14" />
        {{ t('common.refresh') }}
      </button>
    </div>

    <!-- Demo Mode Warning -->
    <div v-if="isDemo" class="demo-warning">
      <AlertCircle :size="20" />
      <div class="demo-warning-content">
        <h4>{{ t('developer.demoWarning.title') }}</h4>
        <p>{{ t('developer.demoWarning.desc') }}</p>
      </div>
    </div>

    <!-- Stats Cards -->
    <div class="stats-row">
      <div class="stat-card">
        <div class="stat-icon pat-icon">
          <Key :size="16" />
        </div>
        <div class="stat-info">
          <span class="stat-value">{{ pats.length }}</span>
          <span class="stat-label">{{ t('developer.stats.activeTokens') }}</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon call-icon">
          <Clock :size="16" />
        </div>
        <div class="stat-info">
          <span class="stat-value">{{ stats.total }}</span>
          <span class="stat-label">{{ t('developer.stats.totalCalls') }}</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon recent-icon">
          <Clock :size="16" />
        </div>
        <div class="stat-info">
          <span class="stat-value">{{ stats.recent_24h }}</span>
          <span class="stat-label">{{ t('developer.stats.recent24h') }}</span>
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon duration-icon">
          <Clock :size="16" />
        </div>
        <div class="stat-info">
          <span class="stat-value">{{ stats.avg_duration_ms }}ms</span>
          <span class="stat-label">{{ t('developer.stats.avgDuration') }}</span>
        </div>
      </div>
    </div>

    <!-- PAT Section -->
    <div class="section">
      <div class="section-header">
        <h2 class="section-title">
          <Key :size="16" />
          {{ t('developer.pat.title') }}
        </h2>
        <button class="btn-create" @click="showCreateDialog = true">
          <Plus :size="14" />
          {{ t('developer.pat.create') }}
        </button>
      </div>
      <p class="section-desc">{{ t('developer.pat.description') }}</p>
      <PatList :pats="pats" :loading="patLoading" @revoke="handleRevokePAT" />
    </div>

    <!-- Call History Section -->
    <div class="section">
      <div class="section-header">
        <h2 class="section-title">
          <Clock :size="16" />
          {{ t('developer.calls.title') }}
        </h2>
      </div>
      <p class="section-desc">{{ t('developer.calls.description') }}</p>
      <CallHistoryTable
        :calls="calls"
        :total="callsTotal"
        :page="callsPage"
        :page-size="callsPageSize"
        :loading="callsLoading"
        @update:page="handlePageChange"
      />
    </div>

    <!-- Create PAT Dialog -->
    <PatCreateDialog
      ref="createDialogRef"
      v-model:visible="showCreateDialog"
      @create="handleCreatePAT"
    />
  </div>
</template>

<style scoped>
.developer-settings {
  display: flex;
  flex-direction: column;
  gap: 24px;
  padding: 20px;
  max-width: 960px;
  margin: 0 auto;
}

/* Back button */
.page-nav { margin-bottom: -8px; }
.back-btn {
  display: inline-flex; align-items: center; gap: 6px;
  padding: 6px 12px; border: none; background: transparent;
  cursor: pointer; color: var(--color-text-secondary);
  font-size: 14px; font-family: var(--font-handwrite);
  border-radius: var(--sketch-radius-sm); min-height: auto;
  transition: all 0.2s;
}
.back-btn:hover { color: var(--color-primary); background: var(--color-primary-bg); }

/* Page Header */
.page-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
}

.header-info {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.header-badge {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-primary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.header-title {
  font-size: 28px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  margin: 0;
  line-height: 1.2;
}

.header-desc {
  font-size: 14px;
  color: var(--color-text-secondary);
  margin: 0;
}

.btn-refresh {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 14px;
  border: 1.5px solid var(--color-border);
  border-radius: 10px;
  background: transparent;
  color: var(--color-text-secondary);
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-refresh:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

/* Demo Warning */
.demo-warning {
  display: flex;
  align-items: flex-start;
  gap: 12px;
  padding: 16px;
  background: rgba(245, 158, 11, 0.1);
  border: 1.5px solid var(--color-warning);
  border-radius: var(--sketch-radius);
  color: var(--color-warning);
}

.demo-warning h4 {
  font-size: 14px;
  font-weight: 700;
  margin: 0 0 4px 0;
}

.demo-warning p {
  font-size: 13px;
  margin: 0;
  color: var(--color-text-secondary);
}

/* Stats Row */
.stats-row {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 12px;
}

.stat-card {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px;
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
  transition: all var(--duration-fast) var(--ease-bounce);
}

.stat-card:hover {
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow);
  border-color: var(--color-primary);
}

.stat-icon {
  width: 36px;
  height: 36px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 10px;
  flex-shrink: 0;
}

.stat-icon.pat-icon {
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.stat-icon.call-icon {
  background: rgba(59, 130, 246, 0.1);
  color: #3b82f6;
}

.stat-icon.recent-icon {
  background: rgba(16, 185, 129, 0.1);
  color: #10b981;
}

.stat-icon.duration-icon {
  background: rgba(245, 158, 11, 0.1);
  color: #f59e0b;
}

.stat-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.stat-value {
  font-size: 20px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.stat-label {
  font-size: 11px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

/* Section */
.section {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.section-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}

.section-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 16px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  margin: 0;
}

.section-desc {
  font-size: 13px;
  color: var(--color-text-tertiary);
  margin: 0;
}

.btn-create {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 14px;
  background: var(--color-primary);
  color: white;
  border: none;
  border-radius: 10px;
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-create:hover {
  opacity: 0.9;
}

/* Responsive */
@media (max-width: 768px) {
  .developer-settings {
    padding: 16px;
    gap: 16px;
  }
  
  .page-header {
    flex-direction: column;
  }
  
  .header-title {
    font-size: 22px;
  }
  
  .stats-row {
    grid-template-columns: repeat(2, 1fr);
  }
  
  .stat-card {
    padding: 10px;
  }
  
  .stat-value {
    font-size: 16px;
  }
}

@media (max-width: 576px) {
  .stats-row {
    grid-template-columns: 1fr 1fr;
    gap: 8px;
  }
  
  .stat-icon {
    width: 28px;
    height: 28px;
  }
  
  .section-header {
    flex-direction: column;
    align-items: flex-start;
  }
}
</style>
