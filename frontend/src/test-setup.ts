import { vi } from 'vitest'

// Mock localStorage
const localStorageMock = {
  getItem: vi.fn(),
  setItem: vi.fn(),
  removeItem: vi.fn(),
  clear: vi.fn(),
}
vi.stubGlobal('localStorage', localStorageMock)

const matchMediaMock = (query: string) => ({
  matches: false,
  media: query,
  onchange: null,
  addListener: vi.fn(),
  removeListener: vi.fn(),
  addEventListener: vi.fn(),
  removeEventListener: vi.fn(),
  dispatchEvent: vi.fn(() => false),
})

// Keep the actual DOM window, including non-enumerable Event constructors.
// Only stub APIs that jsdom does not implement.
Object.defineProperty(window, 'matchMedia', { configurable: true, value: matchMediaMock })
vi.stubGlobal('matchMedia', matchMediaMock)
