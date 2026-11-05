import assert from 'node:assert/strict';
import { test } from 'node:test';
import { sharedSettingsDefaults, flattenSettings, assertSettingsEqual,
  assertNonDefaultSettings, waitForSettingsValues } from '../settings-journey-values.mjs';

const nonDefault = { weight_unit: 'kg', date_format: 'DD/MM/YYYY', theme: 'light', language: 'en',
  show_system_logs: false, media: { max_avatar_size: 3, max_cover_size: 10,
    max_record_photo_size: 3, max_album_size: 5, max_video_size: 100, allow_video: false } };

test('all eleven persistence fields differ from their fallback defaults', () => {
  assert.equal(flattenSettings(nonDefault).length, 11);
  assertNonDefaultSettings(nonDefault);
  for (const [field, value] of flattenSettings(sharedSettingsDefaults)) {
    const changed = structuredClone(nonDefault);
    if (field.startsWith('media.')) changed.media[field.slice(6)] = value;
    else changed[field] = value;
    assert.throws(() => assertNonDefaultSettings(changed), /non-default value/);
  }
  assert.throws(() => assertNonDefaultSettings({ theme: 'light' }), /non-default value/);
});

test('final values reject a late reset even when all revision keys remain present', () => {
  const snapshot = { settings: structuredClone(nonDefault),
    field_versions: Object.fromEntries(flattenSettings(nonDefault).map(([field]) => [field, { revision: 1 }])) };
  assertSettingsEqual(snapshot.settings, nonDefault, 'final API');
  for (const [field, value] of flattenSettings(sharedSettingsDefaults)) {
    const changed = structuredClone(snapshot);
    if (field.startsWith('media.')) changed.settings.media[field.slice(6)] = value;
    else changed.settings[field] = value;
    assert.equal(Object.keys(changed.field_versions).length, 11);
    assert.throws(() => assertSettingsEqual(changed.settings, nonDefault, 'final API'), /final API/);
  }
  assert.throws(() => assertSettingsEqual({}, nonDefault, 'missing'), /missing/);
  assert.throws(() => assertSettingsEqual({ ...nonDefault, media: null }, nonDefault, 'missing'), /missing.media/);
});

test('async polling waits for resolved matching values and returns that exact snapshot', async () => {
  const expected = { settings: nonDefault, field_versions: { theme: { revision: 3 } } };
  let calls = 0;
  const result = await waitForSettingsValues(async () => {
    calls++;
    await new Promise(resolve => setTimeout(resolve, 1));
    return calls < 3 ? { settings: sharedSettingsDefaults } : expected;
  }, nonDefault, { interval: 1 });
  assert.equal(calls, 3);
  assert.equal(result, expected);
});

test('async polling fails on a persistent mismatch instead of accepting a false result', async () => {
  await assert.rejects(waitForSettingsValues(async () => ({ settings: sharedSettingsDefaults }),
    nonDefault, { timeout: 5, interval: 1 }), /effective settings readback.weight_unit/);
});

test('async polling preserves HTTP/auth failures instead of hiding them as retryable values', async () => {
  let calls = 0;
  await assert.rejects(waitForSettingsValues(async () => { calls++; throw new Error('HTTP 401'); },
    nonDefault), /HTTP 401/);
  assert.equal(calls, 1);
});
