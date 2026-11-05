<script setup lang="ts">
import { ref, computed, watch, onUnmounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { Camera, X, Move, ZoomIn, Image as ImageIcon, User } from 'lucide-vue-next'
import { message } from 'ant-design-vue'
import MediaDisplay from './MediaDisplay.vue'
import { useSettingsStore } from '@/stores/settings'

const { t } = useI18n()
const settingsStore = useSettingsStore()

interface Props {
  modelValue?: string
  size?: number
  mode?: 'avatar' | 'cover'
}

const props = withDefaults(defineProps<Props>(), {
  modelValue: '',
  size: 100,
  mode: 'avatar',
})

const emit = defineEmits<{
  'update:modelValue': [value: string]
  change: [file: File, url: string]
  remove: []
}>()

const previewUrl = ref(props.modelValue)
const fileInputRef = ref<HTMLInputElement>()
let ownedPreviewUrl = ''
let disposed = false
let cropOperation = 0

// 裁剪面板
const showCropPanel = ref(false)
const cropImgUrl = ref('')
const cropFile = ref<File | null>(null)
const cropX = ref(50)
const cropY = ref(50)
const cropScale = ref(100)
const cropImg = ref<HTMLImageElement | null>(null)
const cropPreviewRef = ref<HTMLElement>()
const cropCanvasRef = ref<HTMLCanvasElement>()

const isDragging = ref(false)
const dragStartX = ref(0)
const dragStartY = ref(0)
const dragStartCropX = ref(50)
const dragStartCropY = ref(50)

watch(() => props.modelValue, (val) => {
  if (val === previewUrl.value) return
  cropOperation++
  revokeOwnedPreview()
  previewUrl.value = val
})


function handleClick() {
  // 有当前图片时，直接打开裁剪面板调整
  if (previewUrl.value) {
    clearCropSource()
    cropImgUrl.value = previewUrl.value
    cropFile.value = null
    cropX.value = 50
    cropY.value = 50
    cropScale.value = 100
    showCropPanel.value = true
  } else {
    // 无图片时，打开文件选择器
    fileInputRef.value?.click()
  }
}

function reselectImage() {
  cropOperation++
  showCropPanel.value = false
  clearCropSource()
  fileInputRef.value?.click()
}

function handleFileChange(event: Event) {
  const target = event.target as HTMLInputElement
  const file = target.files?.[0]
  if (!file) return
  if (!file.type.startsWith('image/')) {
    message.warning(t('avatar.error.imageOnly'))
    target.value = ''
    return
  }
  if (!withinSizeLimit(file)) {
    target.value = ''
    return
  }
  cropOperation++
  clearCropSource()
  cropFile.value = file
  cropImgUrl.value = URL.createObjectURL(file)
  cropX.value = 50
  cropY.value = 50
  cropScale.value = 100
  showCropPanel.value = true
  target.value = ''
}

function withinSizeLimit(file: Blob): boolean {
  const max = settingsStore.getMaxFileSize(props.mode)
  if (file.size <= max * 1024 * 1024) return true
  message.warning(t('imageUpload.warning.imageTooLarge', { max }))
  return false
}

function onCropImgLoad(e: Event) {
  cropImg.value = e.target as HTMLImageElement
  drawCropPreview()
}

function onCropWheel(e: WheelEvent) {
  e.preventDefault()
  const delta = e.deltaY > 0 ? -5 : 5
  cropScale.value = Math.max(100, Math.min(200, cropScale.value + delta))
}

function startDrag(e: MouseEvent | TouchEvent) {
  isDragging.value = true
  const point = 'touches' in e ? e.touches[0] : e
  dragStartX.value = point.clientX
  dragStartY.value = point.clientY
  dragStartCropX.value = cropX.value
  dragStartCropY.value = cropY.value
  document.addEventListener('mousemove', onDrag)
  document.addEventListener('mouseup', stopDrag)
  document.addEventListener('touchmove', onDrag, { passive: false })
  document.addEventListener('touchend', stopDrag)
}

function onDrag(e: MouseEvent | TouchEvent) {
  if (!isDragging.value) return
  e.preventDefault()
  const point = 'touches' in e ? e.touches[0] : e
  const img = cropImg.value
  if (!point || !img) return
  const dx = point.clientX - dragStartX.value
  const dy = point.clientY - dragStartY.value
  const source = cropSourceRect(img)
  const width = cropPreviewRef.value?.clientWidth || (props.mode === 'cover' ? 280 : 200)
  const height = cropPreviewRef.value?.clientHeight || (props.mode === 'cover' ? 140 : 200)
  const xRange = img.naturalWidth - source.width
  const yRange = img.naturalHeight - source.height
  if (xRange > 0) {
    cropX.value = Math.max(0, Math.min(100, dragStartCropX.value - dx * source.width / width / xRange * 100))
  }
  if (yRange > 0) {
    cropY.value = Math.max(0, Math.min(100, dragStartCropY.value - dy * source.height / height / yRange * 100))
  }
}

function stopDrag() {
  isDragging.value = false
  document.removeEventListener('mousemove', onDrag)
  document.removeEventListener('mouseup', stopDrag)
  document.removeEventListener('touchmove', onDrag)
  document.removeEventListener('touchend', stopDrag)
}

function revokeOwnedPreview() {
  if (!ownedPreviewUrl) return
  URL.revokeObjectURL(ownedPreviewUrl)
  ownedPreviewUrl = ''
}

function clearCropSource() {
  if (cropImgUrl.value.startsWith('blob:') && cropImgUrl.value !== ownedPreviewUrl) {
    URL.revokeObjectURL(cropImgUrl.value)
  }
  cropImgUrl.value = ''
  cropFile.value = null
  cropImg.value = null
}

function cropSourceRect(img: HTMLImageElement) {
  const targetAspect = props.mode === 'cover' ? 2 : 1
  const imageAspect = img.naturalWidth / img.naturalHeight
  let width = imageAspect > targetAspect
    ? img.naturalHeight * targetAspect
    : img.naturalWidth
  let height = imageAspect > targetAspect
    ? img.naturalHeight
    : img.naturalWidth / targetAspect
  const scale = Math.max(1, cropScale.value / 100)
  width /= scale
  height /= scale
  return {
    x: (img.naturalWidth - width) * (cropX.value / 100),
    y: (img.naturalHeight - height) * (cropY.value / 100),
    width,
    height,
  }
}

function drawCrop(
  ctx: CanvasRenderingContext2D,
  canvas: HTMLCanvasElement,
  img: HTMLImageElement,
) {
  const source = cropSourceRect(img)
  ctx.clearRect(0, 0, canvas.width, canvas.height)
  ctx.drawImage(
    img,
    source.x,
    source.y,
    source.width,
    source.height,
    0,
    0,
    canvas.width,
    canvas.height,
  )
}

function drawCropPreview() {
  const canvas = cropCanvasRef.value
  const img = cropImg.value
  if (!canvas || !img) return
  const ctx = canvas.getContext('2d')
  if (!ctx) return
  try {
    drawCrop(ctx, canvas, img)
  } catch {
    // confirmCrop reports canvas/CORS failures without discarding the source.
  }
}

watch([cropX, cropY, cropScale], drawCropPreview, { flush: 'post' })

function reportCropFailure(operation: number) {
  if (disposed || operation !== cropOperation) return
  message.error(t('common.error.operationFailed'))
}

function confirmCrop() {
  if (!cropImg.value) return
  const operation = ++cropOperation
  const sourceName = cropFile.value?.name.replace(/\.[^.]+$/, '') || `pet-${props.mode}`
  const canvas = document.createElement('canvas')
  const size = props.mode === 'cover' ? 800 : 400
  canvas.width = size
  canvas.height = props.mode === 'cover' ? 400 : size
  const ctx = canvas.getContext('2d')
  if (!ctx) {
    reportCropFailure(operation)
    return
  }
  const img = cropImg.value
  try {
    drawCrop(ctx, canvas, img)
    canvas.toBlob((blob) => {
      if (disposed || operation !== cropOperation) return
      if (!blob) {
        reportCropFailure(operation)
        return
      }
      // The effective limit can change while the crop is open or encoding.
      if (!withinSizeLimit(blob)) return
      const file = new File([blob], `${sourceName}.jpg`, {
        type: 'image/jpeg',
        lastModified: Date.now(),
      })
      clearCropSource()
      revokeOwnedPreview()
      const url = URL.createObjectURL(file)
      ownedPreviewUrl = url
      previewUrl.value = url
      emit('update:modelValue', url)
      emit('change', file, url)
      showCropPanel.value = false
    }, 'image/jpeg', 0.9)
  } catch {
    reportCropFailure(operation)
  }
}

function cancelCrop() {
  cropOperation++
  showCropPanel.value = false
  clearCropSource()
}

function removeImage() {
  cropOperation++
  revokeOwnedPreview()
  previewUrl.value = ''
  emit('update:modelValue', '')
  emit('remove')
  showCropPanel.value = false
  clearCropSource()
}

onUnmounted(() => {
  disposed = true
  cropOperation++
  stopDrag()
  clearCropSource()
  revokeOwnedPreview()
})
</script>

<template>
  <div class="avatar-upload" :style="{ width: size + 'px', height: size + 'px' }">
    <!-- 头像/封面显示 -->
    <div class="avatar-display" :class="{ 'is-cover': mode === 'cover' }" @click="handleClick">
      <MediaDisplay v-if="previewUrl" :src="previewUrl" class="avatar-img" alt="" />
      <div v-else class="avatar-placeholder">
        <component :is="mode === 'cover' ? ImageIcon : User" :size="size * 0.25" />
      </div>
      <div class="avatar-hover">
        <Camera :size="20" />
        <span class="hover-text">{{ mode === 'cover' ? t('avatar.action.changeCover') : t('avatar.action.changeAvatar') }}</span>
      </div>
    </div>
    <button v-if="previewUrl" class="remove-btn" @click.stop="removeImage">
      <X :size="14" />
    </button>

    <input ref="fileInputRef" type="file" accept="image/*" style="display: none" @change="handleFileChange" />

    <!-- 裁剪面板 -->
    <a-modal v-model:open="showCropPanel" :title="t('avatar.crop.title')" :footer="null" :width="420" centered @after-close="cancelCrop">
      <div class="crop-panel">
        <div class="crop-preview-wrap">
          <div
            ref="cropPreviewRef"
            class="crop-preview"
            :class="{ 'is-cover': mode === 'cover' }"
            @wheel.prevent="onCropWheel"
          >
            <MediaDisplay
              v-if="cropImgUrl"
              :src="cropImgUrl"
              class="crop-source"
              crossorigin="anonymous"
              @load="onCropImgLoad"
              @error="reportCropFailure(cropOperation)"
              draggable="false"
            />
            <canvas
              ref="cropCanvasRef"
              class="crop-canvas"
              :class="{ 'is-dragging': isDragging }"
              :width="mode === 'cover' ? 800 : 400"
              :height="400"
              @mousedown="startDrag"
              @touchstart.passive="startDrag"
            />
            <div class="crop-border" />
          </div>
        </div>
        <p class="crop-hint">{{ t('avatar.crop.hint') }}</p>
        <div class="crop-controls">
          <div class="crop-row">
            <Move :size="16" class="crop-icon" />
            <span class="crop-label">{{ t('avatar.crop.horizontal') }}</span>
            <a-slider v-model:value="cropX" :min="0" :max="100" class="crop-slider" />
          </div>
          <div class="crop-row">
            <Move :size="16" class="crop-icon vertical" />
            <span class="crop-label">{{ t('avatar.crop.vertical') }}</span>
            <a-slider v-model:value="cropY" :min="0" :max="100" class="crop-slider" />
          </div>
          <div class="crop-row">
            <ZoomIn :size="16" class="crop-icon" />
            <span class="crop-label">{{ t('avatar.crop.zoom') }}</span>
            <a-slider v-model:value="cropScale" :min="100" :max="200" class="crop-slider" />
          </div>
        </div>
        <div class="crop-actions">
          <a-button @click="cancelCrop">{{ t('common.action.cancel') }}</a-button>
          <a-button @click="reselectImage">
            <Camera :size="14" /> {{ t('avatar.action.reselect') }}
          </a-button>
          <a-button type="primary" @click="confirmCrop">{{ t('common.action.confirm') }}</a-button>
        </div>
      </div>
    </a-modal>
  </div>
</template>

<style scoped>
.avatar-upload {
  position: relative;
  flex-shrink: 0;
}

.avatar-display {
  width: 100%;
  height: 100%;
  border-radius: 50%;
  overflow: hidden;
  cursor: pointer;
  border: 3px solid var(--color-primary);
  background: var(--color-bg-elevated);
  position: relative;
}

.avatar-display.is-cover {
  border-radius: 12px;
  border-width: 2px;
}

.avatar-img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.avatar-placeholder {
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-text-tertiary);
  background: var(--color-bg-warm);
}

