<template>
  <el-card class="dashboard-card weight-trend-card" shadow="hover">
    <template #header>
      <div class="card-header">
        <span class="card-title">体重变化趋势</span>
        <el-button type="primary" link @click="router.push('/weight-tracking')">
          <el-icon><TrendCharts /></el-icon>
          查看详细
        </el-button>
      </div>
    </template>
    <div class="weight-trend-content">
      <div v-if="weightChartData.labels.length" class="chart-container">
        <div class="chart-placeholder">
          <!-- 这里将来集成图表库 -->
          <div class="mock-chart">
            <div class="chart-title">体重趋势图</div>
            <div class="chart-data">
              <div v-for="(label, index) in weightChartData.labels.slice(-5)" :key="index" class="data-point">
                <span class="date">{{ label }}</span>
                <span class="weight">{{ formatWeightDisplay(weightChartData.datasets[0].data[index]) }}</span>
              </div>
            </div>
          </div>
        </div>
        <div class="weight-stats">
          <div class="stat-item">
            <span class="stat-label">最新体重</span>
            <span class="stat-value">{{ formatWeightDisplay(latestWeight) }}</span>
          </div>
          <div class="stat-item">
            <span class="stat-label">变化趋势</span>
            <span class="stat-value" :class="weightTrendClass">{{ weightTrend }}</span>
          </div>
          <div class="stat-item">
            <span class="stat-label">记录数量</span>
            <span class="stat-value">{{ weightRecords.length }} 条</span>
          </div>
        </div>
      </div>
      <el-empty v-else description="暂无体重数据">
        <el-button type="primary" @click="router.push('/weight-tracking')">
          <el-icon><Plus /></el-icon>
          添加体重记录
        </el-button>
      </el-empty>
    </div>
  </el-card>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, watch } from 'vue';
import { useRouter } from 'vue-router';
import { TrendCharts, Plus } from '@element-plus/icons-vue';
import { usePetStore } from '@/stores/pet';
import { supabase } from '@/utils/supabase';
import { formatWeight, globalSettings } from '@/utils/settings';
import type { DashboardBlock } from '@/types/dashboard';

interface Props {
  blockConfig: DashboardBlock;
}

defineProps<Props>();

const router = useRouter();
const petStore = usePetStore();

const weightRecords = ref<any[]>([]);
const loading = ref(false);

const currentPet = computed(() => petStore.currentPet);

const weightChartData = computed(() => {
  if (!weightRecords.value.length) {
    return { labels: [], datasets: [{ data: [] }] };
  }
  
  const sortedRecords = [...weightRecords.value]
    .sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime());
  
  return {
    labels: sortedRecords.map(record => formatDate(record.date)),
    datasets: [{
      data: sortedRecords.map(record => record.weight),
      label: `体重 (${globalSettings.weightUnit})`
    }]
  };
});

const latestWeight = computed(() => {
  if (!weightRecords.value.length) return null;
  const latest = weightRecords.value
    .sort((a, b) => new Date(b.date).getTime() - new Date(a.date).getTime())[0];
  return latest?.weight_kg || null;
});

const weightTrend = computed(() => {
  if (weightRecords.value.length < 2) return '数据不足';
  
  const sorted = [...weightRecords.value]
    .sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime());
  
  const latest = sorted[sorted.length - 1]?.weight;
  const previous = sorted[sorted.length - 2]?.weight;
  
  if (!latest || !previous) return '数据不足';
  
  const diff = latest - previous;
  if (Math.abs(diff) < 0.1) return '稳定';
  return diff > 0 ? '上升' : '下降';
});

const weightTrendClass = computed(() => {
  const trend = weightTrend.value;
  if (trend === '上升') return 'trend-up';
  if (trend === '下降') return 'trend-down';
  return 'trend-stable';
});

async function fetchWeightRecords() {
  if (!currentPet.value?.id) return;
  
  loading.value = true;
  try {
    const { data, error } = await supabase
      .from('weight_records')
      .select('*')
      .eq('pet_id', currentPet.value.id)
      .order('date', { ascending: false })
      .limit(10);
    
    if (error) throw error;
    weightRecords.value = data || [];
  } catch (error) {
    console.error('获取体重记录失败:', error);
  } finally {
    loading.value = false;
  }
}

function formatWeightDisplay(weight: number | null): string {
  if (!weight) return '未记录';
  return formatWeight(weight);
}

function formatDate(date: string): string {
  return new Date(date).toLocaleDateString('zh-CN', {
    month: 'short',
    day: 'numeric'
  });
}

onMounted(() => {
  fetchWeightRecords();
});

// 监听当前宠物变化
watch(currentPet, (newPet) => {
  if (newPet) {
    fetchWeightRecords();
  } else {
    weightRecords.value = [];
  }
}, { immediate: true });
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

.weight-trend-content {
  padding: 0;
}

.chart-container {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.chart-placeholder {
  height: 200px;
  background: var(--el-bg-color-page);
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: center;
}

.mock-chart {
  text-align: center;
  width: 100%;
  padding: 20px;
}

.chart-title {
  font-size: 14px;
  color: var(--el-text-color-secondary);
  margin-bottom: 16px;
}

.chart-data {
  display: flex;
  justify-content: space-around;
  align-items: end;
  height: 120px;
}

.data-point {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
}

.date {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.weight {
  font-size: 14px;
  font-weight: 500;
  color: var(--el-color-primary);
  padding: 4px 8px;
  background: var(--el-color-primary-light-9);
  border-radius: 4px;
}

.weight-stats {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 16px;
}

.stat-item {
  text-align: center;
  padding: 12px;
  background: var(--el-bg-color-page);
  border-radius: 6px;
}

.stat-label {
  display: block;
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-bottom: 4px;
}

.stat-value {
  display: block;
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.trend-up {
  color: var(--el-color-danger);
}

.trend-down {
  color: var(--el-color-success);
}

.trend-stable {
  color: var(--el-color-info);
}

@media (max-width: 768px) {
  .weight-stats {
    grid-template-columns: 1fr;
  }
  
  .chart-data {
    flex-wrap: wrap;
    height: auto;
    gap: 8px;
  }
}
</style>