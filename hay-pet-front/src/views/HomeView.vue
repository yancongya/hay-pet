<template>
  <div class="home">
    <!-- Dashboard 区域 -->
    <div class="dashboard-container">
      <!-- 动态渲染可见的板块 -->
      <component 
        v-for="block in visibleBlocks" 
        :key="block.id"
        :is="getBlockComponent(block.id)"
        :block-config="block"
        class="dashboard-block"
      />
    </div>
  </div>
</template>

<script setup lang="ts">
import { computed, onMounted, onBeforeUnmount } from 'vue';
import { useDashboardStore } from '@/stores/dashboard';
import { usePetStore } from '@/stores/pet';
import PetInfoCard from '@/components/dashboard/PetInfoCard.vue';
import WeightTrendCard from '@/components/dashboard/WeightTrendCard.vue';
import ExpenseOverviewCard from '@/components/dashboard/ExpenseOverviewCard.vue';
import RemindersCard from '@/components/dashboard/RemindersCard.vue';
import HealthSummaryCard from '@/components/dashboard/HealthSummaryCard.vue';
import HealthTimelineCard from '@/components/dashboard/HealthTimelineCard.vue';
import ActivityTrackingCard from '@/components/dashboard/ActivityTrackingCard.vue';
import NutritionAnalysisCard from '@/components/dashboard/NutritionAnalysisCard.vue';
import PhotoGalleryCard from '@/components/dashboard/PhotoGalleryCard.vue';

const dashboardStore = useDashboardStore();
const petStore = usePetStore();

// 计算属性
const visibleBlocks = computed(() => dashboardStore.visibleBlocks);

// 组件映射
const componentMap = {
  'pet-info': PetInfoCard,
  'weight-trend': WeightTrendCard,
  'expense-overview': ExpenseOverviewCard,
  'reminders': RemindersCard,
  'health-summary': HealthSummaryCard,
  'health-timeline': HealthTimelineCard,
  'activity-tracking': ActivityTrackingCard,
  'nutrition-analysis': NutritionAnalysisCard,
  'photo-gallery': PhotoGalleryCard
};

// 获取板块对应的组件
function getBlockComponent(blockId: string) {
  return componentMap[blockId as keyof typeof componentMap] || 'div';
}

// 处理宠物变更事件
const handlePetChanged = async () => {
  await petStore.fetchPets();
};

onMounted(async () => {
  dashboardStore.loadConfig();
  await petStore.fetchPets();
  
  // 监听宠物变更事件
  window.addEventListener('petChanged', handlePetChanged);
  window.addEventListener('currentPetChanged', handlePetChanged);
});

onBeforeUnmount(() => {
  window.removeEventListener('petChanged', handlePetChanged);
  window.removeEventListener('currentPetChanged', handlePetChanged);
});
</script>

<style scoped>
.home {
  padding: 20px;
  max-width: 1200px;
  margin: 0 auto;
}

.dashboard-container {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

.dashboard-block {
  border-radius: 12px;
  overflow: hidden;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .home {
    padding: 16px;
  }
  
  .dashboard-container {
    gap: 16px;
  }
}
</style>