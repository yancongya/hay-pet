/**
 * WebSocket 同步连接
 * 对齐 BeeCount: 实时通知 + 心跳
 */

import { ref, onUnmounted } from 'vue'
import { useAuthStore } from '@/stores/auth'

export interface SyncMessage {
  type: 'sync_change' | 'backup_status' | 'pong'
  entity_type?: string
  entity_id?: string
  action?: string
  timestamp?: string
}

export function useSyncSocket() {
  const ws = ref<WebSocket | null>(null)
  const isConnected = ref(false)
  const lastMessage = ref<SyncMessage | null>(null)
  
  let heartbeatTimer: number | null = null
  let reconnectTimer: number | null = null
  let reconnectAttempts = 0
  const maxReconnectAttempts = 5

  function connect() {
    const authStore = useAuthStore()
    const token = authStore.token
    if (!token) return

    const protocol = window.location.protocol === 'https:' ? 'wss:' : 'ws:'
    const url = `${protocol}//${window.location.host}/ws?token=${token}`
    
    ws.value = new WebSocket(url)

    ws.value.onopen = () => {
      isConnected.value = true
      reconnectAttempts = 0
      startHeartbeat()
    }

    ws.value.onmessage = (event) => {
      try {
        const message = JSON.parse(event.data) as SyncMessage
        lastMessage.value = message
      } catch {
        // ignore parse errors
      }
    }

    ws.value.onclose = () => {
      isConnected.value = false
      stopHeartbeat()
      attemptReconnect()
    }

    ws.value.onerror = () => {
      isConnected.value = false
    }
  }

  function disconnect() {
    stopHeartbeat()
    stopReconnect()
    ws.value?.close()
    ws.value = null
    isConnected.value = false
  }

  function startHeartbeat() {
    stopHeartbeat()
    heartbeatTimer = window.setInterval(() => {
      if (ws.value?.readyState === WebSocket.OPEN) {
        ws.value.send(JSON.stringify({ type: 'ping' }))
      }
    }, 25000)
  }

  function stopHeartbeat() {
    if (heartbeatTimer) {
      clearInterval(heartbeatTimer)
      heartbeatTimer = null
    }
  }

  function attemptReconnect() {
    if (reconnectAttempts >= maxReconnectAttempts) return
    
    stopReconnect()
    reconnectTimer = window.setTimeout(() => {
      reconnectAttempts++
      connect()
    }, 30000) // 30 秒后重连
  }

  function stopReconnect() {
    if (reconnectTimer) {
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
