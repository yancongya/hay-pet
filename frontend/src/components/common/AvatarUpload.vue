<script setup lang="ts">
import { ref, computed, watch, onUnmounted } from 'vue'
import { Camera, X, Move, ZoomIn, Image as ImageIcon, User } from 'lucide-vue-next'
import { message } from 'ant-design-vue'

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
}>()

// 预设图片
const presetAvatars = [
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect fill="%23ff8c42" width="100" height="100" rx="50"/><text x="50" y="62" text-anchor="middle" font-size="40" fill="white">🐱</text></svg>'),
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect fill="%233b82f6" width="100" height="100" rx="50"/><text x="50" y="62" text-anchor="middle" font-size="40" fill="white">🐶</text></svg>'),
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect fill="%2310b981" width="100" height="100" rx="50"/><text x="50" y="62" text-anchor="middle" font-size="40" fill="white">🐰</text></svg>'),
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect fill="%238b5cf6" width="100" height="100" rx="50"/><text x="50" y="62" text-anchor="middle" font-size="40" fill="white">🐦</text></svg>'),
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect fill="%23f59e0b" width="100" height="100" rx="50"/><text x="50" y="62" text-anchor="middle" font-size="40" fill="white">🐟</text></svg>'),
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><rect fill="%23ec4899" width="100" height="100" rx="50"/><text x="50" y="62" text-anchor="middle" font-size="40" fill="white">🐹</text></svg>'),
]

const presetCovers = [
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 200"><defs><linearGradient id="a" x1="0" y1="0" x2="1" y2="1"><stop offset="0%" stop-color="%23ff8c42"/><stop offset="100%" stop-color="%23ffa366"/></linearGradient></defs><rect fill="url(%23a)" width="400" height="200"/><text x="200" y="110" text-anchor="middle" font-size="48" fill="white" opacity="0.3">🐾</text></svg>'),
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 200"><rect fill="%23e0f2fe" width="400" height="200"/><text x="200" y="110" text-anchor="middle" font-size="48" opacity="0.4">🌅</text></svg>'),
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 200"><rect fill="%23dcfce7" width="400" height="200"/><text x="200" y="110" text-anchor="middle" font-size="48" opacity="0.4">🌿</text></svg>'),
  'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 200"><rect fill="%23fef3c7" width="400" height="200"/><text x="200" y="110" text-anchor="middle" font-size="48" opacity="0.4">☀️</text></svg>'),
]

const previewUrl = ref(props.modelValue)
const fileInputRef = ref<HTMLInputElement>()

// 操作面板
const showActionPanel = ref(false)

// 裁剪面板
const showCropPanel = ref(false)
const cropImgUrl = ref('')
const cropFile = ref<File | null>(null)
const cropX = ref(50)
const cropY = ref(50)
const cropScale = ref(100)
const cropImg = ref<HTMLImageElement | null>(null)
const cropPreviewRef = ref<HTMLElement>()

const isDragging = ref(false)
const dragStartX = ref(0)
const dragStartY = ref(0)
const dragStartCropX = ref(50)
const dragStartCropY = ref(50)

watch(() => props.modelValue, (val) => {
  if (val !== previewUrl.value) previewUrl.value = val
})

const cropImgStyle = computed(() => ({
  transform: `translate(${(cropX.value - 50) * 0.8}px, ${(cropY.value - 50) * 0.8}px) scale(${cropScale.value / 100})`,
  cursor: isDragging.value ? 'grabbing' : 'grab',
}))

function handleClick() {
  showActionPanel.value = true
}

function selectUpload() {
  showActionPanel.value = false
  fileInputRef.value?.click()
}

function selectPreset(url: string) {
  showActionPanel.value = false
  previewUrl.value = url
  emit('update:modelValue', url)
}

function handleFileChange(event: Event) {
  const target = event.target as HTMLInputElement
  const file = target.files?.[0]
  if (!file) return
  if (!file.type.startsWith('image/')) {
    message.warning('只能上传图片文件')
    target.value = ''
    return
  }
  if (file.size > 5 * 1024 * 1024) {
    message.warning('图片大小不能超过 5MB')
    target.value = ''
    return
  }
  cropFile.value = file
  cropImgUrl.value = URL.createObjectURL(file)
  cropX.value = 50
  cropY.value = 50
  cropScale.value = 100
  showCropPanel.value = true
  target.value = ''
}

function onCropImgLoad(e: Event) {
  cropImg.value = e.target as HTMLImageElement
}

