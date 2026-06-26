<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { Key, Shield, Clock, Trash2, Copy, CheckCircle } from 'lucide-vue-next'
import { message } from 'ant-design-vue'

interface PAT {
  id: string
  name: string
  prefix: string
  scopes: string[]
  expires_at: string | null
  last_used_at: string | null
  created_at: string
}

const { t } = useI18n()
const props = defineProps<{
  pats: PAT[]
  loading?: boolean
}>()

const emit = defineEmits<{
  revoke: [patId: string]
}>()

const scopeLabels: Record<string, string> = {
  'mcp:read': 'MCP 读取',
  'mcp:write': 'MCP 写入',
}

function isExpired(pat: PAT): boolean {
  if (!pat.expires_at) return false
  return new Date(pat.expires_at) < new Date()
}

function isExpiringSoon(pat: PAT): boolean {
  if (!pat.expires_at) return false
  const daysLeft = (new Date(pat.expires_at).getTime() - Date.now()) / (1000 * 60 * 60 * 24)
  return daysLeft <= 7 && daysLeft > 0
}

function formatDate(dateStr: string | null): string {
  if (!dateStr) return '-'
  return new Date(dateStr).toLocaleString()
}

function copyPrefix(prefix: string) {
  navigator.clipboard.writeText(prefix)
  message.success(t('developer.pat.copied'))
}
</script>

<template>
  <div class="pat-list">
    <div v-if="loading" class="pat-loading">
      <div class="pat-skeleton" v-for="i in 3" :key="i" />
    </div>
    <div v-else-if="pats.length === 0" class="pat-empty">
      <Key :size="32" />
      <p>{{ t('developer.pat.empty') }}</p>
    </div>
    <div v-else class="pat-items">
      <div
        v-for="pat in pats"
        :key="pat.id"
        class="pat-item"
        :class="{ expired: isExpired(pat), 'expiring-soon': isExpiringSoon(pat) }"
      >
        <div class="pat-icon">
          <Key :size="16" />
        </div>
        <div class="pat-info">
          <div class="pat-header">
            <span class="pat-name">{{ pat.name }}</span>
            <span class="pat-prefix" @click="copyPrefix(pat.prefix)">
              {{ pat.prefix }}
              <Copy :size="12" />
            </span>
          </div>
          <div class="pat-meta">
            <div class="pat-scopes">
              <span v-for="scope in pat.scopes" :key="scope" class="scope-badge">
                <Shield :size="10" />
                {{ scopeLabels[scope] || scope }}
              </span>
            </div>
            <div class="pat-dates">
              <span v-if="pat.last_used_at" class="pat-date">
                <Clock :size="10" />
                {{ t('developer.pat.lastUsed') }}: {{ formatDate(pat.last_used_at) }}
              </span>
              <span v-if="pat.expires_at" class="pat-date" :class="{ expired: isExpired(pat) }">
                {{ isExpired(pat) ? t('developer.pat.expired') : t('developer.pat.expires') }}: {{ formatDate(pat.expires_at) }}
              </span>
            </div>
          </div>
        </div>
        <button
          class="pat-revoke"
          :title="t('developer.pat.revoke')"
          @click="emit('revoke', pat.id)"
        >
          <Trash2 :size="14" />
        </button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.pat-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.pat-loading {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.pat-skeleton {
  height: 80px;
  background: var(--color-bg);
  border-radius: var(--sketch-radius);
  animation: pulse 1.5s ease-in-out infinite;
}

@keyframes pulse {
  0%, 100% { opacity: 0.6; }
  50% { opacity: 1; }
}

.pat-empty {
  text-align: center;
  padding: 32px;
  color: var(--color-text-tertiary);
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
}

.pat-items {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.pat-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px;
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
  transition: all var(--duration-fast) var(--ease-bounce);
}

.pat-item:hover {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
  border-color: var(--color-primary);
}

.pat-item.expired {
  opacity: 0.6;
  border-color: var(--color-error);
}

.pat-item.expiring-soon {
  border-color: var(--color-warning);
}

.pat-icon {
  width: 36px;
  height: 36px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-primary-bg);
  border-radius: 10px;
  color: var(--color-primary);
  flex-shrink: 0;
}

.pat-info {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.pat-header {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.pat-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.pat-prefix {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 11px;
  font-family: monospace;
  color: var(--color-text-secondary);
  background: var(--color-bg);
  padding: 2px 6px;
  border-radius: 4px;
  cursor: pointer;
  transition: all var(--duration-fast);
}

.pat-prefix:hover {
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.pat-meta {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.pat-scopes {
  display: flex;
  gap: 4px;
  flex-wrap: wrap;
}

.scope-badge {
  display: inline-flex;
  align-items: center;
  gap: 3px;
  font-size: 10px;
  font-weight: 600;
  color: var(--color-primary);
  background: var(--color-primary-bg);
  padding: 2px 6px;
  border-radius: 4px;
}

.pat-dates {
  display: flex;
  gap: 12px;
  flex-wrap: wrap;
}

.pat-date {
  display: inline-flex;
  align-items: center;
  gap: 3px;
  font-size: 11px;
  color: var(--color-text-tertiary);
}

.pat-date.expired {
  color: var(--color-error);
  font-weight: 600;
}

.pat-revoke {
  width: 32px;
  height: 32px;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  background: transparent;
  color: var(--color-text-tertiary);
  cursor: pointer;
  transition: all var(--duration-fast);
  flex-shrink: 0;
}

.pat-revoke:hover {
  border-color: var(--color-error);
  color: var(--color-error);
  background: var(--color-error-bg);
}

@media (max-width: 576px) {
  .pat-item {
    flex-wrap: wrap;
  }
  .pat-icon {
    width: 28px;
    height: 28px;
  }
  .pat-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 4px;
  }
  .pat-dates {
    flex-direction: column;
    gap: 2px;
  }
}
</style>
