<script setup lang="ts">
import {
  AppstoreOutlined,
  UnorderedListOutlined,
  CalendarOutlined,
} from '@ant-design/icons-vue'

interface Props {
  modelValue: string
  views?: Array<{ value: string; label: string; icon: any }>
}

const props = withDefaults(defineProps<Props>(), {
  views: () => [
    { value: 'grid', label: '网格', icon: AppstoreOutlined },
    { value: 'list', label: '列表', icon: UnorderedListOutlined },
    { value: 'timeline', label: '时间线', icon: CalendarOutlined },
  ],
})

const emit = defineEmits<{
  'update:modelValue': [value: string]
}>()
</script>

<template>
  <div class="view-toggle">
    <a-tooltip v-for="view in views" :key="view.value" :title="view.label">
      <a-button
        :type="modelValue === view.value ? 'primary' : 'text'"
        size="small"
        @click="emit('update:modelValue', view.value)"
      >
        <component :is="view.icon" />
      </a-button>
    </a-tooltip>
  </div>
</template>

<style scoped>
.view-toggle {
  display: flex;
  gap: 2px;
  background: var(--color-bg-layout);
  padding: 2px;
  border-radius: var(--radius-sm);
}
</style>
