<script setup lang="ts">
import type { Photo } from '@/stores/photos'
import PhotoCard from './PhotoCard.vue'

defineProps<{
  photos: Photo[]
}>()

const emit = defineEmits<{
  photoClick: [photo: Photo]
  toggleFavorite: [photo: Photo]
  delete: [photo: Photo]
}>()
</script>

<template>
  <div class="photo-grid">
    <PhotoCard
      v-for="photo in photos"
      :key="photo.id"
      :photo="photo"
      @click="emit('photoClick', photo)"
      @toggle-favorite="emit('toggleFavorite', photo)"
      @delete="emit('delete', photo)"
    />
  </div>
</template>

<style scoped>
.photo-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(180px, 1fr));
  gap: 12px;
}

@media (max-width: 576px) {
  .photo-grid {
    grid-template-columns: repeat(auto-fill, minmax(140px, 1fr));
    gap: 8px;
  }
}
</style>
