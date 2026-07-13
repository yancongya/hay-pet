import client from './client'

export type BackupProvider = 'webdav' | 's3' | 'supabase'

export interface BackupRun {
  id: string
  status: 'pending' | 'running' | 'completed' | 'failed'
  file_size: number
  error_message?: string
  started_at: string
  completed_at?: string
  download_available: boolean
}

export interface BackupRemote {
  id: string
  name: string
  provider: BackupProvider
  config: Record<string, string>
  is_enabled: boolean
}

export interface RemotePayload {
  name: string
  provider: BackupProvider
  config: Record<string, string>
  is_enabled: boolean
}

export interface BackupSchedule {
  id: string
  name: string
  cron_expression: string
  retention_days: number
  remote_ids: string[]
  include_attachments: boolean
  encrypt: boolean
  is_enabled: boolean
}

export type SchedulePayload = Omit<BackupSchedule, 'id'> & { password?: string }

export const backupApi = {
  runs: (limit = 50) =>
    client.get<never, BackupRun[]>('/admin/backup/runs', { params: { limit } }),
  run: (payload: { password: string; remote_ids?: string[]; include_attachments?: boolean }) =>
    client.post('/admin/backup/run', { encrypt: true, ...payload }),
  remotes: () => client.get<never, BackupRemote[]>('/admin/backup/remotes'),
  createRemote: (payload: RemotePayload) => client.post('/admin/backup/remotes', payload),
  updateRemote: (id: string, payload: RemotePayload) =>
    client.patch(`/admin/backup/remotes/${id}`, payload),
  deleteRemote: (id: string) => client.delete(`/admin/backup/remotes/${id}`),
  testRemote: (id: string) => client.post(`/admin/backup/remotes/${id}/test`),
  schedules: () => client.get<never, BackupSchedule[]>('/admin/backup/schedules'),
  createSchedule: (payload: SchedulePayload) => client.post('/admin/backup/schedules', payload),
  updateSchedule: (id: string, payload: SchedulePayload) =>
    client.patch(`/admin/backup/schedules/${id}`, payload),
  deleteSchedule: (id: string) => client.delete(`/admin/backup/schedules/${id}`),
  retryUpload: (runId: string, remoteIds: string[]) =>
    client.post(`/admin/backup/runs/${runId}/retry-upload`, remoteIds),
  restore: (runId: string, password: string) =>
    client.post(`/admin/backup/runs/${runId}/restore`, { password }),
}
