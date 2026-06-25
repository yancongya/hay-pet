<script setup lang="ts">
import { Camera, Calendar, Video, Heart, Settings, Upload, LayoutGrid, Clock, Droplets } from 'lucide-vue-next'
import { useI18n } from 'vue-i18n'
import type { TagInfo } from '@/stores/photos'

const { t } = useI18n()

defineProps<{
  petName: string
  petAvatar?: string
  total: number
  thisMonth: number
  videoCount: number
  favoriteCount: number
  tags: TagInfo[]
  activeTags: string[]
  viewMode: 'grid' | 'timeline' | 'waterfall'
}>()

const emit = defineEmits<{
  tagToggle: [tag: string]
  clearTagFilter: []
  manageTags: []
  upload: []
  viewModeChange: [mode: 'grid' | 'timeline' | 'waterfall']
}>()

function getInitial(name: string): string {
  return name.charAt(0).toUpperCase()
}
</script>

<template>
  <div class="photo-hero">
    <!-- 第一行：宠物信息 + 操作按钮 -->
    <div class="hero-row-1">
      <div class="pet-info">
        <div class="pet-avatar">
          <img v-if="petAvatar" :src="petAvatar" :alt="petName" />
          <span v-else class="avatar-initial">{{ getInitial(petName) }}</span>
        </div>
        <h2 class="pet-name">{{ petName }}</h2>
      </div>
      <div class="top-actions">
        <div class="view-modes">
          <button
            class="btn-view"
            :class="{ active: viewMode === 'grid' }"
            :title="t('photos.view.grid')"
            @click="emit('viewModeChange', 'grid')"
          >
            <LayoutGrid :size="14" />
          </button>
          <button
            class="btn-view"
            :class="{ active: viewMode === 'timeline' }"
            :title="t('photos.view.timeline')"
            @click="emit('viewModeChange', 'timeline')"
          >
            <Clock :size="14" />
          </button>
          <button
            class="btn-view"
            :class="{ active: viewMode === 'waterfall' }"
            :title="t('photos.view.waterfall')"
            @click="emit('viewModeChange', 'waterfall')"
          >
            <Droplets :size="14" />
          </button>
        </div>
        <button class="btn-ghost" :title="t('photos.tag.manage')" @click="emit('manageTags')">
          <Settings :size="16" />
        </button>
        <button class="btn-primary-sm" @click="emit('upload')">
          <Upload :size="14" />
          <span>{{ t('photos.action.upload') }}</span>
        </button>
      </div>
    </div>

    <!-- 第二行：统计数据 -->
    <div class="hero-row-2">
      <div class="pet-stats">
        <span class="stat" :title="t('photos.hero.total')">
          <Camera :size="12" />
          <span>{{ total }}</span>
        </span>
        <span class="stat" :title="t('photos.hero.thisMonth')">
          <Calendar :size="12" />
          <span>{{ thisMonth }}</span>
        </span>
        <span class="stat" :title="t('photos.hero.videos')">
          <Video :size="12" />
          <span>{{ videoCount }}</span>
        </span>
        <span class="stat" :title="t('photos.hero.favorites')">
          <Heart :size="12" />
          <span>{{ favoriteCount }}</span>
        </span>
      </div>
    </div>

    <!-- 第三行：标签筛选 -->
    <div class="hero-row-3">
      <div class="tags-scroll">
        <button
          class="tag-chip"
          :class="{ active: activeTags.length === 0 }"
          @click="emit('clearTagFilter')"
        >
          <span>{{ t('photos.filter.all') }}</span>
        </button>
        <button
          v-for="tag in tags"
          :key="tag.name"
          class="tag-chip"
          :class="{ active: activeTags.includes(tag.name) }"
          @click="emit('tagToggle', tag.name)"
        >
          <span class="tag-dot" :style="{ background: tag.color }"></span>
          <span class="tag-name">{{ tag.name }}</span>
          <span class="tag-count">{{ tag.count }}</span>
        </button>
      </div>
    </div>
  </div>
</template>

<style scoped>
.photo-hero {
  display: flex;
  flex-direction: column;
  gap: 12px;
  padding: 16px;
  border-radius: var(--sketch-radius);
  border: 1.5px solid var(--color-border);
  background: var(--color-bg-elevated);
  box-shadow: var(--sketch-shadow);
}

/* 第一行：宠物信息 + 操作 */
.hero-row-1 {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}

.pet-info {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 0;
}

.pet-avatar {
  width: 36px;
  height: 36px;
  border-radius: var(--radius-full);
  overflow: hidden;
  border: 2px solid var(--color-primary);
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-primary-bg);
  flex-shrink: 0;
}

.pet-avatar img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.avatar-initial {
  font-size: 14px;
  font-weight: 700;
  color: var(--color-primary);
}

.pet-name {
  font-size: 15px;
  font-weight: 700;
  color: var(--color-text);
  margin: 0;
  line-height: 1.2;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.top-actions {
  display: flex;
  align-items: center;
  gap: 6px;
  flex-shrink: 0;
}

.btn-ghost {
  width: 30px;
  height: 30px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 6px;
  border: 1.5px solid var(--color-border);
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.btn-ghost:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

.btn-primary-sm {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 6px 10px;
  border-radius: 6px;
  font-size: 12px;
  font-weight: 600;
  color: white;
  background: var(--color-primary);
  border: none;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.btn-primary-sm:hover {
  background: var(--color-primary-hover);
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
}

.btn-primary-sm:active {
  transform: translateY(0);
}

/* 视图切换 */
.view-modes {
  display: flex;
  gap: 2px;
  padding: 2px;
  border-radius: 6px;
  border: 1px solid var(--color-border);
  background: var(--color-bg);
}

.btn-view {
  width: 26px;
  height: 26px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-radius: 4px;
  border: none;
  background: transparent;
  color: var(--color-text-tertiary);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
}

.btn-view:hover {
  color: var(--color-text);
  background: var(--color-bg-elevated);
}

.btn-view.active {
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

/* 第二行：统计 */
.hero-row-2 {
  padding-top: 8px;
  border-top: 1px solid var(--color-border);
}

.pet-stats {
  display: flex;
  align-items: center;
  gap: 16px;
}

.stat {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
}

.stat svg {
  color: var(--color-text-tertiary);
}

/* 第三行：标签 */
.hero-row-3 {
  padding-top: 8px;
  border-top: 1px solid var(--color-border);
}

.tags-scroll {
  display: flex;
  gap: 6px;
  overflow-x: auto;
  scrollbar-width: none;
  -ms-overflow-style: none;
  padding: 2px 0;
}

.tags-scroll::-webkit-scrollbar {
  display: none;
}

.tag-chip {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  padding: 5px 10px;
  border-radius: var(--radius-full);
  font-size: 11px;
  font-weight: 500;
  color: var(--color-text-secondary);
  background: var(--color-bg);
  border: 1.5px solid var(--color-border);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
  min-height: auto;
  white-space: nowrap;
}

.tag-chip:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

.tag-chip.active {
  background: var(--color-primary);
  border-color: var(--color-primary);
  color: white;
}

.tag-chip.active .tag-dot {
  background: white;
  opacity: 0.8;
}

.tag-dot {
  width: 6px;
  height: 6px;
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
  font-weight: 600;
}

/* 响应式 */
@media (max-width: 576px) {
  .photo-hero {
    padding: 12px;
    gap: 10px;
  }

  .btn-primary-sm span {
    display: none;
  }

  .btn-primary-sm {
    padding: 6px;
  }

  .pet-stats {
    gap: 12px;
  }

  .stat span {
    display: none;
  }
}
</style>
