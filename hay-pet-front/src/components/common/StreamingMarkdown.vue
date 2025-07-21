<template>
  <article class="streaming-markdown">


    <div class="markdown-content" ref="markdownContainer" v-html="renderedMarkdown"></div>
    <footer v-if="showControls" class="controls">
      <el-button
        v-if="isStreaming"
        @click="stopStreaming"
        type="danger"
        size="small"
      >
        停止生成
      </el-button>
      <el-button
        v-if="!isStreaming && displayText"
        @click="copyText"
        size="small"
      >
        复制内容
      </el-button>
      <el-button
        v-if="!isStreaming && displayText"
        @click="copyMarkdown"
        size="small"
      >
        复制Markdown
      </el-button>
    </footer>
  </article>
</template>

<script setup>
import { ref, computed, nextTick, watch, onMounted, onUnmounted } from 'vue';
import { ElMessage } from 'element-plus';
import MarkdownIt from 'markdown-it';

// Props
const props = defineProps({
  // 是否显示控制按钮
  showControls: {
    type: Boolean,
    default: true
  },
  // 打字速度（毫秒）
  typingSpeed: {
    type: Number,
    default: 0
  },
  // 初始文本
  initialText: {
    type: String,
    default: ''
  },
  // 是否启用流式渲染
  enableStreaming: {
    type: Boolean,
    default: true
  }
});

// Emits
const emit = defineEmits(['start', 'chunk', 'complete', 'error', 'stop']);

// 响应式数据
const displayText = ref(props.initialText);
const isStreaming = ref(false);
const markdownContainer = ref(null);
const abortController = ref(null);

// Markdown渲染器实例
let markdownRenderer = null;

// 初始化Markdown渲染器
const initMarkdownRenderer = () => {
  try {
    markdownRenderer = new MarkdownIt({
      html: true,        // 允许HTML标签
      linkify: true,     // 自动识别链接
      typographer: true, // 启用排版功能
      breaks: true       // 将换行符转换为<br>
    });

    // 确保表格插件已启用（markdown-it默认包含）
    console.log('StreamingMarkdown - 渲染器初始化成功');
  } catch (error) {
    console.error('StreamingMarkdown - 渲染器初始化失败:', error);
    markdownRenderer = null;
  }
};

// 预处理Markdown内容，优化AI生成的格式
const preprocessMarkdown = (text) => {
  if (!text) return text;

  // 处理AI可能生成的伪图表代码块，转换为更好的格式
  let processed = text;

  // 将包含数据的代码块转换为列表或表格
  processed = processed.replace(/```\s*\n([^`]*(?:占比|百分比|¥|\%)[^`]*)\n```/g, (match, content) => {
    // 如果代码块包含数据信息，转换为列表
    const lines = content.trim().split('\n');
    if (lines.length > 1) {
      return lines.map(line => line.trim() ? `- ${line.trim()}` : '').filter(Boolean).join('\n');
    }
    return content;
  });

  return processed;
};

// 计算属性 - 渲染后的Markdown
const renderedMarkdown = computed(() => {

  // 如果没有内容，返回空的占位符
  if (!displayText.value || displayText.value.trim().length === 0) {
    return '<div style="min-height: 20px;"></div>';
  }

  // 尝试使用markdown渲染器
  if (markdownRenderer) {
    try {
      // 预处理内容
      const processedText = preprocessMarkdown(displayText.value);
      return markdownRenderer.render(processedText);
    } catch (error) {
      console.error('Markdown渲染错误:', error);
      // 渲染失败，显示原始内容
      return '<pre style="white-space: pre-wrap; font-family: inherit;">' +
             displayText.value.replace(/</g, '&lt;').replace(/>/g, '&gt;') +
             '</pre>';
    }
  } else {
    // 渲染器未初始化，显示原始文本
    return '<pre style="white-space: pre-wrap; font-family: inherit;">' +
           displayText.value.replace(/</g, '&lt;').replace(/>/g, '&gt;') +
           '</pre>';
  }
});