function onCropWheel(e: WheelEvent) {
  e.preventDefault()
  const delta = e.deltaY > 0 ? -5 : 5
  cropScale.value = Math.max(50, Math.min(200, cropScale.value + delta))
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
  const dx = point.clientX - dragStartX.value
  const dy = point.clientY - dragStartY.value
  const sensitivity = 100 / (cropPreviewRef.value?.offsetWidth || 200)
  cropX.value = Math.max(0, Math.min(100, dragStartCropX.value + dx * sensitivity))
  cropY.value = Math.max(0, Math.min(100, dragStartCropY.value + dy * sensitivity))
}

function stopDrag() {
  isDragging.value = false
  document.removeEventListener('mousemove', onDrag)
  document.removeEventListener('mouseup', stopDrag)
  document.removeEventListener('touchmove', onDrag)
  document.removeEventListener('touchend', stopDrag)
}

function confirmCrop() {
  if (!cropImg.value) return
  const canvas = document.createElement('canvas')
  const size = props.mode === 'cover' ? 800 : 400
  canvas.width = size
  canvas.height = props.mode === 'cover' ? 400 : size
  const ctx = canvas.getContext('2d')!
  const img = cropImg.value
  const imgAspect = img.naturalWidth / img.naturalHeight
  let sx = 0, sy = 0, sw = img.naturalWidth, sh = img.naturalHeight
  if (imgAspect > 1) {
    sw = img.naturalHeight
    sx = (img.naturalWidth - sw) / 2 + (cropX.value - 50) / 50 * (img.naturalWidth - sw) / 2
  } else {
    sh = img.naturalWidth
    sy = (img.naturalHeight - sh) / 2 + (cropY.value - 50) / 50 * (img.naturalHeight - sh) / 2
  }
  const scale = cropScale.value / 100
  const dw = size / scale
  const dh = (props.mode === 'cover' ? 400 : size) / scale
  ctx.drawImage(img, sx, sy, sw, sh, (size - dw) / 2, ((props.mode === 'cover' ? 400 : size) - dh) / 2, dw, dh)
  canvas.toBlob((blob) => {
    if (!blob) return
    if (previewUrl.value && previewUrl.value.startsWith('blob:')) {
      URL.revokeObjectURL(previewUrl.value)
    }
    const url = URL.createObjectURL(blob)
    previewUrl.value = url
    emit('update:modelValue', url)
    emit('change', cropFile.value!, url)
    showCropPanel.value = false
  }, 'image/jpeg', 0.9)
}

function cancelCrop() {
  showCropPanel.value = false
  if (cropImgUrl.value.startsWith('blob:')) URL.revokeObjectURL(cropImgUrl.value)
  cropImgUrl.value = ''
  cropFile.value = null
}

function removeImage() {
  if (previewUrl.value && previewUrl.value.startsWith('blob:')) {
    URL.revokeObjectURL(previewUrl.value)
  }
  previewUrl.value = ''
  emit('update:modelValue', '')
  showActionPanel.value = false
}

onUnmounted(() => stopDrag())
</script>

