<script setup lang="ts">
import { ref, type Component } from 'vue'
import { Pencil, Trash2, Image as ImageIcon } from 'lucide-vue-next'

interface Props {
  icon?: Component
  iconColor?: string
  title: string
  subtitle?: string
  value?: string | number
  valueColor?: string
  editable?: boolean
  deletable?: boolean
  images?: string[]
}

withDefaults(defineProps<Props>(), {
  iconColor: '#ff8c42',
  editable: true,
  deletable: true,
  images: () => [],
})

const emit = defineEmits<{
  edit: []
  delete: []
}>()

// 图片预览
const previewVisible = ref(false)
const previewUrl = ref('')

function handlePreviewImage(url: string) {
  previewUrl.value = url
  previewVisible.value = true
}
</script>

<template>
  <div class="record-row al-icon-wrapper">
    <div class="record-icon" :style="{ background: iconColor + '15' }">
      <component v-if="icon" :is="icon" :size="18" :stroke-width="2" class="icon-component" :style="{ color: iconColor }" />
    </div>

    <div class="record-content">
      <span class="record-title">{{ title }}</span>
      <span v-if="subtitle" class="record-subtitle">{{ subtitle }}</span>
    </div>

    <!-- 图片缩略图（行内） -->
    <div v-if="images && images.length > 0" class="record-images">
      <div
        v-for="(url, index) in images.slice(0, 2)"
        :key="index"
        class="image-thumb"
        @click.stop="handlePreviewImage(url)"
      >
        <img :src="url" :alt="`图片 ${index + 1}`" />
      </div>
      <span v-if="images.length > 2" class="image-more">+{{ images.length - 2 }}</span>
    </div>

    <div v-if="value !== undefined" class="record-value" :style="{ color: valueColor }">
      {{ value }}
    </div>

    <div class="record-actions">
      <button v-if="editable" type="button" class="action-btn edit-btn" @click.stop="emit('edit')">
        <Pencil :size="12" />
      </button>
      <button v-if="deletable" type="button" class="action-btn delete-btn" @click.stop="emit('delete')">
        <Trash2 :size="12" />
      </button>
    </div>

    <!-- 图片预览弹窗 -->
    <a-modal
      v-model:open="previewVisible"
      :footer="null"
      :width="400"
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
.record-row {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  background: white;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  transition: all var(--duration-normal) var(--ease-bounce);
  cursor: pointer;
  box-shadow: 1px 1px 0 rgba(255, 140, 66, 0.08);
  font-family: var(--font-handwrite);
  height: 52px;
}

.record-row:hover {
  border-color: var(--color-primary);
  transform: translateX(2px);
  box-shadow: var(--sketch-shadow);
}

.record-row:active {
  transform: translateX(1px);
}

.record-icon {
  width: 36px;
  height: 36px;
  border-radius: 10px;
  display: flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  transition: transform var(--duration-fast) var(--ease-bounce);
}

.record-row:hover .record-icon {
  transform: scale(1.08) rotate(-5deg);
}

.record-content {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 1px;
  overflow: hidden;
}

.record-title {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.record-subtitle {
  font-size: 12px;
  color: var(--color-text-tertiary);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.record-images {
  display: flex;
  align-items: center;
  gap: 4px;
  flex-shrink: 0;
}

.image-thumb {
  width: 28px;
  height: 28px;
  border-radius: 6px;
  overflow: hidden;
  border: 1px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
}

.image-thumb:hover {
  border-color: var(--color-primary);
  transform: scale(1.1);
}

.image-thumb img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.image-more {
  font-size: 10px;
  color: var(--color-text-tertiary);
  font-weight: 600;
  padding: 2px 4px;
  background: var(--color-bg-warm);
  border-radius: 4px;
}

.record-value {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  flex-shrink: 0;
}

.record-actions {
  display: flex;
  gap: 2px;
  opacity: 0;
  transition: all var(--duration-fast);
  transform: translateX(8px);
  flex-shrink: 0;
}

.record-row:hover .record-actions {
  opacity: 1;
  transform: translateX(0);
}

.action-btn {
  width: 26px;
  height: 26px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all var(--duration-fast) var(--ease-bounce);
  border: 1px solid currentColor;
  background: transparent;
  cursor: pointer;
}

.edit-btn {
  color: var(--color-info);
}

.edit-btn:hover {
  background: var(--color-info-bg);
  transform: scale(1.1) rotate(-3deg);
}

.delete-btn {
  color: var(--color-error);
}

.delete-btn:hover {
  background: var(--color-error-bg);
  transform: scale(1.1) rotate(3deg);
}
</style>
