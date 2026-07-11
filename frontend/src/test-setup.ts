import { vi } from 'vitest'

// Mock localStorage
const localStorageMock = {
  getItem: vi.fn(),
  setItem: vi.fn(),
  removeItem: vi.fn(),
  clear: vi.fn(),
}
vi.stubGlobal('localStorage', localStorageMock)

// Mock window.location
vi.stubGlobal('window', {
  ...window,
  location: {
    ...window.location,
    href: 'http://localhost/',
    assign: vi.fn(),
    replace: vi.fn(),
  },
})
