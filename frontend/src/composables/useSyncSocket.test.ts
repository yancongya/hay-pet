import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { defineComponent, h, nextTick, reactive } from 'vue'
import { mount, type VueWrapper } from '@vue/test-utils'
import { useSyncSocket } from './useSyncSocket'

const mocks = vi.hoisted(() => ({ useAuthStore: vi.fn() }))
vi.mock('@/stores/auth', () => ({ useAuthStore: mocks.useAuthStore }))

class FakeSocket {
  static OPEN = 1
  static CLOSING = 2
  static instances: FakeSocket[] = []
  readyState = 0
  onopen: (() => void) | null = null
  onclose: ((event: { code: number }) => void | Promise<void>) | null = null
  onerror: (() => void) | null = null
  onmessage: ((event: { data: string }) => void) | null = null
  send = vi.fn()
  close = vi.fn(() => { this.readyState = 3 })
  url: string

  constructor(url: string) {
    this.url = url
    FakeSocket.instances.push(this)
  }

  open() { this.readyState = 1; this.onopen?.() }
  async closed(code: number) { this.readyState = 3; await this.onclose?.({ code }) }
  message(id: string) { this.onmessage?.({ data: JSON.stringify({ type: 'sync_change', entity_id: id }) }) }
}

let auth: { token: string | null; fetchCurrentUser: ReturnType<typeof vi.fn> }
let storageToken: string | null
let socket: ReturnType<typeof useSyncSocket>
let wrapper: VueWrapper

beforeEach(() => {
  vi.useFakeTimers()
  storageToken = 'test-token-A'
  vi.stubGlobal('localStorage', { getItem: () => storageToken })
  vi.stubGlobal('WebSocket', FakeSocket)
  FakeSocket.instances = []
  auth = reactive({ token: storageToken, fetchCurrentUser: vi.fn().mockResolvedValue(undefined) })
  mocks.useAuthStore.mockReturnValue(auth)
  wrapper = mount(defineComponent({
    setup() { socket = useSyncSocket(); return () => h('div') },
  }))
})

afterEach(() => {
  wrapper.unmount()
  vi.useRealTimers()
  vi.unstubAllGlobals()
  vi.unstubAllEnvs()
  vi.clearAllMocks()
})

async function switchToken(token: string | null) {
  storageToken = token
  auth.token = token
  await nextTick()
}

function latest() { return FakeSocket.instances.at(-1)! }

