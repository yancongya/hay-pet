<script setup lang="ts">
import { useI18n } from 'vue-i18n'
import { Heart, Trash2, Tag, X } from 'lucide-vue-next'

const { t } = useI18n()

defineProps<{
  selectedCount: number
  visible: boolean
}>()

const emit = defineEmits<{
  batchDelete: []
  batchFavorite: []
  batchTag: []
  clearSelection: []
}>()
</script>

<template>
  <Teleport to="body">
    <Transition name="bar-slide">
      <div v-if="visible" class="batch-bar">
        <div class="batch-left">
          <button class="batch-close" @click="emit('clearSelection')">
            <X :size="16" />
          </button>
          <span class="batch-count">{{ t('photos.batch.selected', { count: selectedCount }) }}</span>
        </div>
        <div class="batch-actions">
          <button class="batch-btn" @click="emit('batchFavorite')">
            <Heart :size="16" />
            <span>{{ t('photos.batch.favorite') }}</span>
          </button>
          <button class="batch-btn" @click="emit('batchTag')">
            <Tag :size="16" />
            <span>{{ t('photos.batch.tag') }}</span>
          </button>
          <button class="batch-btn danger" @click="emit('batchDelete')">
            <Trash2 :size="16" />
            <span>{{ t('photos.batch.delete') }}</span>
          </button>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.batch-bar {
  position: fixed;
  bottom: 0;
  left: 0;
  right: 0;
  z-index: 9998;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 20px;
  background: var(--color-bg-elevated);
  border-top: 1.5px solid var(--color-border);
  box-shadow: 0 -4px 20px rgba(0, 0, 0, 0.1);
  backdrop-filter: blur(12px);
}

@media (max-width: 768px) {
  .batch-bar {
    padding: 10px 16px;
    padding-bottom: calc(10px + var(--safe-area-bottom, 0px));
  }
}

.bar-slide-enter-active,
.bar-slide-leave-active {
  transition: transform var(--duration-normal) var(--ease-bounce);
}

.bar-slide-enter-from,
.bar-slide-leave-to {
  transform: translateY(100%);
}

.batch-left {
  display: flex;
  align-items: center;
  gap: 10px;
}

.batch-close {
  width: 30px;
  height: 30px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 50%;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto !important;
}

.batch-close:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.batch-count {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.batch-actions {
  display: flex;
  gap: 8px;
}

.batch-btn {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 14px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  font-family: var(--font-handwrite);
  min-height: auto !important;
}

.batch-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
  transform: translateY(-1px);
}

.batch-btn:active {
  transform: scale(0.97);
}

.batch-btn.danger:hover {
  border-color: var(--color-error);
  color: var(--color-error);
}

@media (max-width: 576px) {
  .batch-btn span {
    display: none;
  }
  .batch-btn {
    padding: 8px 10px;
  }
}
</style>
