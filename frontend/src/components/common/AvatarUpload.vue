<script setup lang="ts">
import { ref, watch } from 'vue'
import { Camera, X } from 'lucide-vue-next'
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

watch(() => props.modelValue, (val) => {
  if (val !== previewUrl.value) {
    previewUrl.value = val
  }
})

function triggerUpload() {
  fileInputRef.value?.click()
}

function handleFileChange(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return

  if (!file.type.startsWith('image/')) {
    message.warning('只能上传图片文件')
    input.value = ''
    return
  }

  if (file.size > 5 * 1024 * 1024) {
    message.warning('图片大小不能超过 5MB')
    input.value = ''
    return
  }

  const url = URL.createObjectURL(file)
  if (previewUrl.value && previewUrl.value.startsWith('blob:')) {
    URL.revokeObjectURL(previewUrl.value)
  }
  previewUrl.value = url
  emit('update:modelValue', url)
  emit('change', file, url)
  input.value = ''
}

function removeAvatar() {
  if (previewUrl.value && previewUrl.value.startsWith('blob:')) {
    URL.revokeObjectURL(previewUrl.value)
  }
  previewUrl.value = ''
  emit('update:modelValue', '')
  input.value = ''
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
  top: -4px;
  right: -4px;
  width: 24px;
  height: 24px;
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
</style>
