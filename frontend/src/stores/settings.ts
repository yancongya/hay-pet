import { defineStore } from 'pinia'
import { computed, onScopeDispose, ref, shallowRef, watch } from 'vue'
import { useAuthStore } from './auth'
import zh from '@/locales/zh-CN'
import en from '@/locales/en'
import {
  SETTINGS_DEFAULTS, SETTINGS_LEAVES, SettingsRejectedError, changeValue, isSettingsLeaf,
  nextSettingsTimestamp, parseFieldVersion, settingValue, settingsApi, settingsBackend, settingsChange, utcMicros,
  type FieldVersion, type FieldVersions, type SettingsChange, type SettingsLeaf,
  type SettingsSession, type SettingsValue, type SettingsValues,
} from '@/api/settings'

export type WeightUnit = 'kg' | 'g' | 'lb'
export type ThemeMode = 'light' | 'dark' | 'system'
export type Language = 'zh-CN' | 'en'
export type DetailTab = 'all' | 'weight' | 'expense' | 'event'
export interface MediaSettings {
  maxAvatarSize: number
  maxCoverSize: number
  maxRecordPhotoSize: number
  maxAlbumSize: number
  maxVideoSize: number
  allowVideo: boolean
  allowedFormats: string[]
}

const mediaFields = {
  maxAvatarSize: 'media.max_avatar_size', maxCoverSize: 'media.max_cover_size',
  maxRecordPhotoSize: 'media.max_record_photo_size', maxAlbumSize: 'media.max_album_size',
  maxVideoSize: 'media.max_video_size', allowVideo: 'media.allow_video',
} as const
const allowedFormats = ['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'video/mp4', 'video/webm']
interface PendingSetting {
  request: SettingsChange
  error?: string
  rejected?: boolean
}
interface SettingsDocument {
  protocol_version: 2
  scope: string
  values: SettingsValues
  field_versions: FieldVersions
  pending: PendingSetting[]
}

export function settingsStorageKey(backend: string, userId: string): string {
  return `haypet.settings.v2:${encodeURIComponent(backend)}:${encodeURIComponent(userId)}`
}
function emptyDocument(scope: string): SettingsDocument {
  return { protocol_version: 2, scope, values: { ...SETTINGS_DEFAULTS }, field_versions: {}, pending: [] }
}
function errorText(cause: unknown): string {
  const detail = (cause as { response?: { data?: { detail?: unknown } } })?.response?.data?.detail
  return typeof detail === 'string' ? detail : cause instanceof Error ? cause.message : 'Settings synchronization failed'
}

export const useSettingsStore = defineStore('settings', () => {
  const auth = useAuthStore()
  const state = shallowRef<SettingsDocument>(emptyDocument('local'))
  const loadError = ref<string | null>(null)
  const loading = ref(false)
  const saving = ref(false)
  const error = computed(() => {
    const detail = loadError.value || state.value.pending.find(item => item.error)?.error
    if (!detail) return null
    const code = /older_than_existing|version_conflict/.test(detail) ? 'conflict'
      : /cache|storage|JSON|quota/i.test(detail) ? 'cache'
      : /account|session|verif/i.test(detail) ? 'account'
      : /receipt|revision|protocol|timestamp|effective|history/i.test(detail) ? 'protocol'
      : /invalid.*value|unknown.*field|invalid_settings_payload/i.test(detail) ? 'invalid' : 'failed'
    return (language.value === 'en' ? en : zh).settings.sync[code]
  })
  const pendingCount = computed(() => state.value.pending.length)
  const fieldVersions = computed(() => state.value.field_versions)
  const accountScope = computed(() => state.value.scope)
  let generation = 0
  let disposed = false
  let cacheBlocked = false
  let activeFetches = 0
  let fetchSequence = 0
  let session: SettingsSession | null = null
  let mutations: Partial<Record<SettingsLeaf, number>> = {}
  const sending = new Map<SettingsLeaf, Promise<boolean>>()

  const values = computed(() => {
    const result = { ...state.value.values }
    // An older failure cannot roll back a newer optimistic edit of the same leaf.
    for (const item of state.value.pending) if (!item.error) result[item.request.entity_id] = changeValue(item.request)
    return result
  })
  const weightUnit = computed(() => values.value.weight_unit as WeightUnit)
  const dateFormat = computed(() => values.value.date_format as string)
  const theme = computed(() => values.value.theme as ThemeMode)
  const language = computed(() => values.value.language as Language)
  const showSystemLogs = computed(() => values.value.show_system_logs as boolean)
  const mediaSettings = computed<MediaSettings>(() => ({
    maxAvatarSize: values.value['media.max_avatar_size'] as number,
    maxCoverSize: values.value['media.max_cover_size'] as number,
    maxRecordPhotoSize: values.value['media.max_record_photo_size'] as number,
    maxAlbumSize: values.value['media.max_album_size'] as number,
    maxVideoSize: values.value['media.max_video_size'] as number,
    allowVideo: values.value['media.allow_video'] as boolean, allowedFormats: [...allowedFormats],
  }))

  function readDocument(scope: string): SettingsDocument {
    const raw = localStorage.getItem(scope)
    if (!raw) return emptyDocument(scope)
    const doc = JSON.parse(raw) as SettingsDocument
    if (doc.protocol_version !== 2 || doc.scope !== scope || !doc.values || !doc.field_versions || !Array.isArray(doc.pending)) {
      throw new Error('Invalid settings cache; original data preserved')
    }
    for (const field of SETTINGS_LEAVES) {
      if (doc.values[field] === null) throw new Error('Invalid settings cache')
      settingValue(field, doc.values[field])
      if (doc.field_versions[field]) parseFieldVersion(doc.field_versions[field])
    }
    for (const item of doc.pending) {
      const request = item.request
      if (!request || !isSettingsLeaf(request.entity_id) || request.entity_type !== 'settings' || request.action !== 'update' ||
          request.data?.protocol_version !== 2) throw new Error('Invalid pending settings; original data preserved')
      const field = request.entity_id
      const rawValue = field.startsWith('media.')
        ? (request.data.settings.media as Record<string, unknown>)?.[field.slice(6)] : request.data.settings[field]
      if (JSON.stringify(settingsChange(field, rawValue, request.updated_at)) !== JSON.stringify(request)) {
        throw new Error('Invalid pending settings scope; original data preserved')
      }
    }
    return doc
  }

  function commit(next: SettingsDocument) {
    if (cacheBlocked) throw new Error('Settings cache requires recovery; original data preserved')
    // A settings-only durable pending list, not another cursor or general sync engine.
    localStorage.setItem(next.scope, JSON.stringify(next))
    state.value = next
  }

  function captureSession() {
    const captured = session
    const revision = generation
    const current = () => !disposed && revision === generation && !!captured &&
      auth.isReal && auth.user?.id === captured.userId && auth.token === captured.token &&
      localStorage.getItem('access_token') === captured.token && settingsBackend() === captured.backend
    return { session: captured, current }
  }

  function mergeVersion(doc: SettingsDocument, field: SettingsLeaf, value: SettingsValue, version: FieldVersion) {
    const previous = doc.field_versions[field]
    if (previous && previous.revision > version.revision) return
    if (previous?.revision === version.revision &&
        (doc.values[field] !== value || utcMicros(previous.updated_at) !== utcMicros(version.updated_at))) {
      throw new Error(`Conflicting settings revision: ${field}`)
    }
    doc.values[field] = value
    doc.field_versions[field] = version
  }

  async function fetchEffective(): Promise<boolean> {
    const captured = captureSession()
    if (!captured.session || !captured.current()) return false
    const edits = { ...mutations }
    const sequence = ++fetchSequence
    activeFetches++
    loading.value = true
    try {
      const snapshot = await settingsApi.get(captured.session)
      if (!captured.current()) return false
      const next = { ...state.value, values: { ...state.value.values }, field_versions: { ...state.value.field_versions } }
      for (const field of SETTINGS_LEAVES) {
        if (edits[field] !== mutations[field]) continue
        const version = snapshot.field_versions[field]
        if (version) mergeVersion(next, field, snapshot.values[field], version)
        // Missing history is not a tombstone for a known revision or pending edit.
        else if (!next.field_versions[field] && !next.pending.some(item => item.request.entity_id === field)) {
          next.values[field] = snapshot.values[field]
        }
      }
      commit(next)
      if (sequence === fetchSequence) loadError.value = null
      return true
    } catch (cause) {
      if (captured.current() && sequence === fetchSequence) loadError.value = errorText(cause)
      return false
    } finally {
      if (captured.current()) loading.value = --activeFetches > 0
    }
  }

  function timestamp(field: SettingsLeaf): string {
    return nextSettingsTimestamp([
      ...(state.value.field_versions[field] ? [state.value.field_versions[field]!.updated_at] : []),
      ...state.value.pending.filter(item => item.request.entity_id === field).map(item => item.request.updated_at),
    ])
  }

  async function drainLeaf(field: SettingsLeaf): Promise<boolean> {
    const captured = captureSession()
    if (!captured.session || !captured.current()) return false
    while (captured.current()) {
      const entry = state.value.pending.find(item => item.request.entity_id === field)
      if (!entry) return true
      if (entry.rejected) return false
      try {
        const version = await settingsApi.push(captured.session, entry.request)
        if (!captured.current()) return false
        const next = { ...state.value, values: { ...state.value.values }, field_versions: { ...state.value.field_versions },
          pending: state.value.pending.filter(item => item !== entry) }
        mergeVersion(next, field, changeValue(entry.request), version)
        commit(next)
      } catch (cause) {
        if (!captured.current()) return false
        const next = { ...state.value, pending: state.value.pending.map(item => item === entry
          ? { ...item, error: errorText(cause), rejected: cause instanceof SettingsRejectedError } : item) }
        try { commit(next) } catch (storageError) {
          // Keep the original durable request even when persisting the failure also fails.
          state.value = next
          loadError.value = errorText(storageError)
        }
        return false
      }
    }
    return false
  }

  function flushLeaf(field: SettingsLeaf): Promise<boolean> {
    const existing = sending.get(field)
    if (existing) return existing.then(ok => ok && state.value.pending.some(item => item.request.entity_id === field)
      ? flushLeaf(field) : ok)
    saving.value = true
    const work = drainLeaf(field).finally(() => {
      if (sending.get(field) === work) {
        sending.delete(field)
        saving.value = sending.size > 0
      }
    })
    sending.set(field, work)
    return work
  }

  async function flushPending(): Promise<boolean> {
    const fields = [...new Set(state.value.pending.map(item => item.request.entity_id))]
    const results = await Promise.all(fields.map(flushLeaf))
    return results.every(Boolean)
  }

  async function synchronize(): Promise<boolean> {
    const captured = captureSession()
    if (!await fetchEffective() || !captured.current()) return false
    const hadPending = pendingCount.value > 0
    if (!await flushPending() || !captured.current()) return false
    return hadPending ? fetchEffective() : true
  }

  async function retryPending(): Promise<boolean> {
    const captured = captureSession()
    if (!await fetchEffective() || !captured.current()) return false
    // Only explicit retry rebases requests that the server definitively rejected.
    // Unknown network outcomes and malformed receipts always reuse the original bytes.
    const next = { ...state.value, pending: state.value.pending.map(item => item.rejected
      ? { request: { ...item.request, updated_at: timestamp(item.request.entity_id) } } : item) }
    try { commit(next) } catch (cause) { loadError.value = errorText(cause); return false }
    if (!await flushPending() || !captured.current()) return false
    return fetchEffective()
  }

  async function setFields(fields: Array<[SettingsLeaf, unknown]>): Promise<boolean> {
    try {
      const parsed = fields.map(([field, value]) => {
        if (!isSettingsLeaf(field)) throw new Error('Unknown settings field')
        return { field, raw: value, value: settingValue(field, value) }
      })
      if (!session) {
        if (auth.isReal || (auth.token && !auth.isDemo)) throw new Error('Verify the account before saving settings')
        const next = { ...state.value, values: { ...state.value.values } }
        for (const item of parsed) next.values[item.field] = item.value
        commit(next)
        loadError.value = null
        return true
      }
      if (!captureSession().current()) throw new Error('Account changed; retry settings in the current account')
      const changed = parsed.filter(item => item.raw === null || values.value[item.field] !== item.value ||
        state.value.pending.some(pending => pending.request.entity_id === item.field && pending.error))
      if (!changed.length) return true
      const pending = [...state.value.pending]
      for (const item of changed) {
        const latest = pending.filter(entry => entry.request.entity_id === item.field).at(-1)
        if (latest && !latest.rejected && changeValue(latest.request) === item.value) continue
        // A new explicit edit may replace a rejected request, never an unknown result.
        const retained = pending.filter(entry => !(entry.request.entity_id === item.field && entry.rejected))
        pending.splice(0, pending.length, ...retained)
        pending.push({ request: settingsChange(item.field, item.raw, timestamp(item.field)) })
      }
      commit({ ...state.value, pending })
      for (const item of changed) mutations[item.field] = (mutations[item.field] || 0) + 1
      loadError.value = null
      return (await Promise.all(changed.map(item => flushLeaf(item.field)))).every(Boolean)
    } catch (cause) {
      loadError.value = errorText(cause)
      return false
    }
  }

  function setMediaSettings(media: Partial<MediaSettings> | null): Promise<boolean> {
    if (media === null) return setFields(Object.values(mediaFields).map(field => [field, null]))
    const fields: Array<[SettingsLeaf, unknown]> = []
    for (const [key, value] of Object.entries(media)) {
      if (key === 'allowedFormats') continue // Local upload policy, not a shared setting.
      if (!Object.hasOwn(mediaFields, key)) {
        loadError.value = 'Unknown media settings field'
        return Promise.resolve(false)
      }
      fields.push([mediaFields[key as keyof typeof mediaFields], value])
    }
    return setFields(fields)
  }

  function bindAccount() {
    generation++
    sending.clear()
    mutations = {}
    activeFetches = 0
    loading.value = false
    saving.value = false
    cacheBlocked = false
    loadError.value = null
    session = auth.isReal && auth.user?.id && auth.token
      ? { backend: settingsBackend(), userId: auth.user.id, token: auth.token } : null
    const scope = session ? settingsStorageKey(session.backend, session.userId) : 'haypet.settings.v2:local'
    state.value = emptyDocument(scope)
    try { state.value = readDocument(scope) } catch (cause) {
      cacheBlocked = true
      loadError.value = errorText(cause)
    }
    const captured = captureSession()
    void Promise.resolve().then(() => {
      if (captured.current() && !cacheBlocked) return synchronize()
    })
  }

  watch([() => auth.token, () => auth.user?.id, () => auth.authMode, () => auth.accountSession, settingsBackend], bindAccount, { immediate: true, flush: 'sync' })
  onScopeDispose(() => { disposed = true; generation++; sending.clear() })

  function getMaxFileSize(context: 'avatar' | 'cover' | 'record' | 'album' | 'video'): number {
    return { avatar: mediaSettings.value.maxAvatarSize, cover: mediaSettings.value.maxCoverSize,
      record: mediaSettings.value.maxRecordPhotoSize, album: mediaSettings.value.maxAlbumSize,
      video: mediaSettings.value.maxVideoSize }[context]
  }

  return {
    weightUnit, dateFormat, theme, language, mediaSettings, showSystemLogs,
    error, loading, saving, pendingCount, fieldVersions, accountScope,
    setWeightUnit: (value: WeightUnit | null) => setFields([['weight_unit', value]]),
    setDateFormat: (value: string | null) => setFields([['date_format', value]]),
    setTheme: (value: ThemeMode | null) => setFields([['theme', value]]),
    setLanguage: (value: Language | null) => setFields([['language', value]]),
    setShowSystemLogs: (value: boolean | null) => setFields([['show_system_logs', value]]),
    resetField: (field: SettingsLeaf) => setFields([[field, null]]),
    setMediaSettings, getMaxFileSize, fetchEffective, synchronize, retryPending,
  }
})