<template>
  <div class="avatar-upload" :style="{ width: size + 'px', height: size + 'px' }">
    <!-- 头像/封面显示 -->
    <div class="avatar-display" :class="{ 'is-cover': mode === 'cover' }" @click="handleClick">
      <img v-if="previewUrl" :src="previewUrl" class="avatar-img" alt="" />
      <div v-else class="avatar-placeholder">
        <component :is="mode === 'cover' ? ImageIcon : User" :size="size * 0.25" />
      </div>
      <div class="avatar-hover">
        <Camera :size="20" />
        <span class="hover-text">{{ mode === 'cover' ? '更换封面' : '更换头像' }}</span>
      </div>
    </div>
    <button v-if="previewUrl" class="remove-btn" @click.stop="removeImage">
      <X :size="14" />
    </button>

    <input ref="fileInputRef" type="file" accept="image/*" style="display: none" @change="handleFileChange" />

    <!-- 操作选择面板 -->
    <a-modal v-model:open="showActionPanel" :title="mode === 'cover' ? '更换封面' : '更换头像'" :footer="null" :width="380" centered>
      <div class="action-panel">
        <div class="action-option" @click="selectUpload">
          <div class="action-icon-wrap"><Camera :size="24" /></div>
          <div class="action-text">
            <span class="action-title">上传图片</span>
            <span class="action-desc">从相册选择照片</span>
          </div>
        </div>
        <div class="action-divider">预设</div>
        <div class="preset-grid" :class="{ 'cover-grid': mode === 'cover' }">
          <div
            v-for="(url, i) in (mode === 'cover' ? presetCovers : presetAvatars)"
            :key="i"
            class="preset-item"
            :class="{ active: previewUrl === url }"
            @click="selectPreset(url)"
          >
            <img :src="url" class="preset-img" />
          </div>
        </div>
        <div v-if="previewUrl && !presetAvatars.includes(previewUrl) && !presetCovers.includes(previewUrl)" class="action-remove" @click="removeImage">
          <X :size="16" /> 移除当前图片
        </div>
      </div>
    </a-modal>

    <!-- 裁剪面板 -->
    <a-modal v-model:open="showCropPanel" title="调整图片" :footer="null" :width="420" centered @after-close="cancelCrop">
      <div class="crop-panel">
        <div class="crop-preview-wrap">
          <div
            ref="cropPreviewRef"
            class="crop-preview"
            :class="{ 'is-cover': mode === 'cover' }"
            @wheel.prevent="onCropWheel"
          >
            <img
              v-if="cropImgUrl"
              :src="cropImgUrl"
              class="crop-img"
              :style="cropImgStyle"
              @load="onCropImgLoad"
              @mousedown="startDrag"
              @touchstart.passive="startDrag"
              draggable="false"
            />
            <div class="crop-border" />
          </div>
        </div>
        <p class="crop-hint">拖动图片或滚动滚轮调整</p>
        <div class="crop-controls">
          <div class="crop-row">
            <Move :size="16" class="crop-icon" />
            <span class="crop-label">水平</span>
            <a-slider v-model:value="cropX" :min="0" :max="100" class="crop-slider" />
          </div>
          <div class="crop-row">
            <Move :size="16" class="crop-icon vertical" />
            <span class="crop-label">垂直</span>
            <a-slider v-model:value="cropY" :min="0" :max="100" class="crop-slider" />
          </div>
          <div class="crop-row">
            <ZoomIn :size="16" class="crop-icon" />
            <span class="crop-label">缩放</span>
            <a-slider v-model:value="cropScale" :min="50" :max="200" class="crop-slider" />
          </div>
        </div>
        <div class="crop-actions">
          <a-button @click="cancelCrop">取消</a-button>
          <a-button type="primary" @click="confirmCrop">确定</a-button>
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
  border: 3px solid var(--color-primary, #ff8c42);
  background: var(--color-bg-elevated, #fff);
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
  color: var(--color-text-tertiary, #b2bec3);
  background: var(--color-bg-warm, #fff8f0);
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
  background: #ff4d4f;
  color: white;
  border: 2px solid white;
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
  background: #ff1744;
  transform: scale(1.1);
}

/* 操作面板 */
.action-panel {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.action-option {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px;
  border-radius: 10px;
  border: 1.5px solid var(--color-border, #f0ebe3);
  cursor: pointer;
  transition: all 0.2s ease;
}

.action-option:hover {
  border-color: var(--color-primary, #ff8c42);
  background: var(--color-primary-bg, #fff5eb);
}

.action-icon-wrap {
  width: 44px;
  height: 44px;
  border-radius: 10px;
  background: var(--color-primary-bg, #fff5eb);
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-primary, #ff8c42);
  flex-shrink: 0;
}

.action-text {
  display: flex;
  flex-direction: column;
}

.action-title {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text, #2d3436);
}

.action-desc {
  font-size: 12px;
  color: var(--color-text-tertiary, #b2bec3);
}

.action-divider {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-tertiary, #b2bec3);
  padding: 4px 0;
}

.preset-grid {
  display: grid;
  grid-template-columns: repeat(6, 1fr);
  gap: 8px;
}

.preset-grid.cover-grid {
  grid-template-columns: repeat(4, 1fr);
}

.preset-item {
  aspect-ratio: 1;
  border-radius: 8px;
  overflow: hidden;
  cursor: pointer;
  border: 2px solid transparent;
  transition: all 0.2s ease;
}

.preset-grid.cover-grid .preset-item {
  aspect-ratio: 2;
  border-radius: 6px;
}

.preset-item:hover {
  border-color: var(--color-primary, #ff8c42);
  transform: scale(1.05);
}

.preset-item.active {
  border-color: var(--color-primary, #ff8c42);
  box-shadow: 0 0 0 2px var(--color-primary-bg, #fff5eb);
}

.preset-img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.action-remove {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
  padding: 10px;
  border-radius: 8px;
  color: #ff4d4f;
  font-size: 13px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s ease;
}

.action-remove:hover {
  background: #fff0f0;
}

/* 裁剪面板 */
:deep(.ant-modal-content) {
  border: 2px solid var(--color-border, #f0ebe3) !important;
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
  background: #f5f5f5;
  border: 2px solid var(--color-border, #f0ebe3);
}

.crop-preview.is-cover {
  width: 280px;
  height: 140px;
  border-radius: 8px;
}

.crop-img {
  position: absolute;
  inset: -50%;
  width: 200%;
  height: 200%;
  object-fit: cover;
  transform-origin: center;
  user-select: none;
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
  color: var(--color-text-tertiary, #b2bec3);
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
  border-top: 1px solid var(--color-border, #f0ebe3);
}
</style>
