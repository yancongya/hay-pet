<script setup lang="ts">
interface Props {
  modelValue: string
  options: Array<{ value: string; label: string; color?: string }>
}

defineProps<Props>()
const emit = defineEmits<{
  'update:modelValue': [value: string]
}>()
</script>

<template>
  <div class="filter-tags">
    <a-tag
      v-for="opt in options"
      :key="opt.value"
      :color="modelValue === opt.value ? (opt.color || 'blue') : 'default'"
      class="filter-tag"
      @click="emit('update:modelValue', opt.value)"
    >
      {{ opt.label }}
    </a-tag>
  </div>
</template>

<style scoped>
.filter-tags {
  display: flex;
  flex-wrap: wrap;
  gap: var(--space-sm);
}

.filter-tag {
  cursor: pointer;
  transition: all var(--duration-fast);
}

.filter-tag:hover {
  opacity: 0.8;
}
</style>
