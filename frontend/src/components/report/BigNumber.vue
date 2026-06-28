<script setup lang="ts">
import { ref, watch, onMounted } from 'vue'

const props = defineProps<{
  value: number
  prefix?: string
  suffix?: string
  decimals?: number
  duration?: number
  delay?: number
}>()

const displayValue = ref(0)
const isVisible = ref(false)

function easeOutCubic(t: number): number {
  return 1 - Math.pow(1 - t, 3)
}

function animateNumber(target: number) {
  const startTime = performance.now()
  const duration = props.duration || 1500
  const delay = props.delay || 0

  setTimeout(() => {
    isVisible.value = true
    const animate = (currentTime: number) => {
      const elapsed = currentTime - startTime - delay
      if (elapsed < 0) {
        requestAnimationFrame(animate)
        return
      }
      const progress = Math.min(elapsed / duration, 1)
      const easedProgress = easeOutCubic(progress)
      displayValue.value = easedProgress * target

      if (progress < 1) {
        requestAnimationFrame(animate)
      } else {
        displayValue.value = target
      }
    }
    requestAnimationFrame(animate)
  }, delay)
}

watch(() => props.value, (newVal) => {
  animateNumber(newVal)
}, { immediate: true })

onMounted(() => {
  animateNumber(props.value)
})

const formattedValue = () => {
  const decimals = props.decimals ?? 0
  return displayValue.value.toFixed(decimals)
}
</script>

<template>
  <div class="big-number" :class="{ visible: isVisible }">
    <span v-if="prefix" class="prefix">{{ prefix }}</span>
    <span class="number">{{ formattedValue() }}</span>
    <span v-if="suffix" class="suffix">{{ suffix }}</span>
  </div>
</template>

<style scoped>
.big-number {
  display: inline-flex;
  align-items: baseline;
  gap: 2px;
  font-variant-numeric: tabular-nums;
  opacity: 0;
  transform: translateY(10px);
  transition: opacity 0.5s ease, transform 0.5s ease;
}

.big-number.visible {
  opacity: 1;
  transform: translateY(0);
}

.prefix {
  font-size: 0.5em;
  opacity: 0.7;
  margin-right: 2px;
}

.number {
  font-size: 1em;
  font-weight: 700;
  font-family: var(--font-handwrite, monospace);
}

.suffix {
  font-size: 0.5em;
  opacity: 0.7;
  margin-left: 2px;
}
</style>
