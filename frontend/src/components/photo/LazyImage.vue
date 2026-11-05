<script setup lang="ts">
import { ref, onMounted, onBeforeUnmount, watch } from 'vue'
import { ImageOff } from 'lucide-vue-next'
import MediaDisplay from '@/components/common/MediaDisplay.vue'

const props = withDefaults(defineProps<{
  src: string
  alt?: string
  type?: 'image' | 'video'
  poster?: string
  width?: number | string
  height?: number | string
}>(), {
  alt: '',
  type: 'image',
})

const container = ref<HTMLElement | null>(null)
const isVisible = ref(false)
const loadedSrc = ref<string>('')
const hasError = ref(false)

let observer: IntersectionObserver | null = null

function createObserver() {
  if (!container.value) return

  observer = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          isVisible.value = true
          loadedSrc.value = props.src
          hasError.value = false
        } else {
          isVisible.value = false
          loadedSrc.value = ''
        }
      }
    },
    {
      rootMargin: '200px',
      threshold: 0,
    },
  )

  observer.observe(container.value)
}

function handleError() {
  hasError.value = true
}

watch(() => props.src, (newSrc) => {
  if (isVisible.value) {
    loadedSrc.value = newSrc
    hasError.value = false
  }
})

onMounted(() => {
  createObserver()
})

onBeforeUnmount(() => {
  observer?.disconnect()
  observer = null
})
</script>

<template>
  <div
    ref="container"
    class="lazy-image"
    :style="{
      width: typeof width === 'number' ? `${width}px` : width,
      height: typeof height === 'number' ? `${height}px` : height,
    }"
  >
    <!-- Placeholder -->
    <div v-if="!isVisible || (!loadedSrc && !hasError)" class="lazy-placeholder" />

    <!-- Error fallback -->
    <div v-if="hasError" class="lazy-error">
      <ImageOff :size="32" class="lazy-error-icon" />
    </div>

    <!-- Image -->
    <MediaDisplay
      v-if="isVisible && loadedSrc && type === 'image'"
      v-show="!hasError"
      :src="loadedSrc"
      :alt="alt"
      class="lazy-media"
      loading="lazy"
      @error="handleError"
      @load="hasError = false"
    />

    <!-- Video -->
    <MediaDisplay
      v-if="isVisible && loadedSrc && type === 'video'"
      v-show="!hasError"
      type="video"
      :src="loadedSrc"
      :poster="poster"
      class="lazy-media"
      preload="metadata"
      muted
      @error="handleError"
      @load="hasError = false"
    />
  </div>
</template>

<style scoped>
.lazy-image {
  position: relative;
  overflow: hidden;
  border-radius: var(--sketch-radius);
  background: var(--color-bg);
}

.lazy-placeholder {
  position: absolute;
  inset: 0;
  background: linear-gradient(
    110deg,
    var(--color-bg) 0%,
    var(--color-border-secondary) 40%,
    var(--color-bg) 60%,
    var(--color-border-secondary) 100%
  );
  background-size: 300% 100%;
  animation: lazy-shimmer 1.8s ease-in-out infinite;
}

@keyframes lazy-shimmer {
  0% {
    background-position: 100% 0;
  }
  100% {
    background-position: -100% 0;
  }
}

.lazy-error {
  position: absolute;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-bg);
  color: var(--color-text-tertiary);
}

.lazy-error-icon {
  opacity: 0.4;
}

.lazy-media {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
}
</style>
