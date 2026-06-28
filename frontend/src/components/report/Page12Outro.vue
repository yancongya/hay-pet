<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'
import { Share2, RotateCcw, X, PawPrint } from 'lucide-vue-next'

defineProps<{
  petName: string
  year: number
}>()

const emit = defineEmits<{
  restart: []
  close: []
  share: []
}>()

const { t } = useI18n()
const isVisible = ref(false)

onMounted(() => {
  setTimeout(() => {
    isVisible.value = true
  }, 300)
})
</script>

<template>
  <div class="outro-page" :class="{ visible: isVisible }">
    <div class="glow-effect" />

    <div class="content">
      <div class="pet-icon">
        <PawPrint :size="48" />
      </div>
      <h2 class="title">{{ t('report.outro.thanks') }}</h2>
      <p class="subtitle">{{ petName }} {{ year }}</p>

      <div class="buttons">
        <button class="btn btn-share" @click="emit('share')">
          <Share2 :size="18" />
          <span>{{ t('share.generatePoster') }}</span>
        </button>
        <button class="btn btn-primary" @click="emit('restart')">
          <RotateCcw :size="18" />
          <span>{{ t('report.restart') }}</span>
        </button>
        <button class="btn btn-secondary" @click="emit('close')">
          <X :size="18" />
          <span>{{ t('report.close') }}</span>
        </button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.outro-page {
  min-height: 100vh;
  display: flex;
  flex-direction: column;
  justify-content: center;
  align-items: center;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
  position: relative;
  overflow: hidden;
  opacity: 0;
  transition: opacity 0.8s ease;
}

.outro-page.visible {
  opacity: 1;
}

.glow-effect {
  position: absolute;
  width: 300px;
  height: 300px;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.1);
  filter: blur(60px);
  animation: pulse 3s ease-in-out infinite;
}

@keyframes pulse {
  0%, 100% {
    transform: scale(1);
    opacity: 0.5;
  }
  50% {
    transform: scale(1.2);
    opacity: 0.8;
  }
}

.content {
  position: relative;
  z-index: 1;
  text-align: center;
}

.pet-icon {
  width: 80px;
  height: 80px;
  background: rgba(255, 255, 255, 0.2);
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  margin: 0 auto 1.5rem;
  animation: float 2s ease-in-out infinite;
}

@keyframes float {
  0%, 100% {
    transform: translateY(0);
  }
  50% {
    transform: translateY(-10px);
  }
}

.title {
  font-size: 2rem;
  font-weight: 700;
  margin: 0 0 0.5rem 0;
  font-family: var(--font-handwrite, sans-serif);
}

.subtitle {
  font-size: 1rem;
  opacity: 0.8;
  margin: 0 0 2rem 0;
}

.buttons {
  display: flex;
  gap: 1rem;
  justify-content: center;
}

.btn {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 0.75rem 1.5rem;
  border-radius: 12px;
  font-size: 0.875rem;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s ease;
  border: none;
}

.btn:hover {
  transform: translateY(-2px);
}

.btn-share {
  background: linear-gradient(135deg, #ff8c42, #ffa366);
  color: white;
}

.btn-share:hover {
  box-shadow: 0 4px 12px rgba(255, 140, 66, 0.4);
}

.btn-primary {
  background: white;
  color: #667eea;
}

.btn-primary:hover {
  background: rgba(255, 255, 255, 0.9);
}

.btn-secondary {
  background: rgba(255, 255, 255, 0.2);
  color: white;
  backdrop-filter: blur(10px);
}

.btn-secondary:hover {
  background: rgba(255, 255, 255, 0.3);
}

@media (max-width: 768px) {
  .title {
    font-size: 1.5rem;
  }

  .buttons {
    flex-direction: column;
  }

  .btn {
    width: 100%;
    justify-content: center;
  }
}
</style>