.avatar-hover {
  position: absolute;
  inset: 0;
  background: rgba(0, 0, 0, 0.45);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 4px;
  color: white;
  opacity: 0;
  transition: opacity 0.25s ease;
}

.avatar-display.is-cover .avatar-hover {
  border-radius: 12px;
}

.avatar-display:hover .avatar-hover {
  opacity: 1;
}

.hover-text {
  font-size: 11px;
  font-weight: 600;
}

.remove-btn {
  position: absolute;
  top: -2px;
  right: -2px;
  width: 22px;
  height: 22px;
  min-width: 22px;
  min-height: 22px;
  border-radius: 50%;
  background: var(--color-error);
  color: var(--color-bg-elevated);
  border: 2px solid var(--color-bg-elevated);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s ease;
  z-index: 1;
  padding: 0;
  line-height: 1;
}

.remove-btn:hover {
  background: var(--color-error);
  transform: scale(1.1);
}

/* 裁剪面板 */
:deep(.ant-modal-content) {
  border: 2px solid var(--color-border) !important;
}

.crop-panel {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.crop-preview-wrap {
  display: flex;
  justify-content: center;
}

.crop-preview {
  width: 200px;
  height: 200px;
  border-radius: 50%;
  overflow: hidden;
  position: relative;
  background: var(--color-bg);
  border: 2px solid var(--color-border);
}

.crop-preview.is-cover {
  width: 280px;
  height: 140px;
  border-radius: 8px;
}

.crop-source {
  display: none;
}

.crop-canvas {
  width: 100%;
  height: 100%;
  display: block;
  cursor: grab;
  user-select: none;
  touch-action: none;
}

.crop-canvas.is-dragging {
  cursor: grabbing;
}

.crop-border {
  position: absolute;
  inset: 0;
  border-radius: inherit;
  border: 2px solid rgba(255, 140, 66, 0.4);
  pointer-events: none;
}

.crop-hint {
  text-align: center;
  font-size: 12px;
  color: var(--color-text-tertiary);
  margin: -8px 0 0;
}

.crop-controls {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.crop-row {
  display: flex;
  align-items: center;
  gap: 8px;
}

.crop-icon {
  color: var(--color-text-tertiary);
  flex-shrink: 0;
}

.crop-icon.vertical {
  transform: rotate(90deg);
}

.crop-label {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text-secondary);
  width: 32px;
  flex-shrink: 0;
}

.crop-slider {
  flex: 1;
}

.crop-actions {
  display: flex;
  justify-content: flex-end;
  gap: 8px;
  padding-top: 8px;
  border-top: 1px solid var(--color-border);
}
</style>
