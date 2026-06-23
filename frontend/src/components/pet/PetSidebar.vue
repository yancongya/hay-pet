<script setup lang="ts">
import { ref, computed } from 'vue'
import { usePetStore } from '@/stores/pet'
import { useRouter, useRoute } from 'vue-router'
import {
  PlusOutlined,
  UserOutlined,
  SettingOutlined,
  EllipsisOutlined,
} from '@ant-design/icons-vue'
import { message } from 'ant-design-vue'

const router = useRouter()
const route = useRoute()
const petStore = usePetStore()
const showAddModal = ref(false)
const newPetName = ref('')
const newPetType = ref('cat')

const petTypes = [
  { value: 'cat', label: '猫', emoji: '🐱' },
  { value: 'dog', label: '狗', emoji: '🐶' },
  { value: 'bird', label: '鸟', emoji: '🐦' },
  { value: 'fish', label: '鱼', emoji: '🐟' },
  { value: 'rabbit', label: '兔', emoji: '🐰' },
  { value: 'hamster', label: '仓鼠', emoji: '🐹' },
  { value: 'other', label: '其他', emoji: '🐾' },
]

const currentPetId = computed({
  get: () => petStore.currentPetId,
  set: (id) => {
    petStore.setCurrentPet(id!)
    router.push(`/pet/${id}`)
  },
})

function getPetEmoji(type: string) {
  return petTypes.find(t => t.value === type)?.emoji || '🐾'
}

async function handleAddPet() {
  if (!newPetName.value.trim()) {
    message.error('请输入宠物名称')
    return
  }
  await petStore.addPet({
    name: newPetName.value.trim(),
    type: newPetType.value,
  })
  message.success('添加成功')
  showAddModal.value = false
  newPetName.value = ''
}
</script>

<template>
  <div class="pet-sidebar">
    <div class="sidebar-header">
      <div class="logo" @click="router.push('/')">
        <span class="logo-icon">🐾</span>
        <span class="logo-text">Hay!Pet</span>
      </div>
    </div>

    <div class="pet-list">
      <div class="pet-list-header">
        <span class="label">我的宠物</span>
        <a-button type="text" size="small" @click="showAddModal = true">
          <PlusOutlined />
        </a-button>
      </div>

      <div
        v-for="pet in petStore.pets"
        :key="pet.id"
        class="pet-item"
        :class="{ active: currentPetId === pet.id }"
        @click="currentPetId = pet.id"
      >
        <span class="pet-emoji">{{ getPetEmoji(pet.type) }}</span>
        <div class="pet-info">
          <span class="pet-name">{{ pet.name }}</span>
          <span class="pet-species">{{ pet.species || pet.type }}</span>
        </div>
      </div>

      <a-empty v-if="!petStore.hasPets" :image="null" description="暂无宠物">
        <a-button type="primary" size="small" @click="showAddModal = true">
          <PlusOutlined /> 添加
        </a-button>
      </a-empty>
    </div>

    <div class="sidebar-footer">
      <a-button type="text" block @click="router.push('/settings')">
        <SettingOutlined /> 设置
      </a-button>
    </div>

    <!-- 添加宠物弹窗 -->
    <a-modal v-model:open="showAddModal" title="添加宠物" @ok="handleAddPet">
      <a-form layout="vertical">
        <a-form-item label="宠物名称" required>
          <a-input v-model:value="newPetName" placeholder="输入宠物名称" />
        </a-form-item>
        <a-form-item label="宠物类型">
          <a-select v-model:value="newPetType">
            <a-select-option v-for="t in petTypes" :key="t.value" :value="t.value">
              {{ t.emoji }} {{ t.label }}
            </a-select-option>
          </a-select>
        </a-form-item>
      </a-form>
    </a-modal>
  </div>
</template>

<style scoped>
.pet-sidebar {
  width: 240px;
  height: 100vh;
  background: #fff;
  border-right: 1px solid #f0f0f0;
  display: flex;
  flex-direction: column;
  position: fixed;
  left: 0;
  top: 0;
  z-index: 10;
}

.sidebar-header {
  padding: 16px;
  border-bottom: 1px solid #f0f0f0;
}

.logo {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
}

.logo-icon {
  font-size: 24px;
}

.logo-text {
  font-size: 18px;
  font-weight: 700;
  color: #1c1917;
}

.pet-list {
  flex: 1;
  overflow-y: auto;
  padding: 8px;
}

.pet-list-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 8px;
  margin-bottom: 4px;
}

.pet-list-header .label {
  font-size: 12px;
  font-weight: 500;
  color: #78716c;
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.pet-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px;
  border-radius: 10px;
  cursor: pointer;
  transition: all 0.2s ease;
}

.pet-item:hover {
  background: #fafafa;
}

.pet-item.active {
  background: #fff7ed;
}

.pet-item.active .pet-name {
  color: #f59e0b;
  font-weight: 600;
}

.pet-emoji {
  font-size: 28px;
  line-height: 1;
}

.pet-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.pet-name {
  font-size: 14px;
  font-weight: 500;
  color: #1c1917;
}

.pet-species {
  font-size: 12px;
  color: #a8a29e;
}

.sidebar-footer {
  padding: 12px;
  border-top: 1px solid #f0f0f0;
}
</style>
