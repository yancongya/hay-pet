<template>
  <div class="home-view">
    <h2>宠物概览</h2>
    <el-row :gutter="20">
      <el-col :span="8">
        <el-card class="box-card">
          <template #header>
            <div class="card-header">
              <span>宠物信息</span>
              <el-button type="primary" link @click="goToPetProfile">编辑</el-button>
            </div>
          </template>
          <div v-if="currentPet">
            <p><strong>昵称:</strong> {{ currentPet.name }}</p>
            <p><strong>品种:</strong> {{ currentPet.species }}</p>
            <p><strong>年龄:</strong> {{ calculateAge(currentPet.birth_date) }}</p>
            <p><strong>体重:</strong> {{ formatWeight(currentPet.latest_weight_kg) }}</p>
          </div>
          <div v-else>
            <p>请先选择或添加一个宠物。</p>
          </div>
        </el-card>
      </el-col>
      <el-col :span="16">
        <el-card class="box-card">
          <template #header>
            <div class="card-header">
              <span>体重变化曲线 (最近7条)</span>
            </div>
          </template>
          <div>
            <Line v-if="weightChartData.labels.length" :data="weightChartData" :options="weightChartOptions" />
            <p v-else>暂无体重数据或数据不足以生成图表。</p>
          </div>
        </el-card>
      </el-col>
    </el-row>

    <el-divider />

    <h3>近期提醒 (最近5条未完成)</h3>
    <el-table :data="upcomingReminders" style="width: 100%" empty-text="暂无近期提醒">
      <el-table-column prop="title" label="标题" />
      <el-table-column prop="due_date" label="截止日期">
        <template #default="scope">
          {{ formatDate(scope.row.due_date) }}
        </template>
      </el-table-column>
      <el-table-column prop="priority" label="优先级" />
      <el-table-column label="操作">
        <template #default="scope">
          <el-button size="small" @click="toggleReminder(scope.row)" :type="scope.row.is_completed ? 'info' : 'success'">
            {{ scope.row.is_completed ? '标记未完成' : '标记完成' }}
          </el-button>
        </template>
      </el-table-column>
    </el-table>
  </div>
</template>

<script setup>
import { ref, onMounted, inject, computed, watch } from 'vue';
import { useRouter } from 'vue-router';
import { Line } from 'vue-chartjs';
import {
  Chart as ChartJS,
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  Title,
  Tooltip,
  Legend
} from 'chart.js';
import { globalSettings, formatWeight as formatWeightWithUnit, convertWeight } from '@/utils/settings';

ChartJS.register(
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  Title,
  Tooltip,
  Legend
);

const supabase = inject('supabase');
const router = useRouter();

const currentPet = ref(null);
const weightData = ref([]);
const upcomingReminders = ref([]);

// 从 localStorage 获取当前宠物 ID
const getCurrentPetId = () => localStorage.getItem('currentPetId');

const fetchPetDetails = async (petId) => {
  if (!petId) {
    currentPet.value = null;
    return;
  }
  try {
    const { data, error } = await supabase
      .from('pets')
      .select('*')
      .eq('id', petId)
      .single();
    if (error) throw error;
    currentPet.value = data;
    // 获取最新体重
    const { data: latestWeightData, error: latestWeightError } = await supabase
      .from('weight_records')
      .select('weight, date') // 从 weight_records 获取体重
      .eq('pet_id', petId)
      .order('date', { ascending: false })
      .limit(1)
      .single();
    if (latestWeightError && latestWeightError.code !== 'PGRST116') { // PGRST116: no rows found
        throw latestWeightError;
    }
    if (currentPet.value && latestWeightData) {
        currentPet.value.latest_weight_kg = latestWeightData.weight;
    }

  } catch (error) {
    console.error('获取宠物信息失败:', error.message);
    currentPet.value = null;
  }
};

const fetchWeightData = async (petId) => {
  if (!petId) {
    weightData.value = [];
    return;
  }
  try {
    const { data, error } = await supabase
      .from('weight_records')
      .select('date, weight') // 从 weight_records 获取体重
      .eq('pet_id', petId)
      .not('weight', 'is', null) // 确保 weight 不为 null
      .order('date', { ascending: true }); // 按日期升序排列
    if (error) throw error;
    weightData.value = data.sort((a, b) => new Date(a.date) - new Date(b.date)); // 按日期升序排列以便图表正确显示
  } catch (error) {
    console.error('获取体重数据失败:', error.message);
    weightData.value = [];
  }
};

