/**
 * 设备 API 客户端
 */

import client from './client'

export interface Device {
  id: string
  name: string
  platform: string
  app_version: string
  os_version: string
  device_model: string
  last_ip?: string
  last_seen_at?: string
  revoked_at?: string
  created_at: string
}

export interface DeviceListResponse {
  items: Device[]
  total: number
  online_count: number
}

export const devicesApi = {
  /**
   * 获取设备列表
   */
  list(params?: { view?: string; active_within_days?: number }): Promise<DeviceListResponse> {
    return client.get('/devices', { params })
  },

  /**
   * 获取在线设备
   */
  getOnline(): Promise<{ items: Device[]; count: number }> {
    return client.get('/devices/online')
  },

  /**
   * 撤销设备
   */
  revoke(deviceId: string): Promise<{ status: string; device_id: string }> {
    return client.post(`/devices/${deviceId}/revoke`)
  },
}
