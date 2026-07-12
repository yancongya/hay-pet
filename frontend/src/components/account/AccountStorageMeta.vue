<script setup lang="ts">
import { formatBytes } from '@/utils/formatBytes'

export interface AccountStorageMetaData {
  pet_count: number
  record_count: number
  media_bytes: number
  total_bytes: number
  latest_sync_at: string | null
}

defineProps<{ storage: AccountStorageMetaData }>()

function formatSyncTime(value: string | null) {
  return value ? new Date(value).toLocaleString('zh-CN') : '尚未同步'
}
</script>

<template>
  <div class="account-storage-meta">
    <span>{{ storage.pet_count }} 个宠物</span>
    <span>{{ storage.record_count }} 条记录</span>
    <span>媒体 {{ formatBytes(storage.media_bytes) }}</span>
    <span>总占用 {{ formatBytes(storage.total_bytes) }}</span>
    <span>最近同步 {{ formatSyncTime(storage.latest_sync_at) }}</span>
  </div>
</template>

<style scoped>
.account-storage-meta {
  display: flex;
  flex-wrap: wrap;
  gap: 2px 10px;
  color: var(--color-text-tertiary);
  font-size: 12px;
  line-height: 1.5;
}
</style>
