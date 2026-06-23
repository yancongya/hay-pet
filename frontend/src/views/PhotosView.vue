<script setup lang="ts">
import { usePhotosStore } from '@/stores/photos'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined, PictureOutlined } from '@ant-design/icons-vue'

const photosStore = usePhotosStore()
const petStore = usePetStore()
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div>
        <h1>照片相册</h1>
        <p>{{ petStore.currentPet?.name || '宠物' }}的照片</p>
      </div>
      <a-button type="primary"><PlusOutlined /> 上传照片</a-button>
    </div>

    <!-- 照片网格 -->
    <a-card>
      <a-empty v-if="photosStore.currentPhotos.length === 0" description="暂无照片">
        <a-button type="primary"><PlusOutlined /> 上传第一张照片</a-button>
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
.page-header h1 { font-size: 24px; font-weight: 600; color: #1c1917; margin: 0 0 4px 0; }
.page-header p { font-size: 14px; color: #78716c; margin: 0; }
.photo-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(200px, 1fr)); gap: 16px; }
.photo-card { border-radius: 12px; overflow: hidden; border: 1px solid #f0f0f0; cursor: pointer; transition: transform 0.2s; }
.photo-card:hover { transform: translateY(-2px); box-shadow: 0 4px 12px rgba(0,0,0,0.1); }
.photo-card img { width: 100%; height: 160px; object-fit: cover; }
.photo-info { padding: 12px; }
.photo-name { font-size: 14px; font-weight: 500; color: #1c1917; display: block; }
.photo-date { font-size: 12px; color: #a8a29e; }
</style>