const fetchUpcomingReminders = async (petId) => {
  if (!petId) {
    upcomingReminders.value = [];
    return;
  }
  try {
    const { data, error } = await supabase
      .from('reminders')
      .select('*')
      .eq('pet_id', petId)
      .eq('is_completed', false)
      .order('due_date', { ascending: true })
      .limit(5);
    if (error) throw error;
    upcomingReminders.value = data;
  } catch (error) {
    console.error('获取提醒事项失败:', error.message);
    upcomingReminders.value = [];
  }
};

const calculateAge = (birthDate) => {
  if (!birthDate) return '未知';
  const birth = new Date(birthDate);
  const today = new Date();
  let ageYears = today.getFullYear() - birth.getFullYear();
  let ageMonths = today.getMonth() - birth.getMonth();
  let ageDays = today.getDate() - birth.getDate();

  if (ageDays < 0) {
    ageMonths--;
    ageDays += new Date(today.getFullYear(), today.getMonth(), 0).getDate();
  }
  if (ageMonths < 0) {
    ageYears--;
    ageMonths += 12;
  }
  if (ageYears > 0) return `${ageYears}岁${ageMonths > 0 ? ` ${ageMonths}个月` : ''}`;
  if (ageMonths > 0) return `${ageMonths}个月${ageDays > 0 ? ` ${ageDays}天` : ''}`;
  return `${ageDays}天`;
};

const formatDate = (dateString) => {
  if (!dateString) return '';
  const date = new Date(dateString);
  return date.toLocaleDateString();
};

const formatWeight = (weightInGrams) => {
  if (!weightInGrams || weightInGrams === null) return 'N/A';
  // 体重存储单位为克，转换为设置的单位显示
  const weightInKg = weightInGrams / 1000;
  return formatWeightWithUnit(weightInKg);
};

const weightChartData = computed(() => ({
  labels: weightData.value.map(d => formatDate(d.date)),
  datasets: [
    {
      label: `体重 (${globalSettings.weightUnit})`,
      backgroundColor: 'rgba(54, 162, 235, 0.2)',
      borderColor: 'rgba(54, 162, 235, 1)',
      data: weightData.value.map(d => convertWeight(d.weight / 1000, 'kg', globalSettings.weightUnit)), // 转换为设置的单位
      fill: false,
    }
  ]
}));

const weightChartOptions = ref({
  responsive: true,
  maintainAspectRatio: false,
  scales: {
    y: {
      beginAtZero: false
    }
  }
});

const goToPetProfile = () => {
  if (currentPet.value) {
    router.push({ name: 'PetProfile', params: { petId: currentPet.value.id } });
  }
};

const toggleReminder = async (reminder) => {
  try {
    const { data, error } = await supabase
      .from('reminders')
      .update({ is_completed: !reminder.is_completed })
      .eq('id', reminder.id)
      .select()
      .single();
    if (error) throw error;
    // 更新本地数据
    const petId = getCurrentPetId();
    fetchUpcomingReminders(petId);
  } catch (error) {
    console.error('更新提醒状态失败:', error.message);
  }
};


const loadDataForCurrentPet = async () => {
    const petId = getCurrentPetId();
    if (petId) {
        await fetchPetDetails(petId);
        await fetchWeightData(petId);
        await fetchUpcomingReminders(petId);
    } else {
        currentPet.value = null;
        weightData.value = [];
        upcomingReminders.value = [];
    }
};

onMounted(() => {
    loadDataForCurrentPet();
    // 监听 currentPetId 变化 (例如从 SidebarMenu 切换宠物后)
    window.addEventListener('currentPetChanged', loadDataForCurrentPet);
    // 监听体重更新事件
    window.addEventListener('weightUpdated', loadDataForCurrentPet);
    // 监听提醒状态变化事件
    window.addEventListener('reminderStatusChanged', loadDataForCurrentPet);
});

// 组件卸载时移除监听器
import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', loadDataForCurrentPet);
  window.removeEventListener('weightUpdated', loadDataForCurrentPet);
  window.removeEventListener('reminderStatusChanged', loadDataForCurrentPet);
});

// 如果直接通过路由进入，也尝试加载
watch(router.currentRoute, (to, from) => {
  if (to.name === 'Home') {
    loadDataForCurrentPet();
  }
}, { immediate: true });

</script>

<style scoped>
.home-view {
  padding: 20px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.box-card {
  margin-bottom: 20px;
}
</style>