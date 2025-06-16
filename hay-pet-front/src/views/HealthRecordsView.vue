<template>
  <div class="health-records-view">
    <div v-if="!currentPetId">
      <el-empty description="请先在左侧选择或添加一个宠物以查看健康记录" />
    </div>
    <div v-else>
      <h2>健康记录</h2>
      <div class="health-actions">
        <el-button type="primary" @click="openAddDialog">
          <el-icon><Plus /></el-icon>
          添加健康记录
        </el-button>
        <el-button 
          v-if="selectedRecords.length > 0" 
          type="danger" 
          @click="batchDeleteRecords"
        >
          <el-icon><Delete /></el-icon>
          删除选中 ({{ selectedRecords.length }})
        </el-button>
        <el-button 
          v-if="healthRecords.length > 0" 
          @click="toggleSelectAll"
        >
          {{ isAllSelected ? '取消全选' : '全选' }}
        </el-button>
      </div>

      <!-- 健康记录列表 -->
      <el-table 
        :data="healthRecords" 
        style="width: 100%" 
        v-if="healthRecords.length > 0"
        @selection-change="handleSelectionChange"
      >
        <el-table-column type="selection" width="55" />
        <el-table-column prop="date" label="日期" width="120">
          <template #default="scope">
            <span :title="formatFullDateTime(scope.row.created_at || scope.row.date)">
              {{ scope.row.date }}
            </span>
          </template>
        </el-table-column>
        <el-table-column prop="record_type" label="记录类型" width="120">
          <template #default="scope">
            <el-tag :type="getRecordTypeTag(scope.row.record_type)">{{ getRecordTypeLabel(scope.row.record_type) }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="description" label="描述" />
        <el-table-column prop="next_due_date" label="下次到期" width="120">
          <template #default="scope">
            <span v-if="scope.row.next_due_date" :title="formatFullDateTime(scope.row.next_due_date)">
              {{ scope.row.next_due_date }}
            </span>
            <span v-else>-</span>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="150">
          <template #default="scope">
            <el-button size="small" @click="editRecord(scope.row)">编辑</el-button>
            <el-button size="small" type="danger" @click="deleteRecord(scope.row.id)">删除</el-button>
          </template>
        </el-table-column>
      </el-table>
      <el-empty v-else description="暂无健康记录，快去添加吧！" />

      <!-- 添加/编辑记录对话框 -->
      <el-dialog v-model="showAddDialog" :title="isEditMode ? '编辑健康记录' : '添加健康记录'" width="500px">
        <el-form :model="currentRecord" label-width="100px">
          <el-form-item label="日期" required>
            <el-date-picker 
              v-model="currentRecord.date" 
              type="date" 
              placeholder="选择记录日期" 
              style="width: 100%;"
              format="YYYY-MM-DD"
              value-format="YYYY-MM-DD"
            ></el-date-picker>
          </el-form-item>
          <el-form-item label="记录类型" required>
            <el-select v-model="currentRecord.record_type" placeholder="选择类型" style="width: 100%;">
              <el-option
                v-for="item in recordTypes"
                :key="item.value"
                :label="item.label"
                :value="item.value">
              </el-option>
            </el-select>
          </el-form-item>
          <el-form-item label="描述/备注">
            <el-input type="textarea" :rows="3" v-model="currentRecord.notes" placeholder="请输入详细描述或备注信息"></el-input>
          </el-form-item>
          <el-form-item label="下次提醒日期">
            <el-date-picker 
              v-model="currentRecord.next_due_date" 
              type="date" 
              placeholder="选择下次提醒日期 (可选)" 
              style="width: 100%;"
              format="YYYY-MM-DD"
              value-format="YYYY-MM-DD"
              clearable
            ></el-date-picker>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showAddDialog = false">取消</el-button>
            <el-button type="primary" @click="saveRecord">保存</el-button>
          </span>
        </template>
      </el-dialog>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, inject, watch, computed } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { Plus, Delete } from '@element-plus/icons-vue';

const supabase = inject('supabase');
const healthRecords = ref([]);
const selectedRecords = ref([]);
const showAddDialog = ref(false);
const isEditMode = ref(false);
const currentRecord = ref({
  id: null,
  pet_id: null,
  date: '',
  record_type: '',
  description: '',
  notes: '', // 对应数据库的 description
  next_due_date: null
});

const recordTypes = [
  { value: 'vaccination', label: '疫苗接种' },
  { value: 'deworming', label: '驱虫' },
  { value: 'checkup', label: '体检' },
  { value: 'illness', label: '疾病就诊' },
  { value: 'medication', label: '用药记录' },
  { value: 'allergy', label: '过敏记录' },
  { value: 'surgery', label: '手术记录' },
  { value: 'other', label: '其他' },
];

const currentPetId = ref(localStorage.getItem('currentPetId'));

const formatDate = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleDateString(); // 使用本地化日期格式
};

// 格式化完整日期时间（用于悬浮显示）
const formatFullDateTime = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleString(); // 显示完整的日期和时间
};

// 获取记录类型标签样式
const getRecordTypeTag = (type) => {
  const tagMap = {
    'vaccination': 'success',
    'deworming': 'warning', 
    'checkup': 'info',
    'medication': 'info',
    'allergy': 'danger',
    'surgery': 'danger',
    'other': 'info'
  };
  return tagMap[type] || 'info';
};

// 获取记录类型标签文本
const getRecordTypeLabel = (type) => {
  const record = recordTypes.find(rt => rt.value === type);
  return record ? record.label : type;
};

// 计算属性：是否全选
const isAllSelected = computed(() => {
  return healthRecords.value.length > 0 && selectedRecords.value.length === healthRecords.value.length;
});

// 处理选择变化
const handleSelectionChange = (selection) => {
  selectedRecords.value = selection;
};

