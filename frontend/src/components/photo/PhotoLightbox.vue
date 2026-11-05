<script setup lang="ts">
import { ref, computed, onMounted, onUnmounted, nextTick, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { X, ChevronLeft, ChevronRight, Heart, Trash2, Download, Plus } from 'lucide-vue-next'
import { usePhotosStore, type Photo, type TagInfo } from '@/stores/photos'
import MediaDisplay from '@/components/common/MediaDisplay.vue'
import { downloadMedia } from '@/api/mediaAccess'
import { message } from 'ant-design-vue'

const { t } = useI18n()
const photosStore = usePhotosStore()

const props = defineProps<{
  photos: Photo[]
  currentIndex: number
  visible: boolean
  allTags: TagInfo[]
  tagSaving?: boolean
}>()

const emit = defineEmits<{
  'update:currentIndex': [value: number]
  'update:visible': [value: boolean]
  toggleFavorite: [photo: Photo]
  delete: [photo: Photo]
  addTag: [photoId: string, tag: string]
  removeTag: [photoId: string, tag: string]
}>()

const currentPhoto = computed(() => props.photos[props.currentIndex])
const displayTags = computed(() => currentPhoto.value ? photosStore.getPhotoTags(currentPhoto.value) : [])
const busy = computed(() => props.tagSaving || (currentPhoto.value && photosStore.isPhotoPending(currentPhoto.value.id)))
const hasPrev = computed(() => props.currentIndex > 0)
const hasNext = computed(() => props.currentIndex < props.photos.length - 1)

function close() {
  emit('update:visible', false)
}

function prev() {
  if (hasPrev.value) {
    emit('update:currentIndex', props.currentIndex - 1)
  }
}

function next() {
  if (hasNext.value) {
    emit('update:currentIndex', props.currentIndex + 1)
  }
}

function handleToggleFavorite() {
  if (currentPhoto.value && !busy.value) {
    emit('toggleFavorite', currentPhoto.value)
  }
}

function handleDelete() {
  if (currentPhoto.value?.source === 'manual' && !busy.value) {
    emit('delete', currentPhoto.value)
  }
}

async function handleDownload() {
  if (currentPhoto.value) {
    try {
      await downloadMedia(currentPhoto.value.url, currentPhoto.value.name || 'download')
    } catch {
      message.error('媒体下载失败，请重试')
    }
  }
}

function handleKeydown(e: KeyboardEvent) {
  if (!props.visible) return
  if (e.key === 'Escape') close()
  if (e.key === 'ArrowLeft') prev()
  if (e.key === 'ArrowRight') next()
}

const touchStartX = ref(0)
const touchStartY = ref(0)

function handleTouchStart(e: TouchEvent) {
  touchStartX.value = e.touches[0].clientX
  touchStartY.value = e.touches[0].clientY
}

function handleTouchEnd(e: TouchEvent) {
  const dx = e.changedTouches[0].clientX - touchStartX.value
  const dy = e.changedTouches[0].clientY - touchStartY.value
  if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > 50) {
    if (dx > 0) prev()
    else next()
  }
}

function handleOverlayClick(e: MouseEvent) {
  if ((e.target as HTMLElement).classList.contains('lb-overlay')) {
    close()
  }
}

const formattedDate = computed(() => {
  if (!currentPhoto.value) return ''
  const d = new Date(currentPhoto.value.taken_at || currentPhoto.value.created_at)
  return d.toLocaleDateString()
})

// Tag editing
const tagInput = ref('')
const tagInputRef = ref<HTMLInputElement | null>(null)
const showTagInput = ref(false)

const tagSuggestions = computed(() => {
  if (!tagInput.value || !currentPhoto.value) return []
  const q = tagInput.value.toLowerCase()
  const currentTags = new Set(displayTags.value.map(tag => tag.id))
  return props.allTags
    .filter(t => !t.fixed && t.enabled !== false && t.name.toLowerCase().includes(q) && !currentTags.has(t.id))
    .slice(0, 5)
})

function toggleTagInput() {
  showTagInput.value = !showTagInput.value
  if (showTagInput.value) {
    nextTick(() => tagInputRef.value?.focus())
  } else {
    tagInput.value = ''
  }
}

