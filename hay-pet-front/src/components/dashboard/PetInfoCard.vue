<template>
  <el-card class="dashboard-card pet-info-card" shadow="hover">
    <template #header>
      <div class="card-header">
        <span class="card-title">宠物档案</span>
        <el-button type="primary" link @click="goToPetProfile">
          <el-icon><Edit /></el-icon>
          编辑档案
        </el-button>
      </div>
    </template>
    <div v-if="currentPet" class="pet-info-content">
      <div class="pet-avatar-section">
        <el-avatar :size="80" :src="currentPet.avatar_url" class="pet-avatar">
          <el-icon><User /></el-icon>
        </el-avatar>
        <div class="pet-basic-info">
          <h3 class="pet-name">{{ currentPet.name }}</h3>
          <p class="pet-species">{{ currentPet.type }}</p>
        </div>
      </div>
      <div class="pet-details">
        <div class="detail-item">
          <span class="detail-label">年龄</span>
          <span class="detail-value">{{ calculateAge(currentPet.birth_date) }}</span>
        </div>
        <div class="detail-item">
          <span class="detail-label">性别</span>
          <span class="detail-value">{{ currentPet.gender || '未知' }}</span>
        </div>
        <div class="detail-item">
          <span class="detail-label">当前体重</span>
          <span class="detail-value">{{ formatWeightDisplay(currentPet.latest_weight_kg) }}</span>
        </div>
        <div class="detail-item">
          <span class="detail-label">品种</span>
          <span class="detail-value">{{ currentPet.species || '未知' }}</span>
        </div>
      </div>
    </div>
    <div v-else class="no-pet-placeholder">
      <el-empty description="暂无宠物信息">
        <el-button type="primary" @click="router.push('/pets')">
          <el-icon><Plus /></el-icon>
          添加第一只宠物
        </el-button>
      </el-empty>
    </div>
  </el-card>
</template>

<script setup lang="ts">
import { computed } from 'vue';
import { useRouter } from 'vue-router';
import { Edit, User, Plus } from '@element-plus/icons-vue';
import { usePetStore } from '@/stores/pet';
import { formatWeight } from '@/utils/settings';
import type { DashboardBlock } from '@/types/dashboard';

interface Props {
  blockConfig: DashboardBlock;
}

defineProps<Props>();

const router = useRouter();
const petStore = usePetStore();

const currentPet = computed(() => petStore.currentPet);

function goToPetProfile() {
  router.push('/pet-profile');
}

function calculateAge(birthDate: string | null): string {
  if (!birthDate) return '未知';
  
  const birth = new Date(birthDate);
  const now = new Date();
  const diffTime = Math.abs(now.getTime() - birth.getTime());
  const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));
  
  if (diffDays < 30) {
    return `${diffDays}天`;
  } else if (diffDays < 365) {
    const months = Math.floor(diffDays / 30);
    return `${months}个月`;
  } else {
    const years = Math.floor(diffDays / 365);
    const months = Math.floor((diffDays % 365) / 30);
    return months > 0 ? `${years}岁${months}个月` : `${years}岁`;
  }
}

function formatWeightDisplay(weight: number | null): string {
  if (!weight) return '未记录';
  return formatWeight(weight);
}
</script>

<style scoped>
.dashboard-card {
  margin-bottom: 20px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.card-title {
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.pet-info-content {
  padding: 0;
}

.pet-avatar-section {
  display: flex;
  align-items: center;
  gap: 16px;
  margin-bottom: 20px;
}

.pet-avatar {
  flex-shrink: 0;
}

.pet-basic-info {
  flex: 1;
}

.pet-name {
  margin: 0 0 4px 0;
  font-size: 20px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.pet-species {
  margin: 0;
  color: var(--el-text-color-secondary);
  font-size: 14px;
}

.pet-details {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 12px;
}

.detail-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 8px 0;
  border-bottom: 1px solid var(--el-border-color-lighter);
}

.detail-label {
  color: var(--el-text-color-secondary);
  font-size: 14px;
}

.detail-value {
  color: var(--el-text-color-primary);
  font-weight: 500;
  font-size: 14px;
}

.no-pet-placeholder {
  padding: 20px 0;
}

@media (max-width: 768px) {
  .pet-details {
    grid-template-columns: 1fr;
  }
  
  .pet-avatar-section {
    flex-direction: column;
    text-align: center;
  }
}
</style>