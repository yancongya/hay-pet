<script setup lang="ts">
import { ref, type Component } from 'vue'
import { useI18n } from 'vue-i18n'
import { Pencil, Trash2, X } from 'lucide-vue-next'

const { t } = useI18n()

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

// 图片/视频预览
const previewVisible = ref(false)
const previewUrl = ref('')
const previewType = ref<'image' | 'video'>('image')

function handlePreviewMedia(url: string, type: 'image' | 'video' = 'image') {
  previewUrl.value = url
  previewType.value = type
  previewVisible.value = true
}

function isVideo(url: string): boolean {
  return /\.(mp4|webm|ogg)$/i.test(url)
}
</script>

<template>
  <div class="record-row al-icon-wrapper">
    <div class="record-icon" :style="{ '--icon-color': iconColor } as any">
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
        @click.stop="handlePreviewMedia(url, isVideo(url) ? 'video' : 'image')"
      >
        <img v-if="!isVideo(url)" :src="url" :alt="`${t('common.alt.image')} ${index + 1}`" />
        <div v-else class="video-thumb-overlay">
          <svg width="12" height="12" viewBox="0 0 24 24" fill="white"><polygon points="5,3 19,12 5,21" /></svg>
        </div>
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

    <!-- 轻量图片/视频预览 overlay -->
    <Teleport to="body">
      <Transition name="preview">
        <div v-if="previewVisible" class="preview-overlay" @click="previewVisible = false">
          <button type="button" class="preview-close" @click="previewVisible = false">
            <X :size="24" />
          </button>
          <img v-if="previewType === 'image'" :src="previewUrl" class="preview-media" :alt="t('common.alt.preview')" @click.stop />
          <video v-else :src="previewUrl" class="preview-media" controls autoplay @click.stop />
        </div>
      </Transition>
    </Teleport>
  </div>
</template>

<style scoped>
.record-row {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 12px;
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  transition: all var(--duration-normal) var(--ease-bounce);
  cursor: pointer;
  box-shadow: var(--shadow-sm);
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
  background: color-mix(in srgb, var(--icon-color, var(--color-primary)) 15%, transparent);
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

.video-thumb-overlay {
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.5);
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
  min-height: 26px !important;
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

/* 轻量预览 overlay */
.preview-overlay {
  position: fixed;
  inset: 0;
  z-index: 2000;
  display: flex;
  align-items: center;
  justify-content: center;
  background: rgba(0, 0, 0, 0.85);
  backdrop-filter: blur(4px);
  cursor: pointer;
}

.preview-close {
  position: absolute;
  top: 16px;
  right: 16px;
  width: 40px;
  height: 40px;
  min-height: 40px !important;
  border-radius: 50%;
  border: none;
  background: rgba(255, 255, 255, 0.15);
  color: white;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: background 0.2s;
  z-index: 1;
}

.preview-close:hover {
  background: rgba(255, 255, 255, 0.3);
}

.preview-media {
  max-width: 90vw;
  max-height: 85vh;
  border-radius: 8px;
  object-fit: contain;
  cursor: default;
}

.preview-enter-active,
.preview-leave-active {
  transition: opacity 0.2s;
}

.preview-enter-from,
.preview-leave-to {
  opacity: 0;
}
</style>