function handleAddTag(tagName: string) {
  const name = tagName.trim()
  const resolved = photosStore.resolveTag(name)
  if (name && currentPhoto.value && !busy.value && !resolved.fixed && resolved.enabled && !displayTags.value.some(tag => tag.id === resolved.id)) {
    emit('addTag', currentPhoto.value.id, resolved.id)
  }
}

function handleRemoveTag(tag: string) {
  if (currentPhoto.value && !busy.value && !photosStore.resolveTag(tag).fixed) {
    emit('removeTag', currentPhoto.value.id, tag)
  }
}

function handleTagKeydown(e: KeyboardEvent) {
  if (e.key === 'Enter') {
    e.preventDefault()
    if (tagSuggestions.value.length > 0) {
      handleAddTag(tagSuggestions.value[0].id)
    } else if (tagInput.value.trim()) {
      handleAddTag(tagInput.value)
    }
  } else if (e.key === 'Escape') {
    showTagInput.value = false
    tagInput.value = ''
  }
}

watch([() => currentPhoto.value?.id, () => currentPhoto.value?.tags, () => props.visible], () => {
  tagInput.value = ''
  showTagInput.value = false
})

onMounted(() => {
  document.addEventListener('keydown', handleKeydown)
})

onUnmounted(() => {
  document.removeEventListener('keydown', handleKeydown)
})
</script>

<template>
  <Teleport to="body">
    <Transition name="lb-fade">
      <div
        v-if="visible"
        class="lb-overlay"
        @click="handleOverlayClick"
        @touchstart="handleTouchStart"
        @touchend="handleTouchEnd"
      >
        <!-- Top Bar -->
        <div class="lb-top">
          <span class="lb-counter">{{ currentIndex + 1 }} / {{ photos.length }}</span>
          <div class="lb-actions">
            <button class="lb-action-btn" :class="{ active: currentPhoto?.is_favorite }" :disabled="busy" :title="t(currentPhoto?.is_favorite ? 'photos.action.unfavorite' : 'photos.action.favorite')" @click="handleToggleFavorite">
              <Heart :size="18" :fill="currentPhoto?.is_favorite ? 'currentColor' : 'none'" />
            </button>
            <button class="lb-action-btn" @click="handleDownload">
              <Download :size="18" />
            </button>
            <button v-if="currentPhoto?.source === 'manual'" class="lb-action-btn danger" :disabled="busy" :title="t('common.action.delete')" @click="handleDelete">
              <Trash2 :size="18" />
            </button>
            <button class="lb-action-btn" @click="close">
              <X :size="18" />
            </button>
          </div>
        </div>

        <!-- Image -->
        <div class="lb-body">
          <button v-if="hasPrev" class="lb-nav lb-prev" @click="prev">
            <ChevronLeft :size="28" />
          </button>

          <div class="lb-image-wrap">
            <MediaDisplay
              v-if="currentPhoto?.type === 'image'"
              :src="currentPhoto.url"
              :alt="currentPhoto.name"
              class="lb-image"
            />
            <MediaDisplay
              v-else-if="currentPhoto?.type === 'video'"
              type="video"
              :key="currentPhoto.id"
              :src="currentPhoto.url"
              class="lb-image"
              controls
              playsinline
              preload="metadata"
            />
          </div>

          <button v-if="hasNext" class="lb-nav lb-next" @click="next">
            <ChevronRight :size="28" />
          </button>
        </div>

        <!-- Bottom Info + Tags -->
        <div v-if="currentPhoto" class="lb-bottom">
          <span class="lb-name">{{ photosStore.getPhotoDisplayName(currentPhoto) }}</span>
          <span class="lb-date">{{ formattedDate }}</span>

          <!-- 标签显示 + 编辑 -->
          <div class="lb-tags-area">
            <div class="lb-tags">
              <span
                v-for="tag in displayTags"
                :key="tag.id"
                class="lb-tag"
                :style="{
                  '--tag-color': tag.color,
                  '--tag-bg': tag.color + '33',
                }"
              >
                <span class="lb-tag-dot" :style="{ background: tag.color }"></span>
                {{ tag.label }}
                <button v-if="!tag.fixed" class="lb-tag-remove" :disabled="busy" :title="t('photos.tag.remove')" @click="handleRemoveTag(tag.id)">
                  <X :size="10" />
                </button>
              </span>
              <button class="lb-tag-add" :disabled="busy" :title="t('photos.tag.add')" @click="toggleTagInput">
                <Plus :size="12" />
              </button>
            </div>

            <!-- 标签输入框 + 自动补全 -->
            <div v-if="showTagInput" class="lb-tag-input-wrap">
              <input
                ref="tagInputRef"
                v-model="tagInput"
                :disabled="busy"
                type="text"
                :placeholder="t('photos.tag.addPlaceholder')"
                class="lb-tag-input"
                @keydown="handleTagKeydown"
              />
              <div v-if="tagSuggestions.length > 0" class="lb-tag-suggestions">
                <button
                  v-for="suggestion in tagSuggestions"
                  :key="suggestion.id"
                  class="lb-suggestion"
                  :style="{ '--tag-color': suggestion.color }"
                  :disabled="busy"
                  @click="handleAddTag(suggestion.id)"
                >
                  <span class="lb-suggestion-dot" :style="{ background: suggestion.color }"></span>
                  <span>{{ suggestion.name }}</span>
                  <span class="lb-suggestion-count">{{ suggestion.count }}</span>
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.lb-overlay {
  position: fixed;
  inset: 0;
  z-index: 9999;
  background: rgba(0, 0, 0, 0.92);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  backdrop-filter: blur(8px);
}