// 方法
const addTextChunk = async (chunk) => {
  // 如果打字速度为0，直接添加整个chunk
  if (props.typingSpeed === 0) {
    displayText.value += chunk;
    return;
  }

  // 否则逐字添加
  const chars = chunk.split('');

  for (const char of chars) {
    if (abortController.value?.signal.aborted) {
      break;
    }

    displayText.value += char;

    // 控制打字速度
    if (props.typingSpeed > 0) {
      await new Promise(resolve => setTimeout(resolve, props.typingSpeed));
    }
  }
};

const stopStreaming = () => {
  if (abortController.value) {
    abortController.value.abort();
    isStreaming.value = false;
    emit('stop');
  }
};

const copyText = async () => {
  try {
    // 复制渲染后的纯文本内容
    const tempDiv = document.createElement('div');
    tempDiv.innerHTML = renderedMarkdown.value;
    const plainText = tempDiv.textContent || tempDiv.innerText || '';
    
    await navigator.clipboard.writeText(plainText);
    ElMessage.success('内容已复制到剪贴板');
  } catch (error) {
    ElMessage.error('复制失败');
  }
};

const copyMarkdown = async () => {
  try {
    // 复制原始Markdown文本
    await navigator.clipboard.writeText(displayText.value);
    ElMessage.success('Markdown已复制到剪贴板');
  } catch (error) {
    ElMessage.error('复制失败');
  }
};



const clearText = () => {
  displayText.value = '';
};

const setText = (text) => {
  displayText.value = text;
};

// 监听器 - 实现真正的流式显示
watch(() => props.initialText, (newText, oldText) => {
  if (!newText) {
    displayText.value = '';
    return;
  }

  // 对于流式显示，直接设置文本内容，不需要逐字动画
  // 因为流式数据本身就是逐步到达的
  if (props.typingSpeed === 0) {
    displayText.value = newText;

    // 不在这里触发complete事件，因为这是流式内容更新
    // complete事件应该由父组件在确认分析真正完成时触发
  } else {
    // 如果设置了打字速度，则使用逐字显示
    if (newText.length > displayText.value.length) {
      const newChunk = newText.slice(displayText.value.length);
      addTextChunk(newChunk);
    } else if (newText !== displayText.value) {
      displayText.value = newText;

      // 触发complete事件 - 同样检查是否是完整内容
      const isCompleteContent = newText.length > 300 &&
                               (newText.includes('分析') || newText.includes('建议') || newText.includes('总结') ||
                                newText.includes('##') || newText.includes('**') || newText.includes('•'));

      if (isCompleteContent) {
        setTimeout(() => {
          emit('complete', newText);
        }, 1000);
      }
    }
  }
}, { immediate: true });

// 立即初始化渲染器，不等待mounted
initMarkdownRenderer();

// 生命周期
onMounted(() => {
  // 确保渲染器已初始化
  if (!markdownRenderer) {
    initMarkdownRenderer();
  }
});

// 暴露方法
defineExpose({
  stopStreaming,
  clearText,
  setText,
  isStreaming: computed(() => isStreaming.value),
  text: computed(() => displayText.value),
  renderedHtml: computed(() => renderedMarkdown.value)
});
</script>

<style scoped>
/* 自定义字体定义 */
@font-face {
  font-family: 'YouSheYuFeiTeJianKangTi';
  src: url('/YouSheYuFeiTeJianKangTi-2.ttf') format('truetype');
  font-weight: normal;
  font-style: normal;
  font-display: swap;
}

.streaming-markdown {
  width: 100%;
}

.markdown-content {
  padding: 20px;
  background: #fff;
  border-radius: 8px;
  border: 1px solid #e9ecef;
  font-family: 'YouSheYuFeiTeJianKangTi', -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
  line-height: 1.6;
  word-wrap: break-word;
}

/* Markdown样式 - 彩色可爱风格 */
.markdown-content :deep(h1),
.markdown-content :deep(h1) * {
  color: #e74c3c !important;
  font-size: 24px;
  font-weight: 600;
  margin: 24px 0 16px 0;
  padding-bottom: 8px;
  border-bottom: 3px solid #e74c3c;
  text-shadow: 0 1px 2px rgba(231, 76, 60, 0.3);
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #e74c3c !important;
  background-clip: unset !important;
}

.markdown-content :deep(h2),
.markdown-content :deep(h2) * {
  color: #3498db !important;
  font-size: 20px;
  font-weight: 600;
  margin: 20px 0 12px 0;
  padding-left: 12px;
  border-left: 4px solid #3498db;
  text-shadow: 0 1px 2px rgba(52, 152, 219, 0.3);
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #3498db !important;
  background-clip: unset !important;
}

