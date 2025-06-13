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
  padding: 24px;
  max-width: 1400px;
  margin: 0 auto;
  background: linear-gradient(135deg, #f5f7fa 0%, #c3cfe2 100%);
  min-height: calc(100vh - 60px);
}

.dashboard-container {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(350px, 1fr));
  gap: 24px;
  animation: fadeInUp 0.6s ease-out;
}

.dashboard-block {
  border-radius: 16px;
  overflow: hidden;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  transform: translateY(0);
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.08);
}

.dashboard-block:hover {
  transform: translateY(-8px);
  box-shadow: 0 12px 40px rgba(0, 0, 0, 0.15);
}

/* 动画效果 */
@keyframes fadeInUp {
  from {
    opacity: 0;
    transform: translateY(30px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

/* 响应式设计 */
@media (max-width: 768px) {
  .home {
    padding: 16px;
  }
  
  .dashboard-container {
    grid-template-columns: 1fr;
    gap: 16px;
  }
}
</style>