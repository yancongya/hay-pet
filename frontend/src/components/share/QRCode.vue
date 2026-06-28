<script setup lang="ts">
import { ref, onMounted, watch } from 'vue'
import { generateQRCode } from '@/utils/share'

const props = defineProps<{
  text?: string
  size?: number
}>()

const qrDataUrl = ref<string>('')
const loading = ref(true)

async function generate() {
  loading.value = true
  try {
    qrDataUrl.value = await generateQRCode(props.text, {
      width: props.size || 200,
      margin: 2,
      color: {
        dark: '#1a1510',
        light: '#ffffff',
      },
    })
  } catch (error) {
    console.error('Failed to generate QR code:', error)
  } finally {
    loading.value = false
  }
}

onMounted(generate)

watch(() => props.text, generate)
</script>

<template>
  <div class="qr-code" :class="{ loading }">
    <img v-if="qrDataUrl" :src="qrDataUrl" alt="QR Code" class="qr-image" />
    <div v-else class="qr-placeholder">
      <span class="qr-icon">📱</span>
    </div>
  </div>
</template>

<style scoped>
.qr-code {
  display: flex;
  align-items: center;
  justify-content: center;
  background: white;
  border-radius: 8px;
  padding: 8px;
}

.qr-image {
  width: 100%;
  height: 100%;
  object-fit: contain;
}

.qr-placeholder {
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-bg-secondary);
  border-radius: 4px;
}

.qr-icon {
  font-size: 2rem;
}

.loading {
  opacity: 0.5;
}
</style>
