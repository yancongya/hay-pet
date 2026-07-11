<script setup lang="ts">
import { ref, computed, watch, nextTick } from 'vue'
import { useI18n } from 'vue-i18n'
import { X, Plus, Tag, Trash2, Search, Check, Edit3 } from 'lucide-vue-next'
import { TAG_COLOR_PALETTE } from '@/utils/tagColors'
import type { TagInfo } from '@/stores/photos'

const { t } = useI18n()

const props = defineProps<{
  visible: boolean
  tags: TagInfo[]
  customTags: string[]
}>()

const emit = defineEmits<{
  'update:visible': [value: boolean]
  addTag: [tag: string]
  removeTag: [tag: string]
  renameTag: [oldName: string, newName: string]
  setTagColor: [tag: string, color: string]
}>()

const searchQuery = ref('')
const newTagInput = ref('')
const selectedTag = ref<string | null>(null)
const isRenaming = ref(false)
const renameInput = ref('')
const showColorPicker = ref(false)
const colorPickerTarget = ref<string | null>(null)
const renameInputRef = ref<HTMLInputElement | null>(null)

const filteredTags = computed(() => {
  if (!searchQuery.value) return props.tags
  const q = searchQuery.value.toLowerCase()
  return props.tags.filter(tag => tag.name.toLowerCase().includes(q))
})

const canAddTag = computed(() => {
  const name = newTagInput.value.trim()
  return name && !props.tags.some(t => t.name === name)
})
const selectedTagInfo = computed(() => props.tags.find(t => t.name === selectedTag.value) || null)
const selectedTagFixed = computed(() => selectedTagInfo.value?.fixed === true)

function close() {
  emit('update:visible', false)
  searchQuery.value = ''
  newTagInput.value = ''
  selectedTag.value = null
  isRenaming.value = false
  showColorPicker.value = false
}

function handleAddTag() {
  const name = newTagInput.value.trim()
  if (name && !props.tags.some(t => t.name === name)) {
    emit('addTag', name)
    newTagInput.value = ''
  }
}

function handleRemoveTag(tag: string) {
  if (props.tags.find(item => item.name === tag)?.fixed) return
  emit('removeTag', tag)
  if (selectedTag.value === tag) {
    selectedTag.value = null
    isRenaming.value = false
  }
}

function handleSelectTag(tag: string) {
  if (selectedTag.value === tag) {
    selectedTag.value = null
    isRenaming.value = false
  } else {
    selectedTag.value = tag
    isRenaming.value = false
  }
}

function startRename() {
  if (!selectedTag.value || selectedTagFixed.value) return
  renameInput.value = selectedTag.value
  isRenaming.value = true
  nextTick(() => renameInputRef.value?.focus())
}

function confirmRename() {
  const newName = renameInput.value.trim()
  if (newName && selectedTag.value && newName !== selectedTag.value) {
    emit('renameTag', selectedTag.value, newName)
    selectedTag.value = newName
  }
  isRenaming.value = false
}

function cancelRename() {
  isRenaming.value = false
  renameInput.value = ''
}

function toggleColorPicker(tag: string) {
  if (props.tags.find(item => item.name === tag)?.fixed) return
  if (colorPickerTarget.value === tag) {
    showColorPicker.value = false
    colorPickerTarget.value = null
  } else {
    showColorPicker.value = true
    colorPickerTarget.value = tag
  }
}

function selectColor(color: string) {
  if (colorPickerTarget.value) {
    emit('setTagColor', colorPickerTarget.value, color)
  }
  showColorPicker.value = false
  colorPickerTarget.value = null
}

function handleKeydown(e: KeyboardEvent) {
  if (e.key === 'Enter') {
    e.preventDefault()
    handleAddTag()
  }
}

function handleRenameKeydown(e: KeyboardEvent) {
  if (e.key === 'Enter') {
    e.preventDefault()
    confirmRename()
  } else if (e.key === 'Escape') {
    cancelRename()
  }
}

watch(() => props.visible, (val) => {
  if (!val) {
    searchQuery.value = ''
    newTagInput.value = ''
    selectedTag.value = null
    isRenaming.value = false
    showColorPicker.value = false
  }
})
</script>

