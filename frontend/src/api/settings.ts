import client from './client'

export const SETTINGS_DEFAULTS = {
  weight_unit: 'g', date_format: 'YYYY-MM-DD', theme: 'system', language: 'zh-CN',
  show_system_logs: true,
  'media.max_avatar_size': 5, 'media.max_cover_size': 5,
  'media.max_record_photo_size': 5, 'media.max_album_size': 10,
  'media.max_video_size': 50, 'media.allow_video': true,
} as const

export type SettingsLeaf = keyof typeof SETTINGS_DEFAULTS
export type SettingsValue = string | number | boolean
export type SettingsValues = Record<SettingsLeaf, SettingsValue>
export interface FieldVersion { revision: number; updated_at: string }
export type FieldVersions = Partial<Record<SettingsLeaf, FieldVersion>>
export interface SettingsSnapshot { values: SettingsValues; field_versions: FieldVersions }
export interface SettingsSession { backend: string; userId: string; token: string }
export interface SettingsChange {
  entity_type: 'settings'
  entity_id: SettingsLeaf
  action: 'update'
  data: { protocol_version: 2; settings: Record<string, unknown> }
  updated_at: string
}

export const SETTINGS_LEAVES = Object.keys(SETTINGS_DEFAULTS) as SettingsLeaf[]
const enums: Partial<Record<SettingsLeaf, readonly string[]>> = {
  weight_unit: ['g', 'kg', 'lb'], date_format: ['YYYY-MM-DD', 'DD/MM/YYYY', 'MM/DD/YYYY'],
  theme: ['light', 'dark', 'system'], language: ['zh-CN', 'en'],
}

export function settingsBackend(): string {
  return new URL(client.defaults.baseURL || '/api/v1', window.location.origin).href.replace(/\/+$/, '')
}

export function isSettingsLeaf(field: string): field is SettingsLeaf {
  return Object.hasOwn(SETTINGS_DEFAULTS, field)
}

export function settingValue(field: SettingsLeaf, value: unknown): SettingsValue {
  if (value === null) return SETTINGS_DEFAULTS[field]
  const options = enums[field]
  const valid = options ? typeof value === 'string' && options.includes(value)
    : typeof SETTINGS_DEFAULTS[field] === 'boolean' ? typeof value === 'boolean'
    : typeof value === 'number' && Number.isInteger(value) && value >= 1 &&
      value <= (field === 'media.max_video_size' ? 100 : 10)
  if (!valid) throw new Error(`Invalid settings value: ${field}`)
  return value as SettingsValue
}

/** Parse the fraction separately: Date.parse alone truncates server microseconds. */
export function utcMicros(value: string): bigint {
  const match = /^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(?:\.(\d{1,6}))?(?:Z|\+00:00)$/.exec(value)
  if (!match) throw new Error('Invalid settings UTC timestamp')
  const seconds = Date.parse(`${match[1]}Z`)
  if (!Number.isFinite(seconds) || new Date(seconds).toISOString().slice(0, 19) !== match[1]) {
    throw new Error('Invalid settings UTC timestamp')
  }
  return BigInt(seconds) * 1000n + BigInt((match[2] || '').padEnd(6, '0'))
}

export function nextSettingsTimestamp(known: string[]): string {
  let micros = BigInt(Date.now()) * 1000n
  for (const timestamp of known) {
    const next = utcMicros(timestamp) + 1n
    if (next > micros) micros = next
  }
  const seconds = new Date(Number(micros / 1000000n) * 1000).toISOString().slice(0, 19)
  return `${seconds}.${(micros % 1000000n).toString().padStart(6, '0')}Z`
}

export function settingsChange(field: SettingsLeaf, value: unknown, updatedAt: string): SettingsChange {
  if (!isSettingsLeaf(field)) throw new Error('Unknown settings field')
  settingValue(field, value)
  utcMicros(updatedAt)
  const settings = field.startsWith('media.')
    ? { media: { [field.slice(6)]: value } } : { [field]: value }
  return { entity_type: 'settings', entity_id: field, action: 'update',
    data: { protocol_version: 2, settings }, updated_at: updatedAt }
}

export function changeValue(change: SettingsChange): SettingsValue {
  const field = change.entity_id
  const values = change.data.settings
  return settingValue(field, field.startsWith('media.')
    ? (values.media as Record<string, unknown>)?.[field.slice(6)] : values[field])
}

export function parseFieldVersion(value: unknown): FieldVersion {
  const version = value as FieldVersion | null
  if (!version || !Number.isSafeInteger(version.revision) || version.revision <= 0 ||
    typeof version.updated_at !== 'string') throw new Error('Missing settings revision metadata')
  utcMicros(version.updated_at)
  return { revision: version.revision, updated_at: version.updated_at }
}

export function parseSettingsSnapshot(data: unknown): SettingsSnapshot {
  const snapshot = data as { protocol_version?: unknown; settings?: Record<string, unknown>; field_versions?: Record<string, unknown> } | null
  if (snapshot?.protocol_version !== 2 || !snapshot.settings || !snapshot.field_versions ||
      typeof snapshot.settings !== 'object' || typeof snapshot.field_versions !== 'object' ||
      Array.isArray(snapshot.settings) || Array.isArray(snapshot.field_versions)) {
    throw new Error('Settings protocol v2 is required')
  }
  const values = {} as SettingsValues
  const versions: FieldVersions = {}
  for (const field of SETTINGS_LEAVES) {
    const value = field.startsWith('media.')
      ? (snapshot.settings.media as Record<string, unknown>)?.[field.slice(6)] : snapshot.settings[field]
    if (value === null) throw new Error(`Missing effective settings value: ${field}`)
    values[field] = settingValue(field, value)
    if (Object.hasOwn(snapshot.field_versions, field)) versions[field] = parseFieldVersion(snapshot.field_versions[field])
  }
  return { values, field_versions: versions }
}

export class SettingsRejectedError extends Error {}

export function parseSettingsReceipt(data: unknown, change: SettingsChange): FieldVersion {
  const results = (data as { results?: Array<Record<string, unknown>> } | null)?.results
  const result = Array.isArray(results) && results.length === 1 ? results[0] : undefined
  if (!result || result.entity_type !== 'settings' || result.entity_id !== change.entity_id) {
    throw new Error('Settings receipt does not match the pending field')
  }
  if (result.status === 'rejected') throw new SettingsRejectedError(String(result.reason || 'Settings rejected'))
  if (!['accepted', 'skipped'].includes(String(result.status)) || !Array.isArray(result.settings_fields) ||
      result.settings_fields.length !== 1 || result.settings_fields[0] !== change.entity_id) {
    throw new Error('Settings receipt is missing field metadata; request retained')
  }
  return parseFieldVersion({ revision: result.settings_revision, updated_at: result.effective_updated_at })
}

function requestConfig(session: SettingsSession) {
  return { baseURL: session.backend, _sessionBound: true, _sessionToken: session.token } as Parameters<typeof client.get>[1]
}

export const settingsApi = {
  async get(session: SettingsSession): Promise<SettingsSnapshot> {
    const data = await client.get('/settings', { ...requestConfig(session), headers: { 'Cache-Control': 'no-cache' } })
    return parseSettingsSnapshot(data)
  },
  async push(session: SettingsSession, change: SettingsChange): Promise<FieldVersion> {
    const data = await client.post('/sync/push', { changes: [change] }, requestConfig(session))
    return parseSettingsReceipt(data, change)
  },
}
