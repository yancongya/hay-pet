<template>
  <article class="streaming-text">
    <div class="text-content" ref="textContainer">
      <span v-html="displayText"></span>
      <span v-if="isStreaming" class="cursor">|</span>
    </div>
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
    </footer>
  </article>
</template>

<script setup>
import { ref, computed, nextTick, watch } from 'vue';
import { ElMessage } from 'element-plus';

// Props
const props = defineProps({
  // 流式文本生成器
  textGenerator: {
    type: Function,
    default: null
  },
  // 是否显示控制按钮
  showControls: {
    type: Boolean,
    default: true
  },
  // 打字速度（毫秒）
  typingSpeed: {
    type: Number,
    default: 30
  },
  // 是否自动开始
  autoStart: {
    type: Boolean,
    default: false
  },
  // 初始文本
  initialText: {
    type: String,
    default: ''
  }
});

// Emits
const emit = defineEmits(['start', 'chunk', 'complete', 'error', 'stop']);

// 响应式数据
const displayText = ref(props.initialText);
const isStreaming = ref(false);
const textContainer = ref(null);
const abortController = ref(null);

// 计算属性
const formattedText = computed(() => {
  return displayText.value.replace(/\n/g, '<br>');
});

// 方法
const startStreaming = async () => {
  if (!props.textGenerator || isStreaming.value) return;

  isStreaming.value = true;
  displayText.value = '';
  abortController.value = new AbortController();
  
  emit('start');

  try {
    const generator = props.textGenerator();
    
    for await (const chunk of generator) {
      if (abortController.value?.signal.aborted) {
        break;
      }
      
      // 逐字添加文本
      await addTextChunk(chunk);
      emit('chunk', chunk);
    }
    
    if (!abortController.value?.signal.aborted) {
      emit('complete', displayText.value);
    }
  } catch (error) {
    console.error('流式输出错误:', error);
    emit('error', error);
    ElMessage.error(`生成失败: ${error.message}`);
  } finally {
    isStreaming.value = false;
    abortController.value = null;
  }
};

const addTextChunk = async (chunk) => {
  // 如果打字速度为0，直接添加整个chunk
  if (props.typingSpeed === 0) {
    displayText.value += chunk;
    await nextTick();
    scrollToBottom();
    return;
  }

  // 否则逐字添加
  const chars = chunk.split('');

  for (const char of chars) {
    if (abortController.value?.signal.aborted) {
      break;
    }

    displayText.value += char;

    // 滚动到底部
    await nextTick();
    scrollToBottom();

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
    await navigator.clipboard.writeText(displayText.value);
    ElMessage.success('内容已复制到剪贴板');
  } catch (error) {
    ElMessage.error('复制失败');
  }
};

const scrollToBottom = () => {
  if (textContainer.value) {
    textContainer.value.scrollTop = textContainer.value.scrollHeight;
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
    // 滚动到底部
    nextTick(() => scrollToBottom());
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

// 生命周期
if (props.autoStart && props.textGenerator) {
  startStreaming();
}

// 暴露方法
defineExpose({
  startStreaming,
  stopStreaming,
  clearText,
  setText,
  isStreaming: computed(() => isStreaming.value),
  text: computed(() => displayText.value)
});
</script>

<style scoped>
.streaming-text {
  width: 100%;
}

.text-content {
  min-height: 100px;
  max-height: 400px;
  overflow-y: auto;
  padding: 16px;
  background: #f8f9fa;
  border-radius: 8px;
  border: 1px solid #e9ecef;
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
  line-height: 1.6;
  white-space: pre-wrap;
  word-wrap: break-word;
}

.cursor {
  animation: blink 1s infinite;
  color: var(--el-color-primary);
  font-weight: bold;
}

@keyframes blink {
  0%, 50% { opacity: 1; }
  51%, 100% { opacity: 0; }
}

.controls {
  margin-top: 12px;
  display: flex;
  gap: 8px;
  justify-content: flex-end;
}
</style>
