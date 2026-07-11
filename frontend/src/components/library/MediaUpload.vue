<script setup lang="ts">
import { ref } from 'vue'
import { Upload, X } from 'lucide-vue-next'

const props = withDefaults(defineProps<{
  accept?: string
  label?: string
  hint?: string
  maxBytes?: number
  disabled?: boolean
}>(), {
  accept: 'image/*,video/*,audio/*',
  label: '上传文件',
  hint: '',
  maxBytes: 100 * 1024 * 1024,
})

const emit = defineEmits<{
  select: [file: File]
  error: [message: string]
}>()

const inputRef = ref<HTMLInputElement | null>(null)
const selectedName = ref('')

function openPicker() {
  if (!props.disabled) inputRef.value?.click()
}

function clear() {
  selectedName.value = ''
  if (inputRef.value) inputRef.value.value = ''
}

function onChange(event: Event) {
  const file = (event.target as HTMLInputElement).files?.[0]
  if (!file) return
  if (file.size > props.maxBytes) {
    emit('error', `文件超过 ${Math.round(props.maxBytes / 1024 / 1024)}MB 限制`)
    clear()
    return
  }
  selectedName.value = file.name
  emit('select', file)
}
</script>

<template>
  <div class="media-upload">
    <input ref="inputRef" class="media-input" type="file" :accept="accept" :disabled="disabled" @change="onChange">
    <button type="button" class="media-upload-btn" :disabled="disabled" @click="openPicker">
      <Upload :size="20" />
      <span>{{ selectedName || label }}</span>
    </button>
    <button v-if="selectedName" type="button" class="clear-btn" @click="clear">
      <X :size="16" />
    </button>
    <p v-if="hint" class="media-hint">{{ hint }}</p>
  </div>
</template>

<style scoped>
.media-upload {
  display: grid;
  gap: 8px;
}

.media-input {
  display: none;
}

.media-upload-btn,
.clear-btn {
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text);
  border-radius: var(--sketch-radius-sm);
  box-shadow: var(--sketch-shadow);
  transition: transform var(--duration-fast), box-shadow var(--duration-fast), border-color var(--duration-fast);
}

.media-upload-btn {
  min-height: 46px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 0 14px;
  font-weight: 800;
}

.media-upload-btn:hover,
.clear-btn:hover {
  transform: translateY(-2px);
  border-color: var(--color-primary);
  box-shadow: var(--sketch-shadow-lg);
}

.clear-btn {
  width: 34px;
  height: 34px;
  display: inline-grid;
  place-items: center;
}

.media-hint {
  margin: 0;
  color: var(--color-text-secondary);
  font-size: 12px;
}
</style>
