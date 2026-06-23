<script setup lang="ts">
import { useRouter } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined } from '@ant-design/icons-vue'
import { ref } from 'vue'

const router = useRouter()
const petStore = usePetStore()
const showAddModal = ref(false)

function getPetEmoji(type: string) {
  const emojis: Record<string, string> = {
    cat: '🐱', dog: '🐶', bird: '🐦', fish: '🐟',
    rabbit: '🐰', hamster: '🐹', other: '🐾'
  }
  return emojis[type] || '🐾'
}

function selectPet(id: string) {
  petStore.setCurrentPet(id)
  router.push(`/pet/${id}`)
}
</script>

<template>
  <div class="home">
    <div class="welcome">
      <div class="welcome-content">
        <span class="welcome-icon">🐾</span>
        <h1>欢迎使用 Hay!Pet</h1>
        <p>选择一只宠物开始，或添加一只新宠物</p>
      </div>
    </div>

    <div class="pet-grid" v-if="petStore.hasPets">
      <div
        v-for="pet in petStore.pets"
        :key="pet.id"
        class="pet-card"
        @click="selectPet(pet.id)"
      >
        <span class="pet-emoji">{{ getPetEmoji(pet.type) }}</span>
        <h3>{{ pet.name }}</h3>
        <p>{{ pet.species || pet.type }}</p>
      </div>

      <div class="pet-card add-card" @click="showAddModal = true">
        <PlusOutlined style="font-size: 32px; color: #d6d3d1" />
        <h3>添加宠物</h3>
      </div>
    </div>

    <div v-else class="empty-state">
      <a-button type="primary" size="large" @click="showAddModal = true">
        <PlusOutlined /> 添加第一只宠物
      </a-button>
    </div>
  </div>
</template>

<style scoped>
.home {
  min-height: 100vh;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 48px 24px;
}

.welcome {
  text-align: center;
  margin-bottom: 48px;
}

.welcome-icon {
  font-size: 64px;
  display: block;
  margin-bottom: 24px;
}

.welcome h1 {
  font-size: 32px;
  font-weight: 700;
  color: #1c1917;
  margin: 0 0 8px 0;
}

.welcome p {
  font-size: 16px;
  color: #78716c;
  margin: 0;
}

.pet-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(200px, 1fr));
  gap: 16px;
  max-width: 800px;
  width: 100%;
}

.pet-card {
  background: #fff;
  border-radius: 16px;
  padding: 24px;
  text-align: center;
  cursor: pointer;
  transition: all 0.2s ease;
  border: 1px solid #f0f0f0;
}

.pet-card:hover {
  transform: translateY(-4px);
  box-shadow: 0 8px 24px rgba(0, 0, 0, 0.08);
}

.pet-card .pet-emoji {
  font-size: 48px;
  display: block;
  margin-bottom: 12px;
}

.pet-card h3 {
  font-size: 18px;
  font-weight: 600;
  color: #1c1917;
  margin: 0 0 4px 0;
}

.pet-card p {
  font-size: 14px;
  color: #78716c;
  margin: 0;
}

.add-card {
  border: 2px dashed #e7e5e4;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  min-height: 160px;
}

.add-card:hover {
  border-color: #f59e0b;
  background: #fffbeb;
}

.empty-state {
  margin-top: 32px;
}
</style>
