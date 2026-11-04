<script setup lang="ts">
import { computed, type Component } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import { Inbox } from 'lucide-vue-next'

const { t } = useI18n()
const router = useRouter()

interface Props {
  text?: string
  icon?: Component
  description?: string
  actionText?: string
  actionPath?: string
}

const props = withDefaults(defineProps<Props>(), {
  text: '',
  description: '',
  actionText: '',
  actionPath: '',
})

const iconComponent = computed(() => props.icon ?? Inbox)
</script>

<template>
  <div class="empty-state al-icon-wrapper">
    <div class="empty-icon-wrapper">
      <component :is="iconComponent" :size="56" :stroke-width="1.5" class="empty-icon" />
    </div>
    <p class="empty-text">{{ text || t('common.empty.noData') }}</p>
    <p v-if="description" class="empty-desc">{{ description }}</p>
    <slot />
    <button v-if="actionText && actionPath" class="empty-action" @click="router.push(actionPath)">
      {{ actionText }}
    </button>
  </div>
</template>

<style scoped>
.empty-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 48px 20px;
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
}

.empty-icon-wrapper {
  margin-bottom: 16px;
  animation: float 3s ease-in-out infinite;
  padding: 20px;
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border);
  background: var(--color-primary-bg);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.empty-icon {
  color: var(--color-primary);
}

@keyframes float {
  0%, 100% { transform: translateY(0) rotate(0deg); }
  50% { transform: translateY(-6px) rotate(-2deg); }
}

.empty-text {
  font-size: 16px;
  font-weight: 600;
  color: var(--color-text-secondary);
  margin: 0;
  text-align: center;
}

.empty-desc {
  font-size: 14px;
  color: var(--color-text-tertiary);
  margin: 4px 0 0;
  text-align: center;
  max-width: 280px;
  line-height: 1.5;
}

.empty-action {
  margin-top: 12px;
  padding: 8px 20px;
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-primary);
  background: var(--color-primary-bg);
  color: var(--color-primary);
  font-size: 14px;
  font-weight: 600;
  font-family: var(--font-handwrite);
  cursor: pointer;
  min-height: auto;
  transition: all 0.2s;
}

.empty-action:hover {
  background: var(--color-primary);
  color: white;
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}
</style>
