<script setup lang="ts">
import { ref, watch } from 'vue'
import { Camera, X, Move } from 'lucide-vue-next'
import { message } from 'ant-design-vue'

interface Props {
  modelValue?: string
  size?: number
}

const props = withDefaults(defineProps<Props>(), {
  modelValue: '',
  size: 100,
})

const emit = defineEmits<{
  'update:modelValue': [value: string]
  change: [file: File, url: string]
}>()

const fileInputRef = ref<HTMLInputElement>()
const previewUrl = ref(props.modelValue)

// 裁剪面板
const showCropPanel = ref(false)
const cropImgUrl = ref('')
const cropFile = ref<File | null>(null)
const cropX = ref(50)
const cropY = ref(50)
const cropScale = ref(100)
const cropImg = ref<HTMLImageElement | null>(null)

watch(() => props.modelValue, (val) => {
  if (val !== previewUrl.value) {
    previewUrl.value = val
  }
})

function triggerUpload() {
  fileInputRef.value?.click()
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

function confirmCrop() {
  if (!cropImg.value) return
  const canvas = document.createElement('canvas')
  const size = 400
  canvas.width = size
  canvas.height = size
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
  const dh = size / scale
  ctx.drawImage(img, sx, sy, sw, sh, (size - dw) / 2, (size - dh) / 2, dw, dh)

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
  if (cropImgUrl.value.startsWith('blob:')) {
    URL.revokeObjectURL(cropImgUrl.value)
  }
  cropImgUrl.value = ''
  cropFile.value = null
}

function removeAvatar() {
  if (previewUrl.value && previewUrl.value.startsWith('blob:')) {
    URL.revokeObjectURL(previewUrl.value)
  }
  previewUrl.value = ''
  emit('update:modelValue', '')
}
</script>

<template>
  <div class="avatar-upload" :style="{ width: size + 'px', height: size + 'px' }">
    <div class="avatar-display" @click="triggerUpload">
      <img v-if="previewUrl" :src="previewUrl" class="avatar-img" alt="头像" />
      <div v-else class="avatar-placeholder">
        <Camera :size="size * 0.3" />
      </div>
      <div class="avatar-hover">
        <Camera :size="20" />
        <span class="hover-text">更换头像</span>
      </div>
    </div>
    <button v-if="previewUrl" class="remove-btn" @click.stop="removeAvatar">
      <X :size="14" />
    </button>
    <input
      ref="fileInputRef"
      type="file"
      accept="image/jpeg,image/jpg,image/png,image/webp"
      style="display: none"
      @change="handleFileChange"
    />

    <!-- 裁剪面板 -->
    <a-modal v-model:open="showCropPanel" title="调整头像" :footer="null" :width="420" centered @after-close="cancelCrop">
      <div class="crop-panel">
        <div class="crop-preview-wrap">
          <div class="crop-preview">
            <img
              v-if="cropImgUrl"
              :src="cropImgUrl"
              class="crop-img"
              :style="{
                transform: `translate(${(cropX - 50) * 0.5}px, ${(cropY - 50) * 0.5}px) scale(${cropScale / 100})`,
              }"
              @load="onCropImgLoad"
              draggable="false"
            />
            <div class="crop-circle" />
          </div>
        </div>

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
            <span class="crop-icon-text">🔍</span>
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
  border-radius: 50%;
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

/* 裁剪面板 */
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
  background: #f0f0f0;
  border: 2px solid var(--color-border, #f0ebe3);
}

.crop-img {
  position: absolute;
  inset: -50%;
  width: 200%;
  height: 200%;
  object-fit: cover;
  transform-origin: center;
  cursor: grab;
  user-select: none;
}

.crop-circle {
  position: absolute;
  inset: 0;
  border-radius: 50%;
  border: 3px dashed rgba(255, 140, 66, 0.5);
  pointer-events: none;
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

.crop-icon-text {
  font-size: 16px;
  width: 16px;
  text-align: center;
  flex-shrink: 0;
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
