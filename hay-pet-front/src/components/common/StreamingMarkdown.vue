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
import { ref, computed, nextTick, watch, onMounted } from 'vue';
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
  } catch (error) {
    console.error('StreamingMarkdown - 渲染器初始化失败:', error);
    markdownRenderer = null;
  }
};

// 计算属性 - 渲染后的Markdown
const renderedMarkdown = computed(() => {

  // 始终显示一些内容，即使是空的
  if (!displayText.value || displayText.value.trim().length === 0) {
    return '<div style="color: #999; text-align: center; padding: 40px; background: #f8f9fa; border-radius: 8px; border: 2px dashed #ddd;"><p>🤖 AI正在分析中...</p><p style="font-size: 14px; margin-top: 10px;">请稍候，分析结果将在此处显示</p></div>';
  }

  // 尝试使用markdown渲染器
  if (markdownRenderer) {
    try {
      return markdownRenderer.render(displayText.value);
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
  } else {
    // 如果设置了打字速度，则使用逐字显示
    if (newText.length > displayText.value.length) {
      const newChunk = newText.slice(displayText.value.length);
      addTextChunk(newChunk);
    } else if (newText !== displayText.value) {
      displayText.value = newText;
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
.streaming-markdown {
  width: 100%;
}

.markdown-content {
  padding: 20px;
  background: #fff;
  border-radius: 8px;
  border: 1px solid #e9ecef;
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
  line-height: 1.6;
  word-wrap: break-word;
}

/* Markdown样式 - 医疗报告风格 */
.markdown-content :deep(h1) {
  color: #2c3e50;
  font-size: 24px;
  font-weight: 600;
  margin: 24px 0 16px 0;
  padding-bottom: 8px;
  border-bottom: 2px solid #3498db;
}

.markdown-content :deep(h2) {
  color: #34495e;
  font-size: 20px;
  font-weight: 600;
  margin: 20px 0 12px 0;
  padding-left: 12px;
  border-left: 4px solid #3498db;
}

.markdown-content :deep(h3) {
  color: #34495e;
  font-size: 18px;
  font-weight: 600;
  margin: 16px 0 8px 0;
}

.markdown-content :deep(h4) {
  color: #34495e;
  font-size: 16px;
  font-weight: 600;
  margin: 12px 0 6px 0;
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
  color: #e74c3c;
  font-weight: 600;
}

.markdown-content :deep(em) {
  color: #8e44ad;
  font-style: italic;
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
