import { afterEach, describe, expect, it, vi } from 'vitest'
import client from './client'
import {
  SETTINGS_DEFAULTS, SETTINGS_LEAVES, nextSettingsTimestamp, parseSettingsReceipt,
  parseSettingsSnapshot, settingsApi, settingsChange, utcMicros,
} from './settings'

function effective() {
  const settings: Record<string, unknown> = { media: {} }
  for (const field of SETTINGS_LEAVES) {
    if (field.startsWith('media.')) (settings.media as Record<string, unknown>)[field.slice(6)] = SETTINGS_DEFAULTS[field]
    else settings[field] = SETTINGS_DEFAULTS[field]
  }
  return { protocol_version: 2, settings, field_versions: {} }
}

afterEach(() => vi.restoreAllMocks())

describe('settings field protocol v2', () => {
  it('preserves microseconds across the server timestamp, pending timestamps and a second boundary', () => {
    vi.spyOn(Date, 'now').mockReturnValue(Date.parse('2026-11-05T00:00:00Z'))
    expect(nextSettingsTimestamp(['2026-11-05T00:00:00.123456+00:00'])).toBe('2026-11-05T00:00:00.123457Z')
    expect(nextSettingsTimestamp(['2026-11-05T00:00:00.999999Z'])).toBe('2026-11-05T00:00:01.000000Z')
    expect(nextSettingsTimestamp(['2026-11-04T00:00:00Z'])).toBe('2026-11-05T00:00:00.000000Z')
    expect(utcMicros('2026-11-05T00:00:00.123457Z') - utcMicros('2026-11-05T00:00:00.123456+00:00')).toBe(1n)
  })

  it('accepts only complete effective settings and preserves absent version history', () => {
    expect(parseSettingsSnapshot(effective())).toEqual({ values: SETTINGS_DEFAULTS, field_versions: {} })
    expect(() => parseSettingsSnapshot({ ...effective(), settings: {} })).toThrow()
    expect(() => parseSettingsSnapshot({ ...effective(), field_versions: { theme: { revision: 0, updated_at: 'today' } } })).toThrow()
    expect(() => parseSettingsSnapshot({ ...effective(), field_versions: { theme: { revision: 1, updated_at: '2026-11-05T00:00:00' } } })).toThrow()
  })

  it.each(SETTINGS_LEAVES)('makes only one canonical leaf for %s, including explicit null resets', field => {
    const request = settingsChange(field, null, '2026-11-05T00:00:00.123456Z')
    expect(request.entity_id).toBe(field)
    expect(request.data).toEqual({ protocol_version: 2, settings: field.startsWith('media.')
      ? { media: { [field.slice(6)]: null } } : { [field]: null } })
  })

  it('rejects empty strings, invalid types and unknown leaves without default filling', () => {
    expect(() => settingsChange('language', '', '2026-11-05T00:00:00Z')).toThrow()
    expect(() => settingsChange('media.allow_video', 0, '2026-11-05T00:00:00Z')).toThrow()
    expect(() => settingsChange('media.max_avatar_size', 11, '2026-11-05T00:00:00Z')).toThrow()
    expect(() => settingsChange('unknown' as never, null, '2026-11-05T00:00:00Z')).toThrow()
  })

  it.each(['accepted', 'skipped'])('requires the exact leaf and positive original log revision on %s', status => {
    const change = settingsChange('theme', 'dark', '2026-11-05T00:00:00Z')
    const receipt = { entity_type: 'settings', entity_id: 'theme', status,
      settings_fields: ['theme'], settings_revision: 12, effective_updated_at: '2026-11-05T00:00:00.654321+00:00' }
    expect(parseSettingsReceipt({ results: [receipt] }, change)).toEqual({ revision: 12, updated_at: receipt.effective_updated_at })
    for (const bad of [
      { ...receipt, settings_fields: ['language'] }, { ...receipt, settings_fields: ['theme', 'language'] },
      { ...receipt, entity_id: 'language' }, { ...receipt, settings_revision: undefined },
      { ...receipt, effective_updated_at: undefined }, { ...receipt, settings_revision: -1 },
    ]) expect(() => parseSettingsReceipt({ results: [bad] }, change)).toThrow()
  })

  it('uses the existing HTTP client and captured session for GET and one-change push', async () => {
    const session = { backend: 'https://backend.test/api/v1', userId: 'A', token: 'token-A' }
    const get = vi.spyOn(client, 'get').mockResolvedValue(effective())
    const change = settingsChange('media.allow_video', false, '2026-11-05T00:00:00Z')
    const post = vi.spyOn(client, 'post').mockResolvedValue({ results: [{ entity_type: 'settings', entity_id: change.entity_id,
      status: 'accepted', settings_fields: [change.entity_id], settings_revision: 1, effective_updated_at: change.updated_at }] })
    await settingsApi.get(session)
    await settingsApi.push(session, change)
    expect(get).toHaveBeenCalledExactlyOnceWith('/settings', expect.objectContaining({
      baseURL: session.backend, _sessionBound: true, _sessionToken: 'token-A', headers: { 'Cache-Control': 'no-cache' },
    }))
    expect(post).toHaveBeenCalledExactlyOnceWith('/sync/push', { changes: [change] }, expect.objectContaining({
      baseURL: session.backend, _sessionBound: true, _sessionToken: 'token-A',
    }))
  })
})