describe('session-scoped sync connections', () => {
  it('connects to the configured API origin, not the Vite page port', () => {
    vi.stubEnv('VITE_API_BASE_URL', 'http://127.0.0.1:18180/api/v1')
    socket.connect()
    expect(latest().url).toBe('ws://127.0.0.1:18180/ws?token=test-token-A')
  })

  it('uses secure WebSockets and encodes tokens for an HTTPS API', async () => {
    vi.stubEnv('VITE_API_BASE_URL', 'https://api.example.test/api/v1')
    await switchToken('token+A&test')
    socket.connect()
    const url = new URL(latest().url)
    expect(url.origin).toBe('wss://api.example.test')
    expect(url.pathname).toBe('/ws')
    expect(url.searchParams.get('token')).toBe('token+A&test')
  })

  it.each([4001, 4003])('stops reconnecting token A on close %s and resumes for token B', async code => {
    socket.connect()
    const first = latest()
    first.open()
    await first.closed(code)
    await vi.advanceTimersByTimeAsync(300_000)
    socket.connect()
    expect(FakeSocket.instances).toHaveLength(1)
    expect(socket.isConnected.value).toBe(false)
    expect(auth.fetchCurrentUser).not.toHaveBeenCalled()

    await switchToken('test-token-B')
    expect(FakeSocket.instances).toHaveLength(2)
    expect(latest().url).toContain('token=test-token-B')
    latest().open()
    expect(socket.isConnected.value).toBe(true)
  })

  it.each([4001, 4003])('also stops on handshake close %s before open', async code => {
    socket.connect()
    await latest().closed(code)
    await vi.advanceTimersByTimeAsync(300_000)
    expect(FakeSocket.instances).toHaveLength(1)
  })

  it('reconnects ordinary disconnects and continues heartbeats', async () => {
    socket.connect()
    const first = latest()
    first.open()
    await first.closed(1006)
    await vi.advanceTimersByTimeAsync(29_999)
    expect(FakeSocket.instances).toHaveLength(1)
    await vi.advanceTimersByTimeAsync(1)
    const second = latest()
    expect(second).not.toBe(first)
    second.open()
    await vi.advanceTimersByTimeAsync(25_000)
    expect(second.send).toHaveBeenCalledWith(JSON.stringify({ type: 'ping' }))
    expect(auth.fetchCurrentUser).not.toHaveBeenCalled()
  })

  it('ignores all old socket events after switching accounts', async () => {
    socket.connect()
    const first = latest()
    first.open()
    first.message('A-record')
    await switchToken('test-token-B')
    const second = latest()
    second.open()
    second.message('B-record')
    first.open()
    first.message('late-A-record')
    first.onerror?.()
    await first.closed(4001)
    expect(socket.isConnected.value).toBe(true)
    expect(socket.lastMessage.value?.entity_id).toBe('B-record')
    await vi.advanceTimersByTimeAsync(30_000)
    expect(FakeSocket.instances).toHaveLength(2)
    expect(second.send).toHaveBeenCalledTimes(1)
    expect(first.send).not.toHaveBeenCalled()
  })

  it('cancels an old reconnect timer when a new token is logged in', async () => {
    socket.connect()
    const first = latest()
    first.open()
    await first.closed(1006)
    await switchToken('test-token-B')
    latest().open()
    await vi.advanceTimersByTimeAsync(30_000)
    expect(FakeSocket.instances).toHaveLength(2)
    expect(latest().url).toContain('token=test-token-B')
  })

  it('does not change connection state for a token replaced only in storage', async () => {
    socket.connect()
    const first = latest()
    first.open()
    storageToken = 'test-token-B'
    first.onerror?.()
    await first.closed(4003)
    expect(socket.isConnected.value).toBe(true)
    await vi.advanceTimersByTimeAsync(60_000)
    expect(FakeSocket.instances).toHaveLength(1)
    expect(first.send).not.toHaveBeenCalled()
  })

  it('confirms ambiguous handshake rejection via current-user auth and stops after invalidation', async () => {
    socket.connect()
    auth.fetchCurrentUser.mockImplementationOnce(async () => { await switchToken(null) })
    await latest().closed(1006)
    expect(auth.fetchCurrentUser).toHaveBeenCalledTimes(1)
    await vi.advanceTimersByTimeAsync(300_000)
    expect(FakeSocket.instances).toHaveLength(1)
    await switchToken('test-token-B')
    expect(FakeSocket.instances).toHaveLength(2)
  })

  it('still reconnects when an ambiguous handshake fails during a network outage', async () => {
    socket.connect()
    // fetchCurrentUser absorbs network errors while preserving the session.
    await latest().closed(1006)
    expect(auth.fetchCurrentUser).toHaveBeenCalledTimes(1)
    expect(auth.token).toBe('test-token-A')
    await vi.advanceTimersByTimeAsync(30_000)
    expect(FakeSocket.instances).toHaveLength(2)
  })

  it('does not reconnect an old handshake after its auth check finishes in session B', async () => {
    let finish!: () => void
    auth.fetchCurrentUser.mockImplementationOnce(() => new Promise<void>(resolve => { finish = resolve }))
    socket.connect()
    const closed = latest().closed(1006)
    await switchToken('test-token-B')
    latest().open()
    finish()
    await closed
    await vi.advanceTimersByTimeAsync(30_000)
    expect(FakeSocket.instances).toHaveLength(2)
    expect(socket.isConnected.value).toBe(true)
  })

  it('keeps the retry limit for repeated handshake/network failures', async () => {
    socket.connect()
    for (let attempt = 0; attempt < 6; attempt++) {
      await latest().closed(1006)
      await vi.advanceTimersByTimeAsync(30_000)
    }
    expect(FakeSocket.instances).toHaveLength(6)
  })

  it('does not reconnect after explicit disconnect or unmount', async () => {
    socket.connect()
    const first = latest()
    first.open()
    socket.disconnect()
    await first.closed(1006)
    await switchToken('test-token-B')
    await vi.advanceTimersByTimeAsync(30_000)
    expect(FakeSocket.instances).toHaveLength(1)
    expect(socket.isConnected.value).toBe(false)
    socket.connect()
    const second = latest()
    second.open()
    wrapper.unmount()
    await second.closed(1006)
    await vi.advanceTimersByTimeAsync(30_000)
    expect(FakeSocket.instances).toHaveLength(2)
    expect(vi.getTimerCount()).toBe(0)
  })

  it('does not open duplicate connections or connect before explicit opt-in', async () => {
    await switchToken('test-token-B')
    expect(FakeSocket.instances).toHaveLength(0)
    socket.connect()
    socket.connect()
    expect(FakeSocket.instances).toHaveLength(1)
  })
})
