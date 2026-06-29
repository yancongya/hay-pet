<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import {
  AppstoreOutlined,
  UnorderedListOutlined,
  CalendarOutlined,
} from '@ant-design/icons-vue'

const { t } = useI18n()

interface Props {
  modelValue: string
  views?: Array<{ value: string; label: string; icon: any }>
}

const props = withDefaults(defineProps<Props>(), {
  views: () => [],
})

const defaultViews = computed(() => [
  { value: 'grid', label: t('common.view.grid'), icon: AppstoreOutlined },
  { value: 'list', label: t('common.view.list'), icon: UnorderedListOutlined },
  { value: 'timeline', label: t('common.view.timeline'), icon: CalendarOutlined },
])

const activeViews = computed(() => props.views.length > 0 ? props.views : defaultViews.value)

const emit = defineEmits<{
  'update:modelValue': [value: string]
}>()
</script>

<template>
  <div class="view-toggle">
    <a-tooltip v-for="view in activeViews" :key="view.value" :title="view.label">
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
  background: var(--color-bg-secondary);
  padding: 2px;
  border-radius: var(--radius-sm);
}
</style>
