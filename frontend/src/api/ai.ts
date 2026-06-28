/**
 * AI API Client - 对接后端 AI 聊天端点
 */

import client from './client'

export interface ChatMessage {
  id: string
  role: 'user' | 'assistant' | 'tool'
  content: string
  toolCalls?: ToolCall[]
  timestamp: Date
}

export interface ToolCall {
  name: string
  arguments: Record<string, any>
  result: any
  status: 'success' | 'error'
  duration: number
}

export interface ChatResponse {
  content: string
  tool_calls: ToolCall[]
}

/**
 * 发送聊天消息到 AI 助手
 * @param messages 聊天历史
 * @param petId 可选的宠物ID上下文
 * @returns AI 回复 + 工具调用记录
 */
export async function sendChatMessage(
  messages: { role: string; content: string }[],
  petId?: string
): Promise<ChatResponse> {
  const response = await client.post('/ai-chat/chat', {
    messages,
    pet_id: petId,
  })
  return response as unknown as ChatResponse
}

/**
 * 健康检查
 */
export async function checkAiHealth(): Promise<boolean> {
  try {
    const response = await client.get('/ai-chat/chat/health')
    return (response as any).status === 'ok'
  } catch {
    return false
  }
}

/**
 * 生成唯一消息ID
 */
export function generateMessageId(): string {
  return `msg-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
}

/**
 * 格式化工具调用结果为可读文本
 */
export function formatToolResult(toolCall: ToolCall): string {
  try {
    const result = typeof toolCall.result === 'string' 
      ? JSON.parse(toolCall.result) 
      : toolCall.result
    
    if (result.error) {
      return `错误: ${result.error}`
    }
    
    // 根据工具类型格式化结果
    switch (toolCall.name) {
      case 'list_pets':
        if (Array.isArray(result)) {
          return `找到 ${result.length} 只宠物`
        }
        return '查询完成'
      
      case 'list_weights':
      case 'list_expenses':
      case 'list_events':
        if (Array.isArray(result)) {
          return `找到 ${result.length} 条记录`
        }
        return '查询完成'
      
      case 'get_pet_stats':
        return `统计: ${JSON.stringify(result)}`
      
      case 'create_weight':
      case 'create_expense':
      case 'create_event':
        return result.success ? '创建成功' : '创建失败'
      
      default:
        return '执行完成'
    }
  } catch {
    return '执行完成'
  }
}