<template>
  <Teleport to="body">
    <div v-if="visible" class="tag-overlay" @click.self="close">
      <div class="tag-dialog">
        <!-- 头部 -->
        <div class="tag-header">
          <div class="tag-title">
            <Tag :size="16" />
            <span>{{ t('photos.tag.manageTitle') }}</span>
          </div>
          <button class="close-btn" @click="close">
            <X :size="16" />
          </button>
        </div>

        <!-- 搜索 + 添加 -->
        <div class="tag-toolbar">
          <div class="search-box">
            <Search :size="14" class="search-icon" />
            <input
              v-model="searchQuery"
              type="text"
              :placeholder="t('photos.tag.search')"
              class="search-input"
            />
          </div>
          <div class="add-row">
            <input
              v-model="newTagInput"
              type="text"
              :placeholder="t('photos.tag.addPlaceholder')"
              class="add-input"
              @keydown="handleKeydown"
            />
            <button class="add-btn" :disabled="!canAddTag" @click="handleAddTag">
              <Plus :size="14" />
            </button>
          </div>
        </div>

        <!-- 标签列表 -->
        <div class="tag-body">
          <div v-if="filteredTags.length === 0" class="empty-state">
            <Tag :size="32" class="empty-icon" />
            <span>{{ t('photos.tag.empty') }}</span>
          </div>

          <div v-else class="tag-grid">
            <button
              v-for="tag in filteredTags"
              :key="tag.name"
              class="tag-item"
              :class="{ selected: selectedTag === tag.name }"
              :style="{
                '--tag-color': tag.color,
                '--tag-bg': tag.color + '1a',
                '--tag-border': tag.color + '66',
              }"
              @click="handleSelectTag(tag.name)"
            >
              <span class="tag-dot" :style="{ background: tag.color }"></span>
              <span class="tag-name">{{ tag.name }}</span>
              <span class="tag-count">{{ tag.count }}</span>
              <button
                class="color-btn"
                :title="t('photos.tag.colorPicker')"
                :disabled="tag.fixed"
                @click.stop="toggleColorPicker(tag.name)"
              >
                <span class="color-preview" :style="{ background: tag.color }"></span>
              </button>
            </button>
          </div>

          <!-- 颜色选择器 -->
          <div v-if="showColorPicker" class="color-picker">
            <div class="color-picker-header">
              <span>{{ t('photos.tag.colorPicker') }}</span>
              <button class="close-picker" @click="showColorPicker = false">
                <X :size="12" />
              </button>
            </div>
            <div class="color-grid">
              <button
                v-for="color in TAG_COLOR_PALETTE"
                :key="color"
                class="color-swatch"
                :class="{ active: colorPickerTarget && tags.find(t => t.name === colorPickerTarget)?.color === color }"
                :style="{ background: color }"
                @click="selectColor(color)"
              >
                <Check v-if="colorPickerTarget && tags.find(t => t.name === colorPickerTarget)?.color === color" :size="12" class="check-icon" />
              </button>
            </div>
          </div>
        </div>

        <!-- 底部操作栏 -->
        <div v-if="selectedTag" class="tag-footer">
          <div class="selected-info">
            <span class="selected-dot" :style="{ background: tags.find(t => t.name === selectedTag)?.color }"></span>
            <span v-if="!isRenaming" class="selected-name">{{ selectedTag }}</span>
            <input
              v-else
              ref="renameInputRef"
              v-model="renameInput"
              type="text"
              class="rename-input"
              @keydown="handleRenameKeydown"
              @blur="confirmRename"
            />
          </div>
          <div class="footer-actions">
            <button v-if="!isRenaming" class="btn-action rename" :disabled="selectedTagFixed" @click="startRename">
              <Edit3 :size="12" />
              <span>{{ t('photos.tag.rename') }}</span>
            </button>
            <button v-else class="btn-action confirm" @click="confirmRename">
              <Check :size="12" />
              <span>{{ t('photos.tag.done') }}</span>
            </button>
            <button class="btn-action delete" :disabled="selectedTagFixed" @click="handleRemoveTag(selectedTag!)">
              <Trash2 :size="12" />
              <span>{{ t('photos.action.batchDelete') }}</span>
            </button>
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
  max-width: 480px;
  max-height: 80vh;
  background: var(--color-bg-elevated);
  border-radius: var(--sketch-radius-lg);
  border: 2px solid var(--color-border);
  box-shadow: var(--shadow-lg);
  display: flex;
  flex-direction: column;
  overflow: hidden;
}

.tag-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 14px 16px;
  border-bottom: 1.5px solid var(--color-border);
  flex-shrink: 0;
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

.tag-toolbar {
  padding: 12px 16px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  border-bottom: 1px solid var(--color-border);
  flex-shrink: 0;
}

.search-box {
  position: relative;
}

.search-icon {
  position: absolute;
  left: 10px;
  top: 50%;
  transform: translateY(-50%);
  color: var(--color-text-tertiary);
  pointer-events: none;
}

.search-input {
  width: 100%;
  height: 34px;
  padding: 0 12px 0 32px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
  font-size: 13px;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  outline: none;
  transition: border-color var(--duration-fast);
  box-sizing: border-box;
}

.search-input:focus {
  border-color: var(--color-primary);
}

.search-input::placeholder {
  color: var(--color-text-tertiary);
}

.add-row {
  display: flex;
  gap: 6px;
}