.lb-fade-enter-active,
.lb-fade-leave-active {
  transition: opacity var(--duration-normal) var(--ease-out);
}

.lb-fade-enter-from,
.lb-fade-leave-to {
  opacity: 0;
}

.lb-top {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 12px 16px;
  z-index: 2;
}

.lb-counter {
  font-size: 13px;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.7);
  font-family: var(--font-handwrite);
}

.lb-actions {
  display: flex;
  gap: 8px;
}

.lb-action-btn {
  width: 36px;
  height: 36px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 50%;
  border: none;
  background: rgba(255, 255, 255, 0.12);
  color: rgba(255, 255, 255, 0.8);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto !important;
}

.lb-action-btn:hover {
  background: rgba(255, 255, 255, 0.25);
  color: white;
}

.lb-action-btn.active {
  color: var(--color-error);
}

.lb-action-btn.danger:hover {
  background: var(--color-error);
  color: white;
}

.lb-body {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  position: relative;
  width: 100%;
  min-height: 0;
  padding: 60px 60px 80px;
}

@media (max-width: 768px) {
  .lb-body {
    padding: 50px 12px 100px;
  }
}

.lb-image-wrap {
  max-width: 100%;
  max-height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
}

.lb-image {
  max-width: 100%;
  max-height: 70vh;
  object-fit: contain;
  border-radius: 4px;
  user-select: none;
  -webkit-user-drag: none;
}

@media (max-width: 768px) {
  .lb-image {
    max-height: 60vh;
  }
}

.lb-nav {
  position: absolute;
  top: 50%;
  transform: translateY(-50%);
  width: 44px;
  height: 44px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 50%;
  border: none;
  background: rgba(255, 255, 255, 0.1);
  color: rgba(255, 255, 255, 0.7);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  z-index: 2;
  min-height: auto !important;
}

.lb-nav:hover {
  background: rgba(255, 255, 255, 0.25);
  color: white;
}

.lb-prev {
  left: 16px;
}

.lb-next {
  right: 16px;
}

@media (max-width: 768px) {
  .lb-prev { left: 4px; }
  .lb-next { right: 4px; }
  .lb-nav {
    width: 36px;
    height: 36px;
  }
}

.lb-bottom {
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  padding: 16px;
  z-index: 2;
}

.lb-name {
  font-size: 15px;
  font-weight: 700;
  color: rgba(255, 255, 255, 0.9);
  font-family: var(--font-handwrite);
}

