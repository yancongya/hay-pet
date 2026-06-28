<script setup lang="ts">
import { ref, onMounted } from 'vue'

defineProps<{
  title?: string
  subtitle?: string
  dark?: boolean
}>()

const isVisible = ref(false)
const pageRef = ref<HTMLElement>()

onMounted(() => {
  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          isVisible.value = true
          observer.unobserve(entry.target)
        }
      })
    },
    { threshold: 0.1 }
  )

  if (pageRef.value) {
    observer.observe(pageRef.value)
  }
})
</script>

<template>
  <div
    ref="pageRef"
    class="page-container"
    :class="{ visible: isVisible, dark: dark }"
  >
    <div v-if="title" class="page-header">
      <h2 class="page-title">{{ title }}</h2>
      <p v-if="subtitle" class="page-subtitle">{{ subtitle }}</p>
    </div>
    <div class="page-content">
      <slot />
    </div>
    <div v-if="$slots.footer" class="page-footer">
      <slot name="footer" />
    </div>
  </div>
</template>

<style scoped>
.page-container {
  min-height: 100vh;
  display: flex;
  flex-direction: column;
  justify-content: center;
  align-items: center;
  padding: 2rem;
  opacity: 0;
  transform: translateY(20px);
  transition: opacity 0.6s ease, transform 0.6s ease;
}

.page-container.visible {
  opacity: 1;
  transform: translateY(0);
}

.page-container.dark {
  background: linear-gradient(135deg, #1a1a2e 0%, #16213e 100%);
  color: white;
}

.page-header {
  text-align: center;
  margin-bottom: 2rem;
}

.page-title {
  font-size: 1.75rem;
  font-weight: 700;
  margin: 0 0 0.5rem 0;
  font-family: var(--font-handwrite, sans-serif);
}

.page-subtitle {
  font-size: 0.875rem;
  opacity: 0.7;
  margin: 0;
}

.page-content {
  width: 100%;
  max-width: 600px;
}

.page-footer {
  margin-top: 2rem;
  text-align: center;
}

@media (max-width: 768px) {
  .page-container {
    padding: 1.5rem 1rem;
  }

  .page-title {
    font-size: 1.5rem;
  }
}
</style>
