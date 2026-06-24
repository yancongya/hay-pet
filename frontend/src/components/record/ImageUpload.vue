<script setup lang="ts">
import { ref, watch } from 'vue'
import { Plus, Trash2, Eye } from 'lucide-vue-next'
import { message, Modal } from 'ant-design-vue'

interface Props {
  /** 已有的图片 URL 列表 */
  modelValue?: string[]
  /** 最大图片数量 */
  maxCount?: number
  /** 是否禁用 */
  disabled?: boolean
}

const props = withDefaults(defineProps<Props>(), {
  modelValue: () => [],
  maxCount: 3,
  disabled: false,
})

const emit = defineEmits<{
  'update:modelValue': [value: string[]]
}>()

const fileList = ref<string[]>([...props.modelValue])
const previewVisible = ref(false)
const previewUrl = ref('')
const fileInputRef = ref<HTMLInputElement>()

// 同步外部值
watch(() => props.modelValue, (val) => {
  if (JSON.stringify(val) !== JSON.stringify(fileList.value)) {
    fileList.value = [...(val || [])]
  }
})

// 同步内部值到外部
watch(fileList, (val) => {
  emit('update:modelValue', [...val])
}, { deep: true })

// 触发文件选择
function triggerUpload() {
  fileInputRef.value?.click()
}

// 处理文件选择
function handleFileChange(event: Event) {
  const input = event.target as HTMLInputElement
  const files = input.files
  if (!files) return

  for (let i = 0; i < files.length; i++) {
    if (fileList.value.length >= props.maxCount) {
      message.warning(`最多上传 ${props.maxCount} 张图片`)
      break
    }

    const file = files[i]
    if (!file.type.startsWith('image/')) {
      message.warning('只能上传图片文件')
      continue
    }

    // 检查文件大小 (最大 5MB)
    if (file.size > 5 * 1024 * 1024) {
      message.warning('图片大小不能超过 5MB')
      continue
    }

    // 创建预览 URL (演示模式)
    const url = URL.createObjectURL(file)
    fileList.value.push(url)
  }

  // 清空 input
  input.value = ''
}

// 删除图片
function handleDelete(index: number) {
  Modal.confirm({
    title: '确认删除',
    content: '确定要删除这张图片吗？',
    okText: '删除',
    okType: 'danger',
    cancelText: '取消',
    onOk() {
      const url = fileList.value[index]
      // 释放 blob URL
      if (url.startsWith('blob:')) {
        URL.revokeObjectURL(url)
      }
      fileList.value.splice(index, 1)
    },
  })
}

// 预览图片
function handlePreview(url: string) {
  previewUrl.value = url
  previewVisible.value = true
}

// 是否可以继续添加
const canAdd = ref(true)
watch(() => fileList.value.length, (val) => {
  canAdd.value = val < props.maxCount
})
</script>

<template>
  <div class="image-upload">
    <!-- 已选图片列表 -->
    <div class="image-list">
      <div
        v-for="(url, index) in fileList"
        :key="index"
        class="image-item"
      >
        <img :src="url" :alt="`图片 ${index + 1}`" class="image-preview" />
        <div class="image-actions">
          <button type="button" class="action-btn preview-btn" @click.stop="handlePreview(url)">
            <Eye :size="14" />
          </button>
          <button type="button" class="action-btn delete-btn" @click.stop="handleDelete(index)" :disabled="disabled">
            <Trash2 :size="14" />
          </button>
        </div>
      </div>

      <!-- 添加按钮 -->
      <div
        v-if="canAdd && !disabled"
        class="image-add"
        @click="triggerUpload"
      >
        <Plus class="add-icon" :size="20" />
        <span class="add-text">添加</span>
      </div>
    </div>

    <!-- 提示文字 -->
    <div class="image-hint">
      最多 {{ maxCount }} 张，支持 JPG/PNG/WebP，单张最大 5MB
    </div>

    <!-- 隐藏的文件输入 -->
    <input
      ref="fileInputRef"
      type="file"
      accept="image/jpeg,image/jpg,image/png,image/webp"
      multiple
      style="display: none"
      @change="handleFileChange"
    />

    <!-- 图片预览弹窗 -->
    <a-modal
      v-model:open="previewVisible"
      :footer="null"
      :width="600"
      centered
      class="image-preview-modal"
    >
      <template #title>
        <span style="font-family: var(--font-handwrite);">图片预览</span>
      </template>
      <img :src="previewUrl" style="width: 100%; border-radius: var(--sketch-radius-sm);" alt="预览" />
    </a-modal>
  </div>
</template>

<style scoped>
.image-upload {
  display: flex;
  flex-direction: column;
  gap: var(--space-sm);
}

.image-list {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-sm);
}

.image-item {
  position: relative;
  width: 80px;
  height: 80px;
  border-radius: var(--sketch-radius-sm);
  overflow: hidden;
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow);
  transition: all var(--duration-fast) var(--ease-bounce);
}

.image-item:hover {
  border-color: var(--color-primary);
  transform: scale(1.02);
  box-shadow: var(--sketch-shadow-lg);
}

.image-preview {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.image-actions {
  position: absolute;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  background: rgba(0, 0, 0, 0.5);
  opacity: 0;
  transition: opacity var(--duration-fast) var(--ease-out);
  border-radius: var(--sketch-radius-sm);
}

.image-item:hover .image-actions {
  opacity: 1;
}

.action-btn {
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid rgba(255, 255, 255, 0.4);
  background: rgba(255, 255, 255, 0.15);
  color: white;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
}

.action-btn:hover {
  background: rgba(255, 255, 255, 0.3);
  border-color: rgba(255, 255, 255, 0.6);
  transform: scale(1.1);
}

.action-btn:active {
  transform: scale(0.95);
}

.delete-btn:hover {
  background: rgba(239, 68, 68, 0.7);
  border-color: rgba(239, 68, 68, 0.9);
}

.action-btn:disabled {
  opacity: 0.4;
  cursor: not-allowed;
  transform: none;
}

.image-add {
  width: 80px;
  height: 80px;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid var(--color-border);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 4px;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  background: var(--color-bg-warm);
}

.image-add:hover {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
  transform: scale(1.02);
}

.image-add:active {
  transform: scale(0.98);
}

.add-icon {
  color: var(--color-text-tertiary);
  transition: color var(--duration-fast);
}

.image-add:hover .add-icon {
  color: var(--color-primary);
}

.add-text {
  font-size: 11px;
  color: var(--color-text-tertiary);
  font-weight: 500;
}

.image-add:hover .add-text {
  color: var(--color-primary);
}

.image-hint {
  font-size: 12px;
  color: var(--color-text-tertiary);
}
</style>
