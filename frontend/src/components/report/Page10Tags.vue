<script setup lang="ts">
import { ref, onMounted, computed } from 'vue'
import type { AnnualReportData } from '@/utils/report'

const props = defineProps<{
  data: AnnualReportData
}>()

const isVisible = ref(false)

onMounted(() => {
  setTimeout(() => {
    isVisible.value = true
  }, 300)
})

const maxCount = computed(() => Math.max(...props.data.topTags.map(t => t.count), 1))

function getFontSize(count: number): string {
  const scale = count / maxCount.value
  const minSize = 0.875
  const maxSize = 2
  return `${minSize + scale * (maxSize - minSize)}rem`
}

function getOpacity(count: number): number {
  const scale = count / maxCount.value
  return 0.5 + scale * 0.5
}
</script>

<template>
  <div class="tags-page">
    <h2 class="page-title">标签词云</h2>
    <p class="page-subtitle">最常记录的事件类型</p>

    <div class="tags-cloud" :class="{ visible: isVisible }">
      <span
        v-for="(tag, index) in data.topTags"
        :key="tag.name"
        class="tag-item"
        :style="{
          fontSize: getFontSize(tag.count),
          opacity: isVisible ? getOpacity(tag.count) : 0,
          transitionDelay: `${index * 100}ms`,
        }"
      >
        {{ tag.name }}
      </span>
    </div>

    <div class="tags-legend">
      <div v-for="tag in data.topTags.slice(0, 5)" :key="tag.name" class="legend-item">
        <span class="legend-name">{{ tag.name }}</span>
        <span class="legend-count">{{ tag.count }} 次</span>
      </div>
    </div>
  </div>
</template>

<style scoped>
.tags-page {
  padding: 2rem;
}

.page-title {
  text-align: center;
  font-size: 1.5rem;
  font-weight: 700;
  margin: 0;
  font-family: var(--font-handwrite, sans-serif);
}

.page-subtitle {
  text-align: center;
  font-size: 0.875rem;
  color: var(--color-text-secondary);
  margin: 0.5rem 0 2rem;
}

.tags-cloud {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  align-items: center;
  gap: 0.75rem;
  padding: 2rem;
  background: var(--color-bg-elevated);
  border-radius: 12px;
  min-height: 150px;
}

.tag-item {
  padding: 0.25rem 0.75rem;
  background: var(--color-bg-secondary);
  border-radius: 20px;
  color: var(--color-text);
  font-weight: 600;
  transition: opacity 0.5s ease, transform 0.5s ease;
  transform: translateY(10px);
}

.tags-cloud.visible .tag-item {
  transform: translateY(0);
}

.tags-legend {
  margin-top: 1.5rem;
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 1rem;
}

.legend-item {
  display: flex;
  align-items: center;
  gap: 0.5rem;
  font-size: 0.75rem;
}

.legend-name {
  color: var(--color-text-secondary);
}

.legend-count {
  font-weight: 600;
  color: var(--color-text);
}

@media (max-width: 768px) {
  .tags-page {
    padding: 1rem;
  }

  .tags-cloud {
    padding: 1rem;
    gap: 0.5rem;
  }
}
</style>