.markdown-content :deep(h3),
.markdown-content :deep(h3) * {
  color: #27ae60 !important;
  font-size: 18px;
  font-weight: 600;
  margin: 16px 0 8px 0;
  text-shadow: 0 1px 2px rgba(39, 174, 96, 0.3);
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #27ae60 !important;
  background-clip: unset !important;
}

.markdown-content :deep(h4),
.markdown-content :deep(h4) * {
  color: #9b59b6 !important;
  font-size: 16px;
  font-weight: 600;
  margin: 12px 0 6px 0;
  text-shadow: 0 1px 2px rgba(155, 89, 182, 0.3);
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #9b59b6 !important;
  background-clip: unset !important;
}

.markdown-content :deep(h5),
.markdown-content :deep(h5) * {
  color: #f39c12 !important;
  font-size: 15px;
  font-weight: 600;
  margin: 10px 0 6px 0;
  text-shadow: 0 1px 2px rgba(243, 156, 18, 0.3);
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #f39c12 !important;
  background-clip: unset !important;
}

.markdown-content :deep(h6),
.markdown-content :deep(h6) * {
  color: #e67e22 !important;
  font-size: 14px;
  font-weight: 600;
  margin: 8px 0 4px 0;
  text-shadow: 0 1px 2px rgba(230, 126, 34, 0.3);
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #e67e22 !important;
  background-clip: unset !important;
}

.markdown-content :deep(p) {
  margin: 8px 0;
  color: #2c3e50;
}

.markdown-content :deep(ul), 
.markdown-content :deep(ol) {
  margin: 8px 0;
  padding-left: 24px;
}

.markdown-content :deep(li) {
  margin: 4px 0;
  color: #2c3e50;
}

.markdown-content :deep(strong) {
  color: #e74c3c !important;
  font-weight: 600;
  text-shadow: 0 1px 1px rgba(231, 76, 60, 0.2);
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #e74c3c !important;
  background-clip: unset !important;
}

.markdown-content :deep(em) {
  color: #8e44ad !important;
  font-style: italic;
  text-shadow: 0 1px 1px rgba(142, 68, 173, 0.2);
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #8e44ad !important;
  background-clip: unset !important;
}

/* 新增格式支持 */
.markdown-content :deep(u) {
  color: #16a085;
  text-decoration: underline;
  text-decoration-color: #16a085;
  text-decoration-thickness: 2px;
  text-underline-offset: 2px;
}

.markdown-content :deep(del),
.markdown-content :deep(s) {
  color: #95a5a6;
  text-decoration: line-through;
  text-decoration-color: #e74c3c;
  text-decoration-thickness: 2px;
}

.markdown-content :deep(mark) {
  background: linear-gradient(135deg, #f1c40f, #f39c12);
  color: #2c3e50;
  padding: 2px 4px;
  border-radius: 3px;
  font-weight: 500;
}

.markdown-content :deep(code) {
  background: #f8f9fa;
  padding: 2px 6px;
  border-radius: 4px;
  font-family: 'Courier New', monospace;
  font-size: 14px;
  color: #e74c3c;
}

.markdown-content :deep(pre) {
  background: #f8f9fa;
  padding: 12px;
  border-radius: 6px;
  border-left: 4px solid #3498db;
  overflow-x: auto;
  margin: 12px 0;
}

.markdown-content :deep(blockquote) {
  background: #f8f9fa;
  border-left: 4px solid #95a5a6;
  margin: 12px 0;
  padding: 12px 16px;
  color: #7f8c8d;
  font-style: italic;
}

.markdown-content :deep(table) {
  width: 100%;
  border-collapse: collapse;
  margin: 12px 0;
}

.markdown-content :deep(th),
.markdown-content :deep(td) {
  border: 1px solid #ddd;
  padding: 8px 12px;
  text-align: left;
}

.markdown-content :deep(th) {
  background: #f8f9fa;
  font-weight: 600;
  color: #2c3e50;
}

.controls {
  margin-top: 12px;
  display: flex;
  gap: 8px;
  justify-content: flex-end;
}
</style>
