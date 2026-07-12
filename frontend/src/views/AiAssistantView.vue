<script setup lang="ts">
/**
 * AI 助手页面 - 对话界面 + MCP 工具可视化
 */
import { ref, computed, nextTick, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { usePetStore } from '@/stores/pet'
import { isDemoMode } from '@/api/client'
import { 
  streamChatMessage,
  generateMessageId,
  type ChatMessage,
  type ToolCall
} from '@/api/ai'
import { 
  Bot, 
  User, 
  Send, 
  Loader2, 
  CheckCircle2, 
  XCircle, 
  Clock,
  Wrench,
  ChevronDown,
  ChevronUp,
} from 'lucide-vue-next'

const { t } = useI18n()
const petStore = usePetStore()

// Messages state
const messages = ref<ChatMessage[]>([])
const inputText = ref('')
const isLoading = ref(false)
const expandedToolCalls = ref<Set<string>>(new Set())

// Quick questions
const quickQuestions = [
  { key: 'weight', icon: '⚖️', text: '小白最近体重怎么样？' },
  { key: 'expense', icon: '💰', text: '本月花费统计' },
  { key: 'events', icon: '📋', text: '最近有什么事件？' },
  { key: 'stats', icon: '📊', text: '宠物数据统计' },
]

// Scroll to bottom
const messagesContainer = ref<HTMLElement | null>(null)
const scrollToBottom = async () => {
  await nextTick()
  if (messagesContainer.value) {
    messagesContainer.value.scrollTop = messagesContainer.value.scrollHeight
  }
}

// Send message
const sendMessage = async (text?: string) => {
  const messageText = text || inputText.value.trim()
  if (!messageText || isLoading.value) return

  // Add user message
  const userMessage: ChatMessage = {
    id: generateMessageId(),
    role: 'user',
    content: messageText,
    timestamp: new Date()
  }
  messages.value.push(userMessage)
  inputText.value = ''
  isLoading.value = true
  await scrollToBottom()

  try {
    // Prepare messages for API
    const apiMessages = messages.value
      .filter(m => m.role === 'user' || m.role === 'assistant')
      .map(m => ({ role: m.role, content: m.content }))

    // Get pet context
    const petId = petStore.activePetId || undefined

    // Keep one assistant bubble and append SSE deltas as they arrive.
    const assistantMessage: ChatMessage = {
      id: generateMessageId(),
      role: 'assistant',
      content: '',
      toolCalls: [],
      timestamp: new Date()
    }
    messages.value.push(assistantMessage)
    const response = await streamChatMessage(apiMessages, petId, {
      onDelta(chunk) {
        assistantMessage.content += chunk
        scrollToBottom()
      },
      onMeta(meta) {
        assistantMessage.toolCalls = meta.tool_calls || []
      },
    })
    assistantMessage.content = response.content || assistantMessage.content
    assistantMessage.toolCalls = response.tool_calls || assistantMessage.toolCalls
  } catch (error: any) {
    // Add error message
    const errorMessage: ChatMessage = {
      id: generateMessageId(),
      role: 'assistant',
      content: `抱歉，发生了错误：${error.message || '请稍后重试'}`,
      timestamp: new Date()
    }
    messages.value.push(errorMessage)
  } finally {
    isLoading.value = false
    await scrollToBottom()
  }
}

// Quick question click
const askQuick = (text: string) => {
  sendMessage(text)
}

// Toggle tool call expansion
const toggleToolCall = (callId: string) => {
  if (expandedToolCalls.value.has(callId)) {
    expandedToolCalls.value.delete(callId)
  } else {
    expandedToolCalls.value.add(callId)
  }
}

// Format tool call duration
const formatDuration = (ms: number) => {
  if (ms < 1000) return `${ms}ms`
  return `${(ms / 1000).toFixed(1)}s`
}

// Format tool call result for display
const formatToolResult = (toolCall: ToolCall): string => {
  try {
    const result = typeof toolCall.result === 'string' 
      ? JSON.parse(toolCall.result) 
      : toolCall.result
    
    if (result.error) {
      return `错误: ${result.error}`
    }
    
    // Return formatted JSON
    return JSON.stringify(result, null, 2)
  } catch {
    return String(toolCall.result)
  }
}

// Welcome message
onMounted(() => {
  if (messages.value.length === 0) {
    messages.value.push({
      id: generateMessageId(),
      role: 'assistant',
      content: isDemoMode() 
        ? '你好！我是 Hay!Pet AI 助手 🐾\n\n当前是演示模式，我会用示例数据回答你的问题。\n\n你可以问我关于宠物的问题，比如：\n- 小白最近体重怎么样？\n- 本月花费统计\n- 最近有什么事件？'
        : '你好！我是 Hay!Pet AI 助手 🐾\n\n我可以帮你查询和分析宠物数据。试试问我：\n- 宠物最近的体重趋势\n- 本月花费统计\n- 最近的健康事件\n- 记录新的体重/花费',
      timestamp: new Date()
    })
  }
})

// Handle Enter key
const handleKeydown = (e: KeyboardEvent) => {
  if (e.key === 'Enter' && !e.shiftKey) {
    e.preventDefault()
    sendMessage()
  }
}
</script>

<template>
  <div class="ai-assistant">
    <!-- Messages Container -->
    <div ref="messagesContainer" class="messages-container">
      <div class="messages-wrapper">
        <!-- Welcome Section (if no messages) -->
        <div v-if="messages.length <= 1" class="welcome-section">
          <div class="welcome-icon">
            <Bot :size="48" />
          </div>
          <h2 class="welcome-title">{{ t('ai.welcomeTitle') }}</h2>
          <p class="welcome-desc">{{ t('ai.welcomeDesc') }}</p>
          
          <!-- Quick Questions -->
          <div class="quick-questions">
            <button 
              v-for="q in quickQuestions" 
              :key="q.key"
              class="quick-btn"
              @click="askQuick(q.text)"
            >
              <span class="quick-icon">{{ q.icon }}</span>
              <span class="quick-text">{{ q.text }}</span>
            </button>
          </div>
        </div>

        <!-- Messages -->
        <div 
          v-for="msg in messages" 
          :key="msg.id" 
          :class="['message', msg.role]"
        >
          <!-- Avatar -->
          <div class="message-avatar">
            <template v-if="msg.role === 'user'">
              <User :size="20" />
            </template>
            <template v-else>
              <Bot :size="20" />
            </template>
          </div>

          <!-- Content -->
          <div class="message-content">
            <div class="message-bubble">
              <div class="message-text" v-html="formatMessageText(msg.content)"></div>
            </div>

            <!-- Tool Calls -->
            <div v-if="msg.toolCalls && msg.toolCalls.length > 0" class="tool-calls">
              <div 
                v-for="(call, idx) in msg.toolCalls" 
                :key="idx"
                class="tool-call"
              >
                <button 
                  class="tool-call-header"
                  @click="toggleToolCall(`${msg.id}-${idx}`)"
                >
                  <div class="tool-call-info">
                    <Wrench :size="14" />
                    <span class="tool-name">{{ call.name }}</span>
                    <span :class="['tool-status', call.status]">
                      <CheckCircle2 v-if="call.status === 'success'" :size="12" />
                      <XCircle v-else :size="12" />
                    </span>
                    <span class="tool-duration">
                      <Clock :size="12" />
                      {{ formatDuration(call.duration) }}
                    </span>
                  </div>
                  <ChevronDown 
                    v-if="!expandedToolCalls.has(`${msg.id}-${idx}`)" 
                    :size="16" 
                  />
                  <ChevronUp 
                    v-else 
                    :size="16" 
                  />
                </button>
                
                <div 
                  v-if="expandedToolCalls.has(`${msg.id}-${idx}`)" 
                  class="tool-call-details"
                >
                  <div class="tool-args">
                    <span class="detail-label">参数:</span>
                    <pre>{{ JSON.stringify(call.arguments, null, 2) }}</pre>
                  </div>
                  <div class="tool-result">
                    <span class="detail-label">结果:</span>
                    <pre>{{ formatToolResult(call) }}</pre>
                  </div>
                </div>
              </div>
            </div>

            <!-- Timestamp -->
            <div class="message-time">
              {{ formatTime(msg.timestamp) }}
            </div>
          </div>
        </div>

        <!-- Loading indicator -->
        <div v-if="isLoading" class="message assistant">
          <div class="message-avatar">
            <Bot :size="20" />
          </div>
          <div class="message-content">
            <div class="message-bubble loading">
              <Loader2 :size="20" class="spin" />
              <span>{{ t('ai.thinking') }}</span>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Input Area -->
    <div class="input-area">
      <div class="input-wrapper">
        <textarea
          v-model="inputText"
          :placeholder="t('ai.inputPlaceholder')"
          class="message-input"
          rows="1"
          @keydown="handleKeydown"
        />
        <button 
          class="send-btn"
          :disabled="!inputText.trim() || isLoading"
          @click="sendMessage()"
        >
          <Send :size="20" />
        </button>
      </div>
      <div class="input-hint">
        {{ t('ai.inputHint') }}
      </div>
    </div>
  </div>
</template>

<script lang="ts">
// Helper function to format message text with line breaks
function formatMessageText(text: string): string {
  return text
    .replace(/\n/g, '<br>')
    .replace(/\*\*(.*?)\*\*/g, '<strong>$1</strong>')
}

// Helper function to format time
function formatTime(date: Date): string {
  return date.toLocaleTimeString('zh-CN', { 
    hour: '2-digit', 
    minute: '2-digit' 
  })
}
</script>

<style scoped>
.ai-assistant {
  display: flex;
  flex-direction: column;
  height: 100%;
  min-height: 0;
  background: var(--color-bg);
}

/* Messages Container */
.messages-container {
  flex: 1;
  overflow-y: auto;
  padding: 20px;
  scroll-behavior: smooth;
}

.messages-wrapper {
  max-width: 800px;
  margin: 0 auto;
  display: flex;
  flex-direction: column;
  gap: 16px;
}

/* Welcome Section */
.welcome-section {
  text-align: center;
  padding: 40px 20px;
}

.welcome-icon {
  width: 80px;
  height: 80px;
  border-radius: 50%;
  background: linear-gradient(135deg, var(--color-primary), var(--color-accent-purple));
  display: flex;
  align-items: center;
  justify-content: center;
  color: white;
  margin: 0 auto 20px;
}

.welcome-title {
  font-size: 24px;
  font-weight: 600;
  color: var(--color-text);
  margin: 0 0 8px;
}

.welcome-desc {
  font-size: 14px;
  color: var(--color-text-secondary);
  margin: 0 0 24px;
  line-height: 1.6;
}

.quick-questions {
  display: flex;
  flex-wrap: wrap;
  gap: 10px;
  justify-content: center;
}

.quick-btn {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 10px 16px;
  background: var(--color-bg-elevated);
  border: 1px solid var(--color-border);
  border-radius: var(--sketch-radius);
  cursor: pointer;
  transition: all 0.2s;
  font-size: 14px;
  color: var(--color-text);
}

.quick-btn:hover {
  border-color: var(--color-primary);
  background: var(--color-primary-light);
  transform: translateY(-2px);
}

.quick-icon {
  font-size: 18px;
}

/* Messages */
.message {
  display: flex;
  gap: 12px;
  max-width: 85%;
}

.message.user {
  align-self: flex-end;
  flex-direction: row-reverse;
}

.message.assistant {
  align-self: flex-start;
}

.message-avatar {
  width: 36px;
  height: 36px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.message.user .message-avatar {
  background: var(--color-primary);
  color: white;
}

.message.assistant .message-avatar {
  background: var(--color-bg-elevated);
  border: 1px solid var(--color-border);
  color: var(--color-text);
}

.message-content {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.message-bubble {
  padding: 12px 16px;
  border-radius: var(--sketch-radius);
  font-size: 14px;
  line-height: 1.6;
}

.message.user .message-bubble {
  background: var(--color-primary);
  color: white;
  border-bottom-right-radius: 4px;
}

.message.assistant .message-bubble {
  background: var(--color-bg-elevated);
  color: var(--color-text);
  border: 1px solid var(--color-border);
  border-bottom-left-radius: 4px;
}

.message-bubble.loading {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--color-text-secondary);
}

.message-time {
  font-size: 11px;
  color: var(--color-text-secondary);
  padding: 0 4px;
}

.message.user .message-time {
  text-align: right;
}

/* Tool Calls */
.tool-calls {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-top: 8px;
}

.tool-call {
  background: var(--color-bg);
  border: 1px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  overflow: hidden;
}

.tool-call-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
  padding: 8px 12px;
  background: none;
  border: none;
  cursor: pointer;
  font-size: 12px;
  color: var(--color-text-secondary);
  transition: background 0.2s;
}

.tool-call-header:hover {
  background: var(--color-bg-hover);
}

.tool-call-info {
  display: flex;
  align-items: center;
  gap: 6px;
}

.tool-name {
  font-weight: 500;
  color: var(--color-text);
}

.tool-status {
  display: flex;
  align-items: center;
}

.tool-status.success {
  color: var(--color-success);
}

.tool-status.error {
  color: var(--color-error);
}

.tool-duration {
  display: flex;
  align-items: center;
  gap: 4px;
  font-size: 11px;
}

.tool-call-details {
  padding: 12px;
  border-top: 1px solid var(--color-border);
  font-size: 12px;
}

.tool-args,
.tool-result {
  margin-bottom: 8px;
}

.tool-args:last-child,
.tool-result:last-child {
  margin-bottom: 0;
}

.detail-label {
  font-weight: 500;
  color: var(--color-text-secondary);
  display: block;
  margin-bottom: 4px;
}

.tool-call-details pre {
  background: var(--color-bg);
  padding: 8px;
  border-radius: 4px;
  overflow-x: auto;
  margin: 0;
  font-family: monospace;
  font-size: 11px;
  line-height: 1.4;
  max-height: 150px;
}

/* Input Area */
.input-area {
  padding: 16px 20px;
  background: var(--color-bg-elevated);
  border-top: 1px solid var(--color-border);
}

.input-wrapper {
  max-width: 800px;
  margin: 0 auto;
  display: flex;
  gap: 10px;
  align-items: flex-end;
}

.message-input {
  flex: 1;
  padding: 12px 16px;
  background: var(--color-bg);
  border: 1px solid var(--color-border);
  border-radius: var(--sketch-radius);
  font-size: 14px;
  color: var(--color-text);
  resize: none;
  min-height: 44px;
  max-height: 120px;
  line-height: 1.5;
  font-family: inherit;
  transition: border-color 0.2s;
}

.message-input:focus {
  outline: none;
  border-color: var(--color-primary);
}

.message-input::placeholder {
  color: var(--color-text-secondary);
}

.send-btn {
  width: 44px;
  height: 44px;
  background: var(--color-primary);
  border: none;
  border-radius: var(--sketch-radius);
  color: white;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.2s;
  flex-shrink: 0;
}

.send-btn:hover:not(:disabled) {
  background: var(--color-primary-dark);
  transform: translateY(-2px);
}

.send-btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.input-hint {
  max-width: 800px;
  margin: 8px auto 0;
  font-size: 11px;
  color: var(--color-text-secondary);
  text-align: center;
}

/* Animations */
@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

.spin {
  animation: spin 1s linear infinite;
}

/* Mobile Responsive */
@media (max-width: 768px) {
  .messages-container {
    padding: 16px;
  }
  
  .message {
    max-width: 90%;
  }
  
  .welcome-section {
    padding: 20px 10px;
  }
  
  .welcome-title {
    font-size: 20px;
  }
  
  .quick-questions {
    flex-direction: column;
    align-items: stretch;
  }
  
  .input-area {
    padding: 12px 16px;
  }
}
</style>
