import { afterEach, describe, expect, it, vi } from 'vitest'

afterEach(() => { vi.unstubAllEnvs(); vi.resetModules() })

describe('backend media URL resolution', () => {
  it('uses the configured API origin for uploaded media', async () => {
    vi.stubEnv('VITE_API_BASE_URL', 'https://api.example.test/api/v1')
    const { resolveMediaUrl } = await import('./media')
    expect(resolveMediaUrl('/uploads/image.webp')).toBe('https://api.example.test/uploads/image.webp')
  })

  it('supports same-origin deployment without rewriting bundled assets', async () => {
    vi.stubEnv('VITE_API_BASE_URL', '/api/v1')
    const { resolveMediaUrl } = await import('./media')
    expect(resolveMediaUrl('/uploads/image.webp')).toBe(`${window.location.origin}/uploads/image.webp`)
    expect(resolveMediaUrl('/defaults/avatar.svg')).toBe('/defaults/avatar.svg')
  })

  it('preserves explicit URLs and handles empty values', async () => {
    const { resolveMediaUrl } = await import('./media')
    for (const url of ['https://cdn.example.test/image.png', 'blob:preview', 'data:image/png;base64,AA']) {
      expect(resolveMediaUrl(url)).toBe(url)
    }
    expect(resolveMediaUrl(null)).toBe('')
    expect(resolveMediaUrl()).toBe('')
  })
})
