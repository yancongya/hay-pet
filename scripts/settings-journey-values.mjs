// Shared by the real-account UI journey and its fail-closed assertion tests.
export const sharedSettingsDefaults = {
  weight_unit: 'g', date_format: 'YYYY-MM-DD', theme: 'system', language: 'zh-CN',
  show_system_logs: true, media: { max_avatar_size: 5, max_cover_size: 5,
    max_record_photo_size: 5, max_album_size: 10, max_video_size: 50, allow_video: true },
};

export const flattenSettings = value => Object.entries(value).flatMap(([key, item]) => key === 'media'
  ? Object.entries(item).map(([leaf, v]) => [`media.${leaf}`, v]) : [[key, item]]);

export function assertSettingsEqual(actual, expected, label) {
  for (const [field, value] of Object.entries(expected)) {
    if (value && typeof value === 'object') assertSettingsEqual(actual?.[field], value, `${label}.${field}`);
    else if (actual?.[field] !== value) throw new Error(`${label}.${field}: ${actual?.[field]} != ${value}`);
  }
}

export function assertNonDefaultSettings(values) {
  const actual = new Map(flattenSettings(values));
  for (const [field, value] of flattenSettings(sharedSettingsDefaults)) {
    if (!actual.has(field) || actual.get(field) === value) {
      throw new Error(`Persistence fixture must use a non-default value for ${field}`);
    }
  }
}

export async function waitForSettingsValues(read, expected, { timeout = 30000, interval = 250 } = {}) {
  const deadline = Date.now() + timeout;
  while (true) {
    // Await the HTTP result before comparing; a Promise itself is truthy.
    const snapshot = await read();
    try {
      assertSettingsEqual(snapshot.settings, expected, 'effective settings readback');
      return snapshot;
    } catch (error) {
      if (Date.now() >= deadline) throw error;
    }
    await new Promise(resolve => setTimeout(resolve, Math.min(interval, Math.max(0, deadline - Date.now()))));
  }
}