.lb-date {
  font-size: 12px;
  color: rgba(255, 255, 255, 0.5);
}

.lb-tags {
  display: flex;
  gap: 6px;
  flex-wrap: wrap;
  justify-content: center;
}

.lb-tag {
  padding: 2px 10px;
  border-radius: var(--radius-full);
  font-size: 11px;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.8);
  background: rgba(255, 255, 255, 0.12);
  backdrop-filter: blur(4px);
}

/* 标签编辑区 */
.lb-tags-area {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  width: 100%;
  max-width: 500px;
}

.lb-tags {
  display: flex;
  gap: 6px;
  flex-wrap: wrap;
  justify-content: center;
  align-items: center;
}

.lb-tag {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 3px 8px;
  border-radius: var(--radius-full);
  font-size: 11px;
  font-weight: 600;
  color: rgba(255, 255, 255, 0.9);
  background: var(--tag-bg, rgba(255, 255, 255, 0.12));
  backdrop-filter: blur(4px);
  transition: all var(--duration-fast);
}

.lb-tag:hover {
  background: rgba(255, 255, 255, 0.2);
}

.lb-tag-dot {
  width: 6px;
  height: 6px;
  border-radius: var(--radius-full);
  flex-shrink: 0;
}

.lb-tag-remove {
  width: 14px;
  height: 14px;
  border-radius: var(--radius-full);
  border: none;
  background: rgba(255, 255, 255, 0.2);
  color: rgba(255, 255, 255, 0.7);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  min-height: auto;
  padding: 0;
  opacity: 0;
  transition: all var(--duration-fast);
}

.lb-tag:hover .lb-tag-remove {
  opacity: 1;
}

.lb-tag-remove:hover {
  background: var(--color-error);
  color: white;
}

.lb-tag-add {
  width: 22px;
  height: 22px;
  border-radius: var(--radius-full);
  border: 1.5px dashed rgba(255, 255, 255, 0.3);
  background: transparent;
  color: rgba(255, 255, 255, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  min-height: auto;
  padding: 0;
  transition: all var(--duration-fast);
}

.lb-tag-add:hover {
  border-color: rgba(255, 255, 255, 0.6);
  color: rgba(255, 255, 255, 0.8);
  background: rgba(255, 255, 255, 0.1);
}

.lb-tag-input-wrap {
  position: relative;
  width: 100%;
  max-width: 300px;
}

.lb-tag-input {
  width: 100%;
  height: 30px;
  padding: 0 12px;
  border-radius: var(--radius-full);
  border: 1.5px solid rgba(255, 255, 255, 0.3);
  background: rgba(0, 0, 0, 0.4);
  backdrop-filter: blur(8px);
  font-size: 12px;
  font-family: var(--font-handwrite);
  color: white;
  outline: none;
  box-sizing: border-box;
}

.lb-tag-input::placeholder {
  color: rgba(255, 255, 255, 0.4);
}

.lb-tag-input:focus {
  border-color: rgba(255, 255, 255, 0.6);
}

.lb-tag-suggestions {
  position: absolute;
  bottom: calc(100% + 4px);
  left: 0;
  right: 0;
  background: rgba(30, 30, 30, 0.95);
  backdrop-filter: blur(8px);
  border-radius: 8px;
  border: 1px solid rgba(255, 255, 255, 0.15);
  overflow: hidden;
  z-index: 10;
}

.lb-suggestion {
  display: flex;
  align-items: center;
  gap: 8px;
  width: 100%;
  padding: 8px 12px;
  border: none;
  background: transparent;
  color: rgba(255, 255, 255, 0.8);
  font-size: 12px;
  font-family: var(--font-handwrite);
  cursor: pointer;
  min-height: auto;
  text-align: left;
  transition: background var(--duration-fast);
}

.lb-suggestion:hover {
  background: rgba(255, 255, 255, 0.1);
}

.lb-suggestion-dot {
  width: 8px;
  height: 8px;
  border-radius: var(--radius-full);
  flex-shrink: 0;
}

.lb-suggestion-count {
  margin-left: auto;
  font-size: 10px;
  opacity: 0.5;
}
</style>
