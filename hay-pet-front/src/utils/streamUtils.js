/**
 * 流式处理工具
 * 提供更好的流式数据处理和实时显示功能
 */

/**
 * 处理SSE流式响应
 * @param {Response} response - fetch响应对象
 * @param {Function} onChunk - 接收到数据块时的回调
 * @param {Function} onError - 错误处理回调
 * @param {Function} onComplete - 完成时的回调
 */
export async function processSSEStream(response, onChunk, onError, onComplete) {
  if (!response.ok) {
    throw new Error(`HTTP ${response.status}: ${response.statusText}`);
  }

  const reader = response.body.getReader();
  const decoder = new TextDecoder();
  let buffer = '';
  let chunkCount = 0;
  const startTime = Date.now();

  try {
    while (true) {
      const { done, value } = await reader.read();
      
      if (done) {
        console.log(`流式处理完成，共处理 ${chunkCount} 个数据块，耗时 ${Date.now() - startTime}ms`);
        if (onComplete) onComplete();
        break;
      }

      // 解码数据并累积到缓冲区
      buffer += decoder.decode(value, { stream: true });
      
      // 按行处理数据
      const lines = buffer.split('\n');
      buffer = lines.pop() || ''; // 保留最后一行（可能不完整）

      for (const line of lines) {
        const trimmedLine = line.trim();
        if (!trimmedLine) continue;

        if (trimmedLine.startsWith('data: ')) {
          const data = trimmedLine.slice(6);
          
          if (data === '[DONE]') {
            console.log('收到流式结束标记');
            if (onComplete) onComplete();
            return;
          }

          try {
            const parsed = JSON.parse(data);
            const content = parsed.choices?.[0]?.delta?.content;
            
            if (content) {
              chunkCount++;
              
              // 第一个数据块的特殊处理
              if (chunkCount === 1) {
                console.log(`收到第一个数据块 (${Date.now() - startTime}ms):`, content.substring(0, 20));
              }
              
              if (onChunk) {
                onChunk(content, chunkCount);
              }
            }
          } catch (e) {
            console.warn('解析SSE数据失败:', data, e);
            if (onError) onError(e);
          }
        }
      }
    }

    // 处理剩余的缓冲区内容
    if (buffer.trim()) {
      const trimmedLine = buffer.trim();
      if (trimmedLine.startsWith('data: ')) {
        const data = trimmedLine.slice(6);
        if (data !== '[DONE]') {
          try {
            const parsed = JSON.parse(data);
            const content = parsed.choices?.[0]?.delta?.content;
            if (content && onChunk) {
              onChunk(content, ++chunkCount);
            }
          } catch (e) {
            console.warn('解析最后的SSE数据失败:', data, e);
            if (onError) onError(e);
          }
        }
      }
    }

  } catch (error) {
    console.error('流式处理错误:', error);
    if (onError) onError(error);
    throw error;
  } finally {
    reader.releaseLock();
  }
}

/**
 * 创建流式AI请求
 * @param {string} url - API端点
 * @param {Object} requestBody - 请求体
 * @param {Object} headers - 请求头
 * @param {Function} onChunk - 数据块回调
 * @param {Function} onError - 错误回调
 * @param {Function} onComplete - 完成回调
 */
export async function createStreamingRequest(url, requestBody, headers, onChunk, onError, onComplete) {
  console.log('开始流式请求:', url);
  
  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        ...headers
      },
      body: JSON.stringify({
        ...requestBody,
        stream: true
      })
    });

    await processSSEStream(response, onChunk, onError, onComplete);
    
  } catch (error) {
    console.error('流式请求失败:', error);
    if (onError) onError(error);
    throw error;
  }
}

/**
 * 实时文本累积器
 * 用于管理流式文本的累积和显示
 */
export class StreamingTextAccumulator {
  constructor(onUpdate, onComplete) {
    this.content = '';
    this.chunkCount = 0;
    this.startTime = Date.now();
    this.onUpdate = onUpdate;
    this.onComplete = onComplete;
  }

  addChunk(chunk) {
    this.chunkCount++;
    this.content += chunk;
    
    // 立即更新显示
    if (this.onUpdate) {
      this.onUpdate(this.content, this.chunkCount);
    }
    
    // 第一个chunk的特殊处理
    if (this.chunkCount === 1) {
      const firstChunkTime = Date.now() - this.startTime;
      console.log(`首次内容更新 (${firstChunkTime}ms):`, chunk.substring(0, 30));
    }
  }

  complete() {
    const totalTime = Date.now() - this.startTime;
    console.log(`流式文本完成，共 ${this.chunkCount} 个块，总长度 ${this.content.length} 字符，耗时 ${totalTime}ms`);
    
    if (this.onComplete) {
      this.onComplete(this.content, this.chunkCount, totalTime);
    }
  }

  reset() {
    this.content = '';
    this.chunkCount = 0;
    this.startTime = Date.now();
  }

  getContent() {
    return this.content;
  }

  getStats() {
    return {
      chunkCount: this.chunkCount,
      contentLength: this.content.length,
      elapsedTime: Date.now() - this.startTime
    };
  }
}