.add-input {
  flex: 1;
  height: 34px;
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

.add-input:focus {
  border-color: var(--color-primary);
}

.add-input::placeholder {
  color: var(--color-text-tertiary);
}

.add-btn {
  width: 34px;
  height: 34px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-primary);
  background: var(--color-primary);
  color: var(--color-bg-elevated);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  min-height: auto;
  padding: 0;
  flex-shrink: 0;
}

.add-btn:hover:not(:disabled) {
  background: var(--color-primary-hover);
  transform: scale(1.05);
}

.add-btn:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

.tag-body {
  padding: 12px 16px;
  flex: 1;
  overflow-y: auto;
  position: relative;
}

.empty-state {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 32px 16px;
  color: var(--color-text-tertiary);
  font-size: 13px;
}

.empty-icon {
  opacity: 0.3;
}

.tag-grid {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.tag-item {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 6px 12px;
  border-radius: var(--radius-full);
  font-size: 12px;
  font-weight: 600;
  font-family: var(--font-handwrite);
  color: var(--tag-color, var(--color-text));
  background: var(--tag-bg, var(--color-bg));
  border: 1.5px solid var(--tag-border, var(--color-border));
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-bounce);
  min-height: auto;
}

.tag-item:hover {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}

.tag-item.selected {
  border-color: var(--tag-color, var(--color-primary));
  box-shadow: 0 0 0 2px var(--tag-bg, var(--color-primary-bg));
}

.tag-dot {
  width: 8px;
  height: 8px;
  border-radius: var(--radius-full);
  flex-shrink: 0;
}

.tag-name {
  line-height: 1;
}

.tag-count {
  font-size: 10px;
  opacity: 0.6;
  line-height: 1;
}

.color-btn {
  width: 16px;
  height: 16px;
  border-radius: var(--radius-full);
  border: none;
  background: transparent;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 0;
  min-height: auto;
  transition: transform var(--duration-fast);
}

.color-btn:hover {
  transform: scale(1.2);
}

.color-preview {
  width: 12px;
  height: 12px;
  border-radius: var(--radius-full);
  border: 1px solid var(--color-border);
}

/* 颜色选择器 */
.color-picker {
  margin-top: 12px;
  padding: 12px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg);
}

.color-picker-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin-bottom: 8px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
}

.close-picker {
  width: 20px;
  height: 20px;
  border-radius: var(--radius-full);
  border: none;
  background: var(--color-border);
  color: var(--color-text-secondary);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  min-height: auto;
  padding: 0;
}

.close-picker:hover {
  background: var(--color-text-tertiary);
  color: white;
}

.color-grid {
  display: grid;
  grid-template-columns: repeat(10, 1fr);
  gap: 4px;
}

.color-swatch {
  width: 100%;
  aspect-ratio: 1;
  border-radius: var(--radius-full);
  border: 2px solid transparent;
  cursor: pointer;
  transition: all var(--duration-fast);
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: auto;
  padding: 0;
}

.color-swatch:hover {
  transform: scale(1.15);
}

.color-swatch.active {
  border-color: var(--color-text);
  box-shadow: 0 0 0 2px var(--color-bg-elevated);
}

.check-icon {
  color: var(--color-bg-elevated);
  filter: drop-shadow(0 1px 2px rgba(0, 0, 0, 0.3));
}

/* 底部操作栏 */
.tag-footer {
  padding: 12px 16px;
  border-top: 1.5px solid var(--color-border);
  display: flex;
  align-items: center;
  justify-content: space-between;
  flex-shrink: 0;
  background: var(--color-bg);
}

.selected-info {
  display: flex;
  align-items: center;
  gap: 8px;
}

.selected-dot {
  width: 10px;
  height: 10px;
  border-radius: var(--radius-full);
}

.selected-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
  font-family: var(--font-handwrite);
}

.rename-input {
  width: 120px;
  height: 28px;
  padding: 0 8px;
  border-radius: 6px;
  border: 1.5px solid var(--color-primary);
  background: var(--color-bg-elevated);
  font-size: 13px;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  outline: none;
}

.footer-actions {
  display: flex;
  gap: 6px;
}

.btn-action {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 5px 10px;
  border-radius: 6px;
  font-size: 11px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
}

.btn-action:hover {
  transform: translateY(-1px);
}

.btn-action.rename:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.btn-action.confirm {
  border-color: var(--color-success);
  color: var(--color-success);
}

.btn-action.confirm:hover {
  background: var(--color-success);
  color: white;
}

.btn-action.delete {
  border-color: var(--color-error);
  color: var(--color-error);
}

.btn-action.delete:hover {
  background: var(--color-error);
  color: white;
}

/* 响应式 */
@media (max-width: 576px) {
  .tag-dialog {
    max-height: 90vh;
  }

  .color-grid {
    grid-template-columns: repeat(8, 1fr);
  }

  .tag-footer {
    flex-direction: column;
    gap: 8px;
  }

  .footer-actions {
    width: 100%;
    justify-content: flex-end;
  }
}
</style>
