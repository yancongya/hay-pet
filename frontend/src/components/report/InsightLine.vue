<script setup lang="ts">
import { ref, computed, onMounted } from 'vue'
import { useI18n } from 'vue-i18n'

const props = defineProps<{
  textKey: string
  args?: Record<string, any>
  delay?: number
}>()

const { t } = useI18n()
const isVisible = ref(false)
const containerRef = ref<HTMLElement>()

const translatedText = computed(() => {
  try {
    return t(props.textKey, props.args || {})
  } catch {
    return props.textKey
  }
})

const words = computed(() => translatedText.value.split(''))

onMounted(() => {
  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          setTimeout(() => {
            isVisible.value = true
          }, props.delay || 200)
          observer.unobserve(entry.target)
        }
      })
    },
    { threshold: 0.1 }
  )

  if (containerRef.value) {
    observer.observe(containerRef.value)
  }
})
</script>

<template>
  <div ref="containerRef" class="insight-line" :class="{ visible: isVisible }">
    <span
      v-for="(char, index) in words"
      :key="index"
      class="char"
      :style="{ transitionDelay: `${(props.delay || 200) + index * 30}ms` }"
    >{{ char }}</span>
  </div>
</template>

<style scoped>
.insight-line {
  display: inline;
  font-size: 0.875rem;
  color: var(--color-text-secondary);
  line-height: 1.6;
}

.char {
  display: inline;
  opacity: 0;
  filter: blur(4px);
  transition: opacity 0.3s ease, filter 0.3s ease;
}

.insight-line.visible .char {
  opacity: 1;
  filter: blur(0);
}
</style>
