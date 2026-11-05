<script setup lang="ts">
import { computed, onBeforeUnmount, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { Plus, Trash2, Eye, X, Film } from 'lucide-vue-next'
import { message, Modal } from 'ant-design-vue'
import { useSettingsStore } from '@/stores/settings'
import { usePetStore } from '@/stores/pet'
import { isDemoMode } from '@/api/client'
import { mediaApi } from '@/api/media'
import MediaDisplay from '@/components/common/MediaDisplay.vue'

const { t } = useI18n()

interface Props {
  modelValue?: string[]
  maxCount?: number
  disabled?: boolean
  context?: 'record' | 'album'
}

const props = withDefaults(defineProps<Props>(), {
  modelValue: () => [],
  maxCount: 3,
  disabled: false,
  context: 'record',
})

const emit = defineEmits<{
  'update:modelValue': [value: string[]]
  busy: [value: boolean]
}>()

const settingsStore = useSettingsStore()
const petStore = usePetStore()
const uploading = ref(false)
const pickedVideos = new Set<string>()
let disposed = false
onBeforeUnmount(() => { disposed = true })
const fileList = ref<string[]>([...props.modelValue])
const previewVisible = ref(false)
const previewUrl = ref('')
const previewType = ref<'image' | 'video'>('image')
const fileInputRef = ref<HTMLInputElement>()

watch(() => props.modelValue, (val) => {
  if (JSON.stringify(val) !== JSON.stringify(fileList.value)) {
    fileList.value = [...(val || [])]
  }
})

watch(fileList, (val) => {
  emit('update:modelValue', [...val])
}, { deep: true })

function triggerUpload() {
  fileInputRef.value?.click()
}

function isVideoFile(file: File): boolean {
  return file.type.startsWith('video/')
}

function isVideoUrl(url: string): boolean {
  return pickedVideos.has(url) || /\.(mp4|webm|ogg|ogv|mov|m4v)(?:[?#].*)?$/i.test(url) || url.startsWith('data:video/')
}

async function handleFileChange(event: Event) {
  const input = event.target as HTMLInputElement
  const files = Array.from(input.files || [])
  input.value = ''
  if (!files.length || props.disabled || uploading.value) return
  const petId = petStore.activePetId
  const token = localStorage.getItem('access_token')
  const demo = isDemoMode()
  if (!demo && !petId) {
    message.warning(t('imageUpload.warning.selectPet'))
    return
  }

  const allowVideo = settingsStore.mediaSettings.allowVideo
  const maxSize = props.context === 'record'
    ? settingsStore.mediaSettings.maxRecordPhotoSize
    : settingsStore.mediaSettings.maxAlbumSize
  const maxVideoSize = settingsStore.mediaSettings.maxVideoSize

  const selected: File[] = []
  for (const file of files) {
    if (fileList.value.length + selected.length >= props.maxCount) {
      message.warning(t('imageUpload.warning.maxFiles', { max: props.maxCount }))
      break
    }

    const isVideo = isVideoFile(file)

    if (isVideo && !allowVideo) {
      message.warning(t('imageUpload.warning.videoNotAllowed'))
      continue
    }

    if (isVideo) {
      if (file.size > maxVideoSize * 1024 * 1024) {
        message.warning(t('imageUpload.warning.videoTooLarge', { max: maxVideoSize }))
        continue
      }
    } else {
      if (!file.type.startsWith('image/')) {
        message.warning(t('imageUpload.warning.unsupportedFileType'))
        continue
      }
      if (file.size > maxSize * 1024 * 1024) {
        message.warning(t('imageUpload.warning.imageTooLarge', { max: maxSize }))
        continue
      }
    }

    selected.push(file)
  }
  if (!selected.length) return
  uploading.value = true
  emit('busy', true)
  try {
    const urls: string[] = []
    for (const file of selected) {
      const url = demo ? URL.createObjectURL(file) : (await mediaApi.upload(petId!, file)).url
      if (disposed) return
      if (petStore.activePetId !== petId || localStorage.getItem('access_token') !== token) {
        throw new Error(t('imageUpload.warning.contextChanged'))
      }
      if (!demo && !/^\/uploads\/|^https?:\/\//i.test(url || '')) {
        throw new Error(t('imageUpload.warning.uploadFailed'))
      }
      if (isVideoFile(file)) pickedVideos.add(url)
      urls.push(url)
    }
    fileList.value = [...fileList.value, ...urls]
  } catch {
    if (!disposed) message.error(t('imageUpload.warning.uploadFailed'))
  } finally {
    if (!disposed) {
      uploading.value = false
      emit('busy', false)
    }
  }
}

function handleDelete(index: number) {
  if (uploading.value || props.disabled) return
  Modal.confirm({
    title: t('common.modal.confirmDelete'),
    content: t('imageUpload.modal.deleteConfirm'),
    okText: t('common.action.delete'),
    okType: 'danger',
    cancelText: t('common.action.cancel'),
    onOk() {
      const url = fileList.value[index]
      if (url.startsWith('blob:')) {
        URL.revokeObjectURL(url)
      }
      fileList.value.splice(index, 1)
    },
  })
}

function handlePreview(url: string) {
  previewUrl.value = url
  previewType.value = isVideoUrl(url) ? 'video' : 'image'
  previewVisible.value = true
}

const canAdd = computed(() => fileList.value.length < props.maxCount && !uploading.value)
</script>

<template>
  <div class="image-upload">
    <div class="image-list">
      <div
        v-for="(url, index) in fileList"
        :key="index"
        class="image-item"
      >
        <MediaDisplay v-if="!isVideoUrl(url)" :src="url" :alt="`${t('common.alt.file')} ${index + 1}`" class="image-preview" />
        <div v-else class="video-preview">
          <Film :size="24" />
          <span class="video-label">{{ t('imageUpload.label.video') }}</span>
        </div>
        <div class="image-actions">
          <button type="button" class="action-btn preview-btn" @click.stop="handlePreview(url)">
            <Eye :size="14" />
          </button>
          <button type="button" class="action-btn delete-btn" @click.stop="handleDelete(index)" :disabled="disabled || uploading">
            <Trash2 :size="14" />
          </button>
        </div>
      </div>

      <div
        v-if="canAdd && !disabled"
        class="image-add"
        @click="triggerUpload"
      >
        <Plus class="add-icon" :size="20" />
        <span class="add-text">{{ t('common.action.add') }}</span>
      </div>
    </div>

    <div class="image-hint">
      {{ t('imageUpload.hint.limits', { max: maxCount, photoSize: settingsStore.mediaSettings.maxRecordPhotoSize, videoSize: settingsStore.mediaSettings.maxVideoSize }) }}
    </div>

    <input
      ref="fileInputRef"
      type="file"
      :accept="settingsStore.mediaSettings.allowVideo ? 'image/*,video/*' : 'image/*'"
      multiple
      style="display: none"
      @change="handleFileChange"
    />

    <!-- 轻量预览 overlay -->
    <Teleport to="body">
      <Transition name="preview">
        <div v-if="previewVisible" class="preview-overlay" @click="previewVisible = false">
          <button type="button" class="preview-close" @click="previewVisible = false">
            <X :size="24" />
          </button>
          <MediaDisplay v-if="previewType === 'image'" :src="previewUrl" class="preview-media" :alt="t('common.alt.preview')" @click.stop />
          <MediaDisplay v-else type="video" :src="previewUrl" class="preview-media" controls autoplay @click.stop />
        </div>
      </Transition>
    </Teleport>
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

.video-preview {
  width: 100%;
  height: 100%;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 4px;
  background: var(--color-bg-warm);
  color: var(--color-text-secondary);
}

.video-label {
  font-size: 10px;
  font-weight: 600;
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
  min-height: 28px !important;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: var(--sketch-radius-sm);
  border: none;
  background: transparent;
  color: rgba(255, 255, 255, 0.85);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
}

.action-btn:hover {
  background: rgba(255, 255, 255, 0.15);
  transform: scale(1.1);
}

.action-btn:active {
  transform: scale(0.95);
}

.delete-btn:hover {
  background: rgba(239, 68, 68, 0.7);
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
