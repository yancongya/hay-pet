<script setup lang="ts">
import { ref, onMounted } from 'vue'

const props = defineProps<{
  percent: number
  color?: string
  label?: string
  value?: string
  delay?: number
  showLabel?: boolean
}>()

const barRef = ref<HTMLElement>()
const isVisible = ref(false)

onMounted(() => {
  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          setTimeout(() => {
            isVisible.value = true
          }, props.delay || 0)
          observer.unobserve(entry.target)
        }
      })
    },
    { threshold: 0.1 }
  )

  if (barRef.value) {
    observer.observe(barRef.value)
  }
})
</script>

<template>
  <div ref="barRef" class="animated-bar">
    <div v-if="showLabel !== false" class="bar-label">
      <span class="label-text">{{ label }}</span>
      <span class="label-value">{{ value }}</span>
    </div>
    <div class="bar-track">
      <div
        class="bar-fill"
        :class="{ visible: isVisible }"
        :style="{
          width: isVisible ? `${percent}%` : '0%',
          backgroundColor: color || 'var(--color-primary)',
          transitionDelay: `${delay || 0}ms`,
        }"
      />
    </div>
  </div>
</template>

<style scoped>
.animated-bar {
  width: 100%;
}

.bar-label {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 4px;
  font-size: 0.75rem;
}

.label-text {
  color: var(--color-text-secondary);
}

.label-value {
  font-weight: 600;
  color: var(--color-text);
}

.bar-track {
  width: 100%;
  height: 8px;
  background: var(--color-bg-secondary);
  border-radius: 4px;
  overflow: hidden;
}

.bar-fill {
  height: 100%;
  border-radius: 4px;
  width: 0%;
  transition: width 1.2s cubic-bezier(0.16, 1, 0.3, 1);
}

.bar-fill.visible {
  width: var(--target-width, 0%);
}
</style>
