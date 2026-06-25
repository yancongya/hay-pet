<script setup lang="ts">
import { useI18n } from 'vue-i18n'
import { usePhotosStore } from '@/stores/photos'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined, PictureOutlined } from '@ant-design/icons-vue'

const { t } = useI18n()
const photosStore = usePhotosStore()
const petStore = usePetStore()
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div>
        <h1>{{ t('photos.title') }}</h1>
        <p>{{ petStore.currentPet?.name || t('common.pet.default') }}{{ t('photos.subtitle') }}</p>
      </div>
      <a-button type="primary"><PlusOutlined /> {{ t('photos.action.upload') }}</a-button>
    </div>

    <!-- 照片网格 -->
    <a-card>
      <a-empty v-if="photosStore.currentPhotos.length === 0" :description="t('photos.empty.noPhotos')">
        <a-button type="primary"><PlusOutlined /> {{ t('photos.empty.uploadFirst') }}</a-button>
      </a-empty>
      <div v-else class="photo-grid">
        <div v-for="photo in photosStore.currentPhotos" :key="photo.id" class="photo-card">
          <img :src="photo.url" :alt="photo.name" />
          <div class="photo-info">
            <span class="photo-name">{{ photo.name }}</span>
            <span class="photo-date">{{ new Date(photo.created_at).toLocaleDateString() }}</span>
          </div>
        </div>
      </div>
    </a-card>
  </div>
</template>

<style scoped>
.page { display: flex; flex-direction: column; gap: 24px; }
.page-header { display: flex; align-items: center; justify-content: space-between; }
.page-header h1 { font-size: 24px; font-weight: 600; color: var(--color-text); margin: 0 0 4px 0; }
.page-header p { font-size: 14px; color: var(--color-text-secondary); margin: 0; }
.photo-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(200px, 1fr)); gap: 16px; }
.photo-card { border-radius: 12px; overflow: hidden; border: 1px solid var(--color-border); cursor: pointer; transition: transform 0.2s; }
.photo-card:hover { transform: translateY(-2px); box-shadow: var(--shadow-card); }
.photo-card img { width: 100%; height: 160px; object-fit: cover; }
.photo-info { padding: 12px; }
.photo-name { font-size: 14px; font-weight: 500; color: var(--color-text); display: block; }
.photo-date { font-size: 12px; color: var(--color-text-secondary); }
</style>
