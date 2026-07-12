import { afterEach, describe, expect, it, vi } from 'vitest'
import { streamChatMessage } from './ai'

afterEach(() => vi.unstubAllGlobals())

describe('streamChatMessage', () => {
  it('applies SSE deltas and preserves tool call details', async () => {
    const encoder = new TextEncoder()
    const sse = [
      'event: meta\ndata: {"mode":"real_local","tool_calls":[{"name":"get_pet_account_context","arguments":{"pet_id":"pet-1"},"result":{"counts":{"weights":1}},"status":"success","duration":3}]}\n\n',
      'event: delta\ndata: {"content":"小绿"}\n\n',
      'event: delta\ndata: {"content":" 43g"}\n\n',
      'event: done\ndata: {"content":"小绿 43g","tool_calls":[{"name":"get_pet_account_context","arguments":{"pet_id":"pet-1"},"result":{"counts":{"weights":1}},"status":"success","duration":3}]}\n\n',
    ]
    vi.stubGlobal('fetch', vi.fn(async () => new Response(
      new ReadableStream({
        start(controller) {
          sse.forEach(chunk => controller.enqueue(encoder.encode(chunk)))
          controller.close()
        },
      }),
      { status: 200, headers: { 'content-type': 'text/event-stream' } },
    )))
    const deltas: string[] = []
    let toolName = ''
    const result = await streamChatMessage(
      [{ role: 'user', content: '健康总结' }],
      'pet-1',
      {
        onDelta: chunk => deltas.push(chunk),
        onMeta: meta => { toolName = meta.tool_calls?.[0]?.name || '' },
      },
    )
    expect(deltas).toEqual(['小绿', ' 43g'])
    expect(toolName).toBe('get_pet_account_context')
    expect(result.content).toBe('小绿 43g')
    expect(result.tool_calls[0].result.counts.weights).toBe(1)
  })
})
