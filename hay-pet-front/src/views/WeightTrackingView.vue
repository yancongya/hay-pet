<template>
  <div class="weight-tracking-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或记录体重"></el-empty>
    </div>
    <div v-else>
      <div class="weight-actions">
        <el-button type="primary" @click="openAddDialog">
          <el-icon><Plus /></el-icon>
          添加体重记录
        </el-button>
        <el-button 
          v-if="selectedRecords.length > 0" 
          type="danger" 
          @click="batchDeleteRecords"
        >
          <el-icon><Delete /></el-icon>
          删除选中 ({{ selectedRecords.length }})
        </el-button>
      </div>

      <!-- 体重图表和最新体重 -->
      <div class="weight-overview" v-if="weightRecords.length > 0">
        <div class="weight-chart-container">
          <canvas ref="weightChartRef"></canvas>
        </div>
        <div class="latest-weight-container">
          <div class="latest-weight-card">
            <div class="latest-weight-title">最新体重</div>
            <div class="latest-weight-value">{{ latestWeight }} {{ weightUnitDisplay }}</div>
            <div class="latest-weight-date" :title="formatFullDateTime(latestWeightRecord?.created_at)">{{ formatDate(latestWeightRecord?.created_at) }}</div>
          </div>
        </div>
      </div>

      <!-- 体重记录表格 -->
      <div class="weight-records-container">
        <h3>历史记录</h3>
        <el-table
          v-if="weightRecords.length > 0"
          :data="weightRecords"
          style="width: 100%"
          @selection-change="handleSelectionChange"
        >
          <el-table-column type="selection" width="55" />
          <el-table-column label="日期" width="180">
            <template #default="{ row }">
              <span :title="formatFullDateTime(row.created_at)">{{ formatDate(row.created_at) }}</span>
            </template>
          </el-table-column>
          <el-table-column label="体重" width="180">
            <template #default="{ row }">
              <span>{{ formatWeight(row.weight) }} {{ weightUnitDisplay }}</span>
            </template>
          </el-table-column>
          <el-table-column label="备注">
            <template #default="{ row }">
              <span>{{ row.notes || '-' }}</span>
            </template>
          </el-table-column>
          <el-table-column label="操作" width="150">
            <template #default="{ row }">
              <el-button type="primary" link @click="openEditDialog(row)">
                <el-icon><Edit /></el-icon>
              </el-button>
              <el-button type="danger" link @click="deleteRecord(row)">
                <el-icon><Delete /></el-icon>
              </el-button>
            </template>
          </el-table-column>
        </el-table>
        <el-empty v-else description="还没有体重记录，快去添加吧！"></el-empty>
      </div>

      <!-- 添加/编辑体重记录对话框 -->
      <el-dialog v-model="showDialog" :title="isEditing ? '编辑体重记录' : '添加体重记录'" width="500px" @closed="resetForm">
        <el-form :model="weightForm" label-width="80px" :rules="rules" ref="formRef">
          <el-form-item label="体重" prop="weight">
            <el-input-number v-model="weightForm.weight" :precision="1" :step="0.1" :min="0" style="width: 180px" />
            <span style="margin-left: 10px">{{ weightUnitDisplay }}</span>
          </el-form-item>
          <el-form-item label="日期" prop="date">
            <el-date-picker
              v-model="weightForm.date"
              type="datetime"
              placeholder="选择日期和时间"
              format="YYYY-MM-DD HH:mm"
              value-format="YYYY-MM-DD HH:mm:ss"
              :disabled="isEditing"
            />
          </el-form-item>
          <el-form-item label="备注" prop="notes">
            <el-input v-model="weightForm.notes" type="textarea" :rows="2" placeholder="输入备注信息（可选）" />
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showDialog = false">取消</el-button>
            <el-button type="primary" @click="submitForm">确定</el-button>
          </span>
        </template>
      </el-dialog>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, inject, watch, computed, onBeforeUnmount } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { Plus, Delete } from '@element-plus/icons-vue';
import Chart from 'chart.js/auto';

const supabase = inject('supabase');
const globalSettings = inject('globalSettings');

const weightRecords = ref([]);
const showDialog = ref(false);
const isEditing = ref(false);
const selectedRecords = ref([]);
const currentPetId = ref(localStorage.getItem('currentPetId'));
const formRef = ref(null);
const weightChartRef = ref(null);
const weightChart = ref(null);

// 体重单位显示
const weightUnitDisplay = computed(() => {
  return globalSettings.weightUnit === 'kg' ? 'kg' : 'g';
});

// 最新体重记录
const latestWeightRecord = computed(() => {
  if (weightRecords.value.length === 0) return null;
  return weightRecords.value[0]; // 已按日期降序排序，第一条是最新的
});

// 最新体重值（带单位转换）
const latestWeight = computed(() => {
  if (!latestWeightRecord.value) return '-';
  return formatWeight(latestWeightRecord.value.weight);
});

const weightForm = ref({
  id: null,
  weight: 0,
  date: new Date().toISOString().slice(0, 19).replace('T', ' '), // 当前日期时间
  notes: '',
});

const rules = {
  weight: [
    { required: true, message: '请输入体重', trigger: 'blur' },
    { type: 'number', min: 0.1, message: '体重必须大于0', trigger: 'blur' }
  ],
  date: [
    { required: true, message: '请选择日期', trigger: 'change' }
  ]
};

// 格式化日期
const formatDate = (dateStr) => {
  if (!dateStr) return '-';
  const date = new Date(dateStr);
  return date.toLocaleDateString();
};

// 格式化完整日期时间（用于悬浮显示）
const formatFullDateTime = (dateStr) => {
  if (!dateStr) return '-';
  const date = new Date(dateStr);
  return date.toLocaleString(); // 显示完整的日期和时间
};

// 格式化体重（根据全局设置转换单位）
const formatWeight = (weight) => {
  if (weight === undefined || weight === null) return '-';
  
  // 根据全局设置的单位进行转换
  if (globalSettings.weightUnit === 'kg') {
    // 如果体重存储为克，转换为千克
    if (weight > 1000) {
      return (weight / 1000).toFixed(1);
    }
    // 已经是千克
    return weight.toFixed(1);
  } else {
    // 显示为克，如果存储为千克则转换
    if (weight < 1000) {
      return Math.round(weight);
    }
    // 已经是克
    return weight;
  }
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

// 删除重复导入的onBeforeUnmount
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