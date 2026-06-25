<script setup lang="ts">
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { Search, Grid3X3, Clock, LayoutGrid, X } from 'lucide-vue-next'

const { t } = useI18n()

const props = defineProps<{
  searchQuery: string
  filterSource: string
  filterTag: string
  viewMode: 'grid' | 'timeline' | 'waterfall'
  tags: string[]
  recordPhotoCount: number
}>()

const emit = defineEmits<{
  'update:searchQuery': [value: string]
  'update:filterSource': [value: string]
  'update:filterTag': [value: string]
  'update:viewMode': [value: 'grid' | 'timeline' | 'waterfall']
}>()

const sourceOptions = computed(() => [
  { key: 'all', label: t('photos.filter.all') },
  { key: 'manual', label: t('photos.filter.manual') },
  { key: 'record', label: t('photos.filter.record'), badge: props.recordPhotoCount },
])

const viewModes = computed(() => [
  { key: 'grid' as const, icon: Grid3X3, label: t('photos.view.grid') },
  { key: 'timeline' as const, icon: Clock, label: t('photos.view.timeline') },
  { key: 'waterfall' as const, icon: LayoutGrid, label: t('photos.view.waterfall') },
])

function onSearchInput(e: Event) {
  emit('update:searchQuery', (e.target as HTMLInputElement).value)
}

function clearSearch() {
  emit('update:searchQuery', '')
}

function selectSource(key: string) {
  emit('update:filterSource', key)
}

function selectTag(tag: string) {
  emit('update:filterTag', props.filterTag === tag ? '' : tag)
}

function selectViewMode(mode: 'grid' | 'timeline' | 'waterfall') {
  emit('update:viewMode', mode)
}
</script>

<template>
  <div class="filter-bar">
    <!-- Search Input -->
    <div class="search-wrap">
      <Search :size="16" class="search-icon" />
      <input
        type="text"
        class="search-input"
        :placeholder="t('photos.filter.searchPlaceholder')"
        :value="searchQuery"
        @input="onSearchInput"
      />
      <button v-if="searchQuery" class="search-clear" @click="clearSearch">
        <X :size="14" />
      </button>
    </div>

    <div class="filter-row">
      <!-- Source Filter -->
      <div class="source-filter">
        <button
          v-for="opt in sourceOptions"
          :key="opt.key"
          class="source-btn"
          :class="{ active: filterSource === opt.key }"
          @click="selectSource(opt.key)"
        >
          <span>{{ opt.label }}</span>
          <span v-if="opt.badge !== undefined" class="source-badge">{{ opt.badge }}</span>
        </button>
      </div>

      <!-- View Mode Switch -->
      <div class="view-switch">
        <button
          v-for="mode in viewModes"
          :key="mode.key"
          class="view-btn"
          :class="{ active: viewMode === mode.key }"
          :title="mode.label"
          @click="selectViewMode(mode.key)"
        >
          <component :is="mode.icon" :size="14" />
        </button>
      </div>
    </div>

    <!-- Tag Chips -->
    <div v-if="tags.length > 0" class="tag-chips">
      <button
        class="tag-chip"
        :class="{ active: filterTag === '' }"
        @click="selectTag('')"
      >
        {{ t('photos.filter.allTags') }}
      </button>
      <button
        v-for="tag in tags"
        :key="tag"
        class="tag-chip"
        :class="{ active: filterTag === tag }"
        @click="selectTag(tag)"
      >
        {{ tag }}
      </button>
    </div>
  </div>
</template>

<style scoped>
.filter-bar {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.search-wrap {
  position: relative;
  display: flex;
  align-items: center;
}

.search-icon {
  position: absolute;
  left: 12px;
  color: var(--color-text-tertiary);
  pointer-events: none;
}

.search-input {
  width: 100%;
  height: 40px;
  padding: 0 36px 0 38px;
  border-radius: var(--sketch-radius-sm);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  font-size: 14px;
  font-family: var(--font-handwrite);
  color: var(--color-text);
  outline: none;
  transition: border-color var(--duration-fast) var(--ease-out);
}

.search-input::placeholder {
  color: var(--color-text-tertiary);
}

.search-input:focus {
  border-color: var(--color-primary);
}

.search-clear {
  position: absolute;
  right: 8px;
  width: 24px;
  height: 24px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 50%;
  border: none;
  background: var(--color-border);
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
}

.search-clear:hover {
  background: var(--color-primary);
  color: white;
}

.filter-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  flex-wrap: wrap;
}

.source-filter {
  display: flex;
  gap: 2px;
  padding: 3px;
  background: var(--color-bg);
  border-radius: 12px;
  border: 1.5px solid var(--color-border);
}

.source-btn {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 6px 14px;
  border-radius: 10px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: transparent;
  border: none;
  cursor: pointer;
  transition: all 0.15s;
  font-family: var(--font-handwrite);
  min-height: auto !important;
}

.source-btn.active {
  background: var(--color-primary);
  color: white;
}

.source-btn:hover:not(.active) {
  color: var(--color-primary);
}

.source-badge {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 18px;
  height: 18px;
  padding: 0 5px;
  border-radius: 9px;
  font-size: 10px;
  font-weight: 700;
  background: rgba(255, 255, 255, 0.3);
  color: inherit;
}

.source-btn:not(.active) .source-badge {
  background: var(--color-border);
  color: var(--color-text-secondary);
}

.view-switch {
  display: flex;
  gap: 2px;
  padding: 3px;
  background: var(--color-bg);
  border-radius: 10px;
  border: 1.5px solid var(--color-border);
}

.view-btn {
  width: 32px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 8px;
  border: none;
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all 0.15s;
  min-height: auto !important;
}

.view-btn.active {
  background: var(--color-primary);
  color: white;
}

.view-btn:hover:not(.active) {
  color: var(--color-primary);
}

.tag-chips {
  display: flex;
  gap: 6px;
  overflow-x: auto;
  padding-bottom: 2px;
  -webkit-overflow-scrolling: touch;
  scrollbar-width: none;
}

.tag-chips::-webkit-scrollbar {
  display: none;
}

.tag-chip {
  flex-shrink: 0;
  padding: 4px 12px;
  border-radius: var(--radius-full);
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  cursor: pointer;
  transition: all 0.15s;
  font-family: var(--font-handwrite);
  white-space: nowrap;
  min-height: auto !important;
}

.tag-chip.active {
  background: var(--color-primary-bg);
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.tag-chip:hover:not(.active) {
  border-color: var(--color-primary);
  color: var(--color-primary);
}
</style>
