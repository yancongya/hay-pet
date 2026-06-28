/**
 * 同步 API 客户端
 * 对齐 BeeCount: 设备间数据同步
 */

import client from './client'

export interface SyncChange {
  change_id: number
  entity_type: string
  entity_id: string
  action: 'create' | 'update' | 'delete'
  data?: any
  device_id?: string
  updated_at: string
  created_at: string
}

export interface SyncPushRequest {
  changes: Array<{
    entity_type: string
    entity_id: string
    action: string
    data?: any
    device_id?: string
    updated_at: string
  }>
}

export interface SyncPushResult {
  entity_type: string
  entity_id: string
  status: 'accepted' | 'rejected' | 'skipped'
  reason?: string
}

export interface SyncPullResponse {
  changes: SyncChange[]
  cursor: number
  has_more: boolean
}

export const syncApi = {
  /**
   * 推送本地变更到服务器
   */
  push(data: SyncPushRequest): Promise<{ results: SyncPushResult[] }> {
    return client.post('/sync/push', data)
  },

  /**
   * 从服务器拉取变更
   */
  pull(cursor?: number, limit?: number): Promise<SyncPullResponse> {
    const params = new URLSearchParams()
    if (cursor !== undefined) params.append('cursor', cursor.toString())
    if (limit !== undefined) params.append('limit', limit.toString())
    return client.get(`/sync/pull?${params.toString()}`)
  },
}
