/**
 * WebSocket 同步连接
 * 对齐 BeeCount: 实时通知 + 心跳
 */

import { ref, shallowRef, watch, onUnmounted } from 'vue'
import { useAuthStore } from '@/stores/auth'

export interface SyncMessage {
  type: 'sync_change' | 'backup_status' | 'pong'
  entity_type?: string
  entity_id?: string
  action?: string
  timestamp?: string
}

export function useSyncSocket() {
  const authStore = useAuthStore()
  const ws = shallowRef<WebSocket | null>(null)
  const isConnected = ref(false)
  const lastMessage = ref<SyncMessage | null>(null)
  
  let heartbeatTimer: number | null = null
  let reconnectTimer: number | null = null
  let reconnectAttempts = 0
  const maxReconnectAttempts = 5
  let enabled = false
  let blockedToken: string | null = null

  function connect() {
    enabled = true
    const token = authStore.token
    if (!token || token === blockedToken || token === 'demo-token' || token.startsWith('dev-mock-') ||
      token !== localStorage.getItem('access_token')) return
    if (ws.value && ws.value.readyState < WebSocket.CLOSING) return
    stopReconnect()

    const apiUrl = new URL(import.meta.env.VITE_API_BASE_URL || '/api/v1', window.location.origin)
    const url = new URL('/ws', apiUrl)
    url.protocol = apiUrl.protocol === 'https:' ? 'wss:' : 'ws:'
    url.searchParams.set('token', token)
    
    const socket = new WebSocket(url.toString())
    ws.value = socket
    let opened = false
    const isCurrent = () => enabled && blockedToken !== token && ws.value === socket && authStore.token === token &&
      localStorage.getItem('access_token') === token

    socket.onopen = () => {
      if (!isCurrent()) return
      opened = true
      isConnected.value = true
      reconnectAttempts = 0
      startHeartbeat(socket, isCurrent)
    }

    socket.onmessage = (event) => {
      if (!isCurrent()) return
      try {
        const message = JSON.parse(event.data) as SyncMessage
        lastMessage.value = message
      } catch {
        // ignore parse errors
      }
    }

    socket.onclose = async (event) => {
      if (!isCurrent()) return
      isConnected.value = false
      stopHeartbeat()
      if (event.code === 4001 || event.code === 4003) {
        blockedToken = token
        stopReconnect()
        return
      }
      // Browsers may hide a rejected handshake behind an abnormal close.
      if (!opened && event.code === 1006) await authStore.fetchCurrentUser()
      if (isCurrent()) attemptReconnect(isCurrent)
    }

    socket.onerror = () => {
      if (isCurrent()) isConnected.value = false
    }
  }

  function closeConnection() {
    stopHeartbeat()
    stopReconnect()
    const socket = ws.value
    ws.value = null
    socket?.close()
    isConnected.value = false
  }

  function disconnect() {
    enabled = false
    closeConnection()
  }

  watch(() => authStore.token, () => {
    closeConnection()
    blockedToken = null
    reconnectAttempts = 0
    lastMessage.value = null
    if (enabled) connect()
  })

  function startHeartbeat(socket: WebSocket, isCurrent: () => boolean) {
    stopHeartbeat()
    heartbeatTimer = window.setInterval(() => {
      if (isCurrent() && socket.readyState === WebSocket.OPEN) {
        socket.send(JSON.stringify({ type: 'ping' }))
      }
    }, 25000)
  }

  function stopHeartbeat() {
    if (heartbeatTimer !== null) {
      clearInterval(heartbeatTimer)
      heartbeatTimer = null
    }
  }

  function attemptReconnect(isCurrent: () => boolean) {
    if (reconnectAttempts >= maxReconnectAttempts) return
    
    stopReconnect()
    reconnectTimer = window.setTimeout(() => {
      reconnectTimer = null
      if (!isCurrent()) return
      reconnectAttempts++
      connect()
    }, 30000) // 30 秒后重连
  }

  function stopReconnect() {
    if (reconnectTimer !== null) {
      clearTimeout(reconnectTimer)
      reconnectTimer = null
    }
  }

  onUnmounted(() => {
    disconnect()
  })

  return {
    isConnected,
    lastMessage,
    connect,
    disconnect,
  }
}