// 切换全选状态
const toggleSelectAll = () => {
  if (isAllSelected.value) {
    selectedRecords.value = [];
  } else {
    selectedRecords.value = [...healthRecords.value];
  }
};

// 批量删除记录
const batchDeleteRecords = async () => {
  if (selectedRecords.value.length === 0) {
    ElMessage.warning('请先选择要删除的记录');
    return;
  }

  try {
    await ElMessageBox.confirm(
      `确定要删除选中的 ${selectedRecords.value.length} 条健康记录吗？此操作不可恢复。`,
      '批量删除确认',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    const idsToDelete = selectedRecords.value.map(record => record.id);
    
    const { error } = await supabase
      .from('health_records')
      .delete()
      .in('id', idsToDelete);

    if (error) throw error;

    ElMessage.success(`成功删除 ${selectedRecords.value.length} 条记录`);
    selectedRecords.value = [];
    fetchHealthRecords();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除记录失败:', error.message);
      ElMessage.error('批量删除记录失败: ' + error.message);
    }
  }
};

const fetchHealthRecords = async () => {
  if (!currentPetId.value) {
    healthRecords.value = [];
    return;
  }
  try {
    const { data, error } = await supabase
      .from('health_records')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('date', { ascending: false });
    if (error) throw error;
    healthRecords.value = data.map(record => ({...record, date: formatDate(record.date), next_due_date: record.next_due_date ? formatDate(record.next_due_date) : null }));
  } catch (error) {
    console.error('获取健康记录失败:', error.message);
    ElMessage.error('获取健康记录失败: ' + error.message);
    healthRecords.value = [];
  }
};

const openAddDialog = () => {
  resetCurrentRecord();
  isEditMode.value = false;
  showAddDialog.value = true;
};

const saveRecord = async () => {
  if (!currentPetId.value) {
    ElMessage.error('请先选择一个宠物');
    return;
  }
  if (!currentRecord.value.date || !currentRecord.value.record_type) {
    ElMessage.error('日期和记录类型不能为空');
    return;
  }

  const recordToSave = {
    ...currentRecord.value,
    pet_id: currentPetId.value,
    // 确保日期是 YYYY-MM-DD 格式，如果已经是此格式则不需要转换
    date: currentRecord.value.date instanceof Date ? currentRecord.value.date.toISOString().split('T')[0] : currentRecord.value.date,
    next_due_date: currentRecord.value.next_due_date instanceof Date ? currentRecord.value.next_due_date.toISOString().split('T')[0] : (currentRecord.value.next_due_date || null),
    description: currentRecord.value.notes // 将表单的 notes 映射到数据库的 description
  };
  // 移除前端专用的字段或确保它们不会被发送到数据库（如果数据库没有这些列）
  delete recordToSave.notes; 

  try {
    if (isEditMode.value) {
      const { error } = await supabase
        .from('health_records')
        .update(recordToSave)
        .eq('id', currentRecord.value.id);
      if (error) throw error;
      ElMessage.success('健康记录更新成功！');
    } else {
      // 新增记录时删除id字段，让数据库自动生成
      delete recordToSave.id;
      const { error } = await supabase
        .from('health_records')
        .insert([recordToSave]);
      if (error) throw error;
      ElMessage.success('健康记录添加成功！');
    }
    showAddDialog.value = false;
    fetchHealthRecords();
  } catch (error) {
    console.error('保存健康记录失败:', error.message);
    ElMessage.error('保存健康记录失败: ' + error.message);
  }
};

const editRecord = (record) => {
  isEditMode.value = true;
  // 从 healthRecords 查找原始记录，因为 record 可能是格式化后的
  const originalRecord = healthRecords.value.find(r => r.id === record.id);
  if (originalRecord) {
      currentRecord.value = { 
          ...originalRecord, 
          date: originalRecord.date ? new Date(originalRecord.date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3')) : '', // 将 "YYYY年M月D日" 转回 Date 对象或 YYYY-MM-DD
          next_due_date: originalRecord.next_due_date ? new Date(originalRecord.next_due_date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3')) : null,
          notes: originalRecord.description // 将数据库的 description 映射回表单的 notes
      };
  } else {
      // Fallback if not found, though ideally it should always be found
      currentRecord.value = { 
          ...record, 
          date: record.date ? new Date(record.date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3')) : '',
          next_due_date: record.next_due_date ? new Date(record.next_due_date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3')) : null,
          notes: record.description
      };
  }
  showAddDialog.value = true;
};

const deleteRecord = async (id) => {
  try {
    await ElMessageBox.confirm('确定要删除这条健康记录吗？', '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });
    const { error } = await supabase
      .from('health_records')
      .delete()
      .eq('id', id);
    if (error) throw error;
    ElMessage.success('健康记录删除成功！');
    fetchHealthRecords();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除健康记录失败:', error.message);
      ElMessage.error('删除健康记录失败: ' + error.message);
    }
  }
};

const resetCurrentRecord = () => {
  currentRecord.value = {
    id: null,
    pet_id: currentPetId.value,
    date: '',
    record_type: '',
    description: '', // 数据库字段
    notes: '',       // 表单字段
    next_due_date: null
  };
};

const handleCurrentPetChanged = (event) => {
  currentPetId.value = event.detail.petId;
  fetchHealthRecords();
};

onMounted(() => {
  fetchHealthRecords();
  window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true });
});

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
});

</script>

<style scoped>
.health-records-view {
  padding: 20px;
}

.health-actions {
  display: flex;
  gap: 10px;
  margin-bottom: 20px;
  align-items: center;
}

.el-table {
  margin-top: 20px;
}

.el-tag {
  font-size: 12px;
}

.dialog-footer button:first-child {
  margin-right: 10px;
}
</style>