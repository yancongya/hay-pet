<template>
  <div class="weight-tracking-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或管理体重记录"></el-empty>
    </div>
    <div v-else>
      <h2>体重追踪</h2>
      <el-row :gutter="20" style="margin-bottom: 20px;">
        <el-col :span="16">
          <el-card>
            <template #header>
              <div class="card-header">
                <span>体重变化曲线</span>
              </div>
            </template>
            <Line v-if="weightRecords.length > 0" :data="chartData" :options="chartOptions" style="height: 300px;" />
            <el-empty v-else description="暂无足够数据生成图表" style="height: 300px;"></el-empty>
          </el-card>
        </el-col>
        <el-col :span="8">
          <el-card>
            <template #header>
              <div class="card-header">
                <span>最新体重</span>
                <el-button type="primary" size="small" @click="openAddDialog">记录新体重</el-button>
              </div>
            </template>
            <div v-if="latestWeight">
              <p style="font-size: 24px; text-align: center;">
                {{ formatWeight(latestWeight.weight / 1000) }}
              </p>
              <p style="font-size: 14px; text-align: center; color: #909399;">
                记录于: {{ formatDate(latestWeight.date) }}
              </p>
            </div>
            <el-empty v-else description="暂无体重记录"></el-empty>
          </el-card>
        </el-col>
      </el-row>

      <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px;">
        <h3 style="margin: 0;">历史记录</h3>
        <div v-if="weightRecords.length > 0">
          <el-button 
            type="danger" 
            size="small" 
            :disabled="selectedRecords.length === 0"
            @click="batchDeleteRecords"
          >
            批量删除 ({{ selectedRecords.length }})
          </el-button>
        </div>
      </div>
      <el-table 
        :data="weightRecords" 
        style="width: 100%" 
        v-if="weightRecords.length > 0"
        @selection-change="handleSelectionChange"
      >
        <el-table-column type="selection" width="55"></el-table-column>
        <el-table-column prop="date" label="日期" width="180">
          <template #default="scope">
            {{ formatDate(scope.row.date) }}
          </template>
        </el-table-column>
        <el-table-column prop="weight" :label="`体重 (${globalSettings.weightUnit})`" width="120">
          <template #default="scope">
            {{ convertWeight(scope.row.weight / 1000, 'kg', globalSettings.weightUnit) }}
          </template>
        </el-table-column>
        <el-table-column prop="notes" label="备注" show-overflow-tooltip></el-table-column>
        <el-table-column label="操作" width="150">
          <template #default="scope">
            <el-button link type="primary" size="small" @click="editRecord(scope.row)">编辑</el-button>
            <el-button link type="danger" size="small" @click="deleteRecord(scope.row.id)">删除</el-button>
          </template>
        </el-table-column>
      </el-table>
      <el-empty v-else description="没有历史体重记录"></el-empty>

      <el-dialog v-model="showDialog" :title="isEditMode ? '编辑体重记录' : '添加体重记录'" width="500px" @closed="resetForm">
        <el-form :model="currentRecord" label-width="80px" ref="recordFormRef">
          <el-form-item label="日期" prop="date" :rules="[{ required: true, message: '请选择日期', trigger: 'change' }]">
            <el-date-picker v-model="currentRecord.date" type="date" placeholder="选择日期" style="width: 100%;" value-format="YYYY-MM-DD"></el-date-picker>
          </el-form-item>
          <el-form-item :label="`体重(${globalSettings.weightUnit})`" prop="weight" :rules="[{ required: true, message: '请输入体重', trigger: 'blur' }]">
            <el-input-number v-model="currentRecord.weight" :precision="2" :step="0.1" :min="0" style="width: 100%;"></el-input-number>
          </el-form-item>
          <el-form-item label="备注" prop="notes">
            <el-input type="textarea" v-model="currentRecord.notes" placeholder="备注信息"></el-input>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showDialog = false">取消</el-button>
            <el-button type="primary" @click="saveRecord">保存</el-button>
          </span>
        </template>
      </el-dialog>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, computed, inject } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
// 导入 Chart.js 相关库，如果之前没有在 HomeView 中全局注册，则需要在此处导入
import { Line } from 'vue-chartjs';
import { Chart as ChartJS, Title, Tooltip, Legend, LineElement, CategoryScale, LinearScale, PointElement } from 'chart.js';
import { globalSettings, formatWeight, convertWeight, getWeightUnitLabel } from '@/utils/settings';

ChartJS.register(Title, Tooltip, Legend, LineElement, CategoryScale, LinearScale, PointElement);

const supabase = inject('supabase');
const currentPetId = ref(localStorage.getItem('currentPetId'));

const weightRecords = ref([]);
const selectedRecords = ref([]);
const showDialog = ref(false);
const isEditMode = ref(false);
const currentRecord = ref({
  id: null,
  date: '',
  weight: null,
  notes: ''
});
const recordFormRef = ref(null);

const chartData = computed(() => {
  if (weightRecords.value.length < 1) {
    return {
      labels: [],
      datasets: [
        {
          label: `体重 (${globalSettings.weightUnit})`,
          backgroundColor: '#f87979',
          borderColor: '#f87979',
          data: [],
          fill: false,
          tension: 0.1
        }
      ]
    };
  }
  // 图表需要数据按时间升序
  const sortedRecords = [...weightRecords.value].sort((a, b) => new Date(a.date) - new Date(b.date));
  return {
    labels: sortedRecords.map(r => formatDate(r.date)),
    datasets: [
      {
        label: `体重 (${globalSettings.weightUnit})`,
        backgroundColor: '#409EFF', // Element Plus 主题色
        borderColor: '#409EFF',
        data: sortedRecords.map(r => convertWeight(r.weight / 1000, 'kg', globalSettings.weightUnit)),
        fill: false,
        tension: 0.1
      }
    ]
  };
});

const chartOptions = ref({
  responsive: true,
  maintainAspectRatio: false,
  scales: {
    y: {
      beginAtZero: false // 根据实际体重范围调整
    }
  },
  plugins: {
    legend: {
      display: true
    },
    tooltip: {
      mode: 'index',
      intersect: false,
    }
  }
});

const latestWeight = computed(() => {
  if (weightRecords.value.length > 0) {
    // 假设记录已按日期降序排列
    return weightRecords.value[0];
  }
  return null;
});

const formatDate = (dateStr) => {
  if (!dateStr) return '';
  return new Date(dateStr).toLocaleDateString();
};

const fetchWeightRecords = async () => {
  if (!currentPetId.value) {
    weightRecords.value = [];
    return;
  }
  try {
    const { data, error } = await supabase
      .from('weight_records')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('date', { ascending: false }); // 获取最新记录，所以降序
    if (error) throw error;
    weightRecords.value = data;
  } catch (error) {
    console.error('获取体重记录失败:', error.message);
    ElMessage.error('获取体重记录失败: ' + error.message);
  }
};

const openAddDialog = () => {
  isEditMode.value = false;
  resetForm();
  currentRecord.value.date = new Date().toISOString().split('T')[0]; // 默认今天
  showDialog.value = true;
};

const editRecord = (record) => {
  isEditMode.value = true;
  currentRecord.value = { 
    ...record,
    weight: Number((record.weight / 1000).toFixed(2)) // 转换为千克显示，确保是数字类型
  };
  showDialog.value = true;
};

const saveRecord = async () => {
  if (!recordFormRef.value) return;
  await recordFormRef.value.validate(async (valid) => {
    if (valid) {
      if (!currentPetId.value) {
        ElMessage.error('请先选择一个宠物');
        return;
      }
      const recordToSave = {
        ...currentRecord.value,
        pet_id: currentPetId.value,
        weight: currentRecord.value.weight * 1000 // 转换为克存储
      };

      try {
        if (isEditMode.value) {
          const { error } = await supabase
            .from('weight_records')
            .update(recordToSave)
            .eq('id', recordToSave.id);
          if (error) throw error;
          ElMessage.success('体重记录更新成功！');
        } else {
          delete recordToSave.id; // 确保插入时没有 id
          const { error } = await supabase
            .from('weight_records')
            .insert(recordToSave);
          if (error) throw error;
          ElMessage.success('体重记录添加成功！');
        }
        showDialog.value = false;
        fetchWeightRecords();
        // 通知主页更新体重显示
        window.dispatchEvent(new CustomEvent('weightUpdated'));
      } catch (error) {
        console.error('保存体重记录失败:', error.message);
        ElMessage.error('保存体重记录失败: ' + error.message);
      }
    }
  });
};

const deleteRecord = async (id) => {
  try {
    await ElMessageBox.confirm('确定要删除这条体重记录吗？', '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });
    const { error } = await supabase
      .from('weight_records')
      .delete()
      .eq('id', id);
    if (error) throw error;
    ElMessage.success('体重记录删除成功！');
    fetchWeightRecords();
    // 通知主页更新体重显示
    window.dispatchEvent(new CustomEvent('weightUpdated'));
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除体重记录失败:', error.message);
      ElMessage.error('删除体重记录失败: ' + error.message);
    }
  }
};

// 处理表格选择变化
const handleSelectionChange = (selection) => {
  selectedRecords.value = selection;
};

// 批量删除记录
const batchDeleteRecords = async () => {
  if (selectedRecords.value.length === 0) {
    ElMessage.warning('请先选择要删除的记录');
    return;
  }

  try {
    await ElMessageBox.confirm(
      `确定要删除选中的 ${selectedRecords.value.length} 条体重记录吗？此操作不可恢复。`,
      '批量删除确认',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    const idsToDelete = selectedRecords.value.map(record => record.id);
    
    const { error } = await supabase
      .from('weight_records')
      .delete()
      .in('id', idsToDelete);

    if (error) throw error;

    ElMessage.success(`成功删除 ${selectedRecords.value.length} 条记录`);
    selectedRecords.value = [];
    fetchWeightRecords();
    // 通知主页更新体重显示
    window.dispatchEvent(new CustomEvent('weightUpdated'));
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除记录失败:', error.message);
      ElMessage.error('批量删除记录失败: ' + error.message);
    }
  }
};

const resetForm = () => {
  currentRecord.value = {
    id: null,
    date: '',
    weight: null,
    notes: ''
  };
  if (recordFormRef.value) {
    recordFormRef.value.resetFields();
  }
};

const handleCurrentPetChanged = (event) => {
  currentPetId.value = event.detail.petId;
  fetchWeightRecords();
};

onMounted(() => {
  fetchWeightRecords();
  window.addEventListener('currentPetChanged', handleCurrentPetChanged);
});

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
});

</script>

<style scoped>
.weight-tracking-view {
  padding: 20px;
}
.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}
.no-pet-selected {
  display: flex;
  justify-content: center;
  align-items: center;
  height: calc(100vh - 200px); /* Adjust as needed */
}
</style>