<script setup lang="ts">
import { ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { X, Plus, Tag, Trash2 } from 'lucide-vue-next'

const { t } = useI18n()

const props = defineProps<{
  visible: boolean
  allTags: string[]
  customTags: string[]
}>()

const emit = defineEmits<{
  'update:visible': [value: boolean]
  addTag: [tag: string]
  removeTag: [tag: string]
}>()

const newTagInput = ref('')

const predefinedTags = [
  t('photos.tag.daily'),
  t('photos.tag.medical'),
  t('photos.tag.food'),
  t('photos.tag.travel'),
  t('photos.tag.anniversary'),
]

function close() {
  emit('update:visible', false)
}

function handleAddTag() {
  const tag = newTagInput.value.trim()
  if (tag && !props.customTags.includes(tag)) {
    emit('addTag', tag)
    newTagInput.value = ''
  }
}

function handleRemoveTag(tag: string) {
  emit('removeTag', tag)
}

function handleKeydown(e: KeyboardEvent) {
  if (e.key === 'Enter') {
    e.preventDefault()
    handleAddTag()
  }
}
</script>

<template>
  <Teleport to="body">
    <div v-if="visible" class="tag-overlay" @click.self="close">
      <div class="tag-dialog">
        <div class="tag-header">
          <div class="tag-title">
            <Tag :size="16" />
            <span>{{ t('photos.tag.manager') }}</span>
          </div>
          <button class="close-btn" @click="close">
            <X :size="16" />
          </button>
        </div>

        <div class="tag-body">
          <div class="tag-section">
            <div class="section-label">{{ t('photos.tag.predefined') }}</div>
            <div class="tag-chips">
              <span v-for="tag in predefinedTags" :key="tag" class="tag-chip predefined">
                {{ tag }}
              </span>
            </div>
          </div>

          <div class="tag-section">
            <div class="section-label">{{ t('photos.tag.custom') }}</div>
            <div class="tag-input-row">
              <input
                v-model="newTagInput"
                type="text"
                :placeholder="t('photos.tag.addPlaceholder')"
                class="tag-input"
                @keydown="handleKeydown"
              />
              <button class="add-btn" :disabled="!newTagInput.trim()" @click="handleAddTag">
                <Plus :size="14" />
              </button>
            </div>
            <div class="tag-chips">
              <span v-for="tag in customTags" :key="tag" class="tag-chip custom">
                {{ tag }}
                <button class="remove-tag" @click="handleRemoveTag(tag)">
                  <Trash2 :size="10" />
                </button>
              </span>
              <span v-if="customTags.length === 0" class="no-custom">{{ t('photos.tag.noCustom') }}</span>
            </div>
          </div>

          <div v-if="allTags.length > 0" class="tag-section">
            <div class="section-label">{{ t('photos.tag.allTags') }}</div>
            <div class="tag-chips">
              <span v-for="tag in allTags" :key="tag" class="tag-chip all">
                {{ tag }}
              </span>
            </div>
          </div>
        </div>
      </div>
    </div>
  </Teleport>
</template>

<style scoped>
.tag-overlay {
  position: fixed;
  inset: 0;
  z-index: 1000;
  background: rgba(0, 0, 0, 0.4);
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
}

.tag-dialog {
  width: 100%;
  max-width: 440px;
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-lg);
  border: 2px solid var(--color-border);
  box-shadow: var(--shadow-lg);
  overflow: hidden;
}

.tag-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px;
  border-bottom: 1.5px solid var(--color-border);
}

.tag-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 15px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.close-btn {
  width: 30px;
  height: 30px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
  color: var(--color-text-secondary);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  min-height: auto;
}

.close-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.tag-body {
  padding: 16px;
  display: flex;
  flex-direction: column;
  gap: 16px;
  max-height: 400px;
  overflow-y: auto;
}

.tag-section {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.section-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-tertiary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.tag-chips {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.tag-chip {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 4px 10px;
  border-radius: var(--radius-full);
  font-size: 12px;
  font-weight: 600;
  font-family: var(--font-handwrite);
  border: 1.5px solid var(--color-border);
  transition: all var(--duration-fast);
}

.tag-chip.predefined {
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border-color: var(--color-primary-border);
}

.tag-chip.custom {
  background: var(--color-bg);
  color: var(--color-text);
}

.tag-chip.all {
  background: var(--color-bg-warm);
  color: var(--color-text-secondary);
}

.remove-tag {
  width: 16px;
  height: 16px;
  border-radius: var(--radius-full);
  border: none;
  background: var(--color-error-bg);
  color: var(--color-error);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
  padding: 0;
}

.remove-tag:hover {
  background: var(--color-error);
  color: white;
}

.no-custom {
  font-size: 12px;
  color: var(--color-text-tertiary);
  font-style: italic;
}

.tag-input-row {
  display: flex;
  gap: 6px;
}

.tag-input {
  flex: 1;
  height: 36px;
  padding: 0 12px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
  font-size: 13px;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  outline: none;
  transition: border-color var(--duration-fast);
}

.tag-input:focus {
  border-color: var(--color-primary);
}

.tag-input::placeholder {
  color: var(--color-text-tertiary);
}

.add-btn {
  width: 36px;
  height: 36px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-primary);
  background: var(--color-primary);
  color: white;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  min-height: auto;
  padding: 0;
}

.add-btn:hover:not(:disabled) {
  background: var(--color-primary-hover);
  transform: scale(1.05);
}

.add-btn:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}
</style>
