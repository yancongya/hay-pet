<script setup lang="ts">
import { type Component } from 'vue'
import { Inbox } from 'lucide-vue-next'

interface Props {
  text?: string
  icon?: Component
}

withDefaults(defineProps<Props>(), {
  text: '暂无数据',
  icon: Inbox,
})
</script>

<template>
  <div class="empty-state al-icon-wrapper">
    <div class="empty-icon-wrapper">
      <component :is="icon" :size="56" :stroke-width="1.5" class="empty-icon" />
    </div>
    <p class="empty-text">{{ text }}</p>
    <slot />
  </div>
</template>

<style scoped>
.empty-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 48px 20px;
}

.empty-icon-wrapper {
  margin-bottom: 16px;
  animation: float 3s ease-in-out infinite;
}

.empty-icon {
  color: var(--color-text-tertiary, #b2bec3);
}

@keyframes float {
  0%, 100% { transform: translateY(0); }
  50% { transform: translateY(-8px); }
}

.empty-text {
  font-size: 15px;
  font-weight: 600;
  color: var(--color-text-tertiary, #b2bec3);
  margin: 0;
}
</style>
