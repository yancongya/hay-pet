<template>
  <div class="reminders-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或管理提醒事项"></el-empty>
    </div>
    <div v-else>
      <h2>提醒事项</h2>
      <div class="reminder-actions">
        <el-button type="primary" @click="openAddDialog">
          <el-icon><Plus /></el-icon>
          添加提醒
        </el-button>
        <el-button 
          v-if="selectedReminders.length > 0" 
          type="danger" 
          @click="batchDeleteReminders"
        >
          <el-icon><Delete /></el-icon>
          删除选中 ({{ selectedReminders.length }})
        </el-button>
        <el-button 
          v-if="reminders.length > 0" 
          @click="toggleSelectAll"
        >
          {{ isAllSelected ? '取消全选' : '全选' }}
        </el-button>
      </div>

      <el-table 
        :data="reminders" 
        style="width: 100%" 
        v-if="reminders.length > 0"
        @selection-change="handleSelectionChange"
      >
        <el-table-column type="selection" width="55" />
        <el-table-column prop="title" label="提醒标题" width="200" />
        <el-table-column prop="due_date" label="到期日期" width="150">
          <template #default="scope">
            <span :title="formatFullDateTime(scope.row.due_date)">
              {{ formatDisplayDate(scope.row.due_date) }}
            </span>
          </template>
        </el-table-column>
        <el-table-column prop="priority" label="优先级" width="100">
          <template #default="scope">
            <el-tag :type="priorityTagType(scope.row.priority)">{{ scope.row.priority }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column prop="description" label="描述" show-overflow-tooltip />
        <el-table-column prop="is_completed" label="状态" width="80">
          <template #default="scope">
            <el-tag :type="scope.row.is_completed ? 'success' : 'warning'">
              {{ scope.row.is_completed ? '已完成' : '待处理' }}
            </el-tag>
          </template>
        </el-table-column>
        <el-table-column label="操作" width="200">
          <template #default="scope">
            <el-button size="small" @click="toggleReminderStatus(scope.row)" :type="scope.row.is_completed ? 'info' : 'success'">
              {{ scope.row.is_completed ? '标记未完成' : '标记完成' }}
            </el-button>
            <el-button size="small" @click="editReminder(scope.row)">编辑</el-button>
            <el-button size="small" type="danger" @click="deleteReminder(scope.row.id)">删除</el-button>
          </template>
        </el-table-column>
      </el-table>
      <el-empty v-else description="当前没有提醒事项"></el-empty>

      <el-dialog v-model="showAddDialog" :title="isEditMode ? '编辑提醒' : '添加提醒'" width="600px" @closed="resetCurrentReminder">
        <el-form :model="currentReminder" label-width="100px" ref="reminderFormRef">
          <el-form-item label="标题" prop="title" :rules="[{ required: true, message: '请输入标题', trigger: 'blur' }]">
            <el-input v-model="currentReminder.title" placeholder="请输入提醒标题"></el-input>
          </el-form-item>
          <el-form-item label="截止日期" prop="due_date">
            <el-date-picker 
              v-model="currentReminder.due_date" 
              type="datetime" 
              placeholder="选择日期时间"
              format="YYYY-MM-DD HH:mm:ss"
              value-format="YYYY-MM-DDTHH:mm:ssZ" 
              style="width: 100%;"
            ></el-date-picker>
          </el-form-item>
          <el-form-item label="优先级" prop="priority">
            <el-select v-model="currentReminder.priority" placeholder="选择优先级" style="width: 100%;">
              <el-option label="高" value="高"></el-option>
              <el-option label="中" value="中"></el-option>
              <el-option label="低" value="低"></el-option>
            </el-select>
          </el-form-item>
          <el-form-item label="备注" prop="notes">
            <el-input type="textarea" :rows="3" v-model="currentReminder.notes" placeholder="请输入备注信息"></el-input>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showAddDialog = false">取消</el-button>
            <el-button type="primary" @click="saveReminder">保存</el-button>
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
const reminders = ref([]);
const selectedReminders = ref([]);
const showAddDialog = ref(false);
const isEditMode = ref(false);
const currentReminder = ref({
  id: null,
  title: '',
  due_date: '', // 对应数据库字段
  priority: '中',
  notes: '',
  is_completed: false // 对应数据库字段
});

const isAllSelected = computed(() => {
  return reminders.value.length > 0 && selectedReminders.value.length === reminders.value.length;
});

const handleSelectionChange = (selection) => {
  selectedReminders.value = selection;
};

const toggleSelectAll = () => {
  if (isAllSelected.value) {
    selectedReminders.value = [];
  } else {
    selectedReminders.value = [...reminders.value];
  }
};

const batchDeleteReminders = async () => {
  if (selectedReminders.value.length === 0) return;
  
  try {
    await ElMessageBox.confirm(`确定要删除选中的 ${selectedReminders.value.length} 个提醒吗？`, '批量删除', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });
    
    const ids = selectedReminders.value.map(r => r.id);
    const { error } = await supabase
      .from('reminders')
      .delete()
      .in('id', ids);
    
    if (error) throw error;
    
    ElMessage.success(`成功删除 ${selectedReminders.value.length} 个提醒！`);
    selectedReminders.value = [];
    fetchReminders();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除提醒失败:', error.message);
      ElMessage.error('批量删除提醒失败: ' + error.message);
    }
  }
};

const formatDisplayDate = (dateTimeStr) => {
  if (!dateTimeStr) return '';
  const date = new Date(dateTimeStr);
  const now = new Date();
  const diffTime = date - now;
  const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));
  
  if (diffDays === 0) {
    return '今天 ' + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else if (diffDays === 1) {
    return '明天 ' + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else if (diffDays === -1) {
    return '昨天 ' + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else if (diffDays > 0 && diffDays <= 7) {
    return `${diffDays}天后 ` + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else if (diffDays < 0 && diffDays >= -7) {
    return `${Math.abs(diffDays)}天前 ` + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else {
    return date.toLocaleDateString('zh-CN') + ' ' + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  }
};

const formatFullDateTime = (dateTimeStr) => {
  if (!dateTimeStr) return '';
  return new Date(dateTimeStr).toLocaleString('zh-CN');
};

const currentPetId = ref(localStorage.getItem('currentPetId'));

const formatDateForDisplay = (dateTimeStr) => {
  if (!dateTimeStr) return '';
  return new Date(dateTimeStr).toLocaleString();
};

const formatDateForInput = (dateTimeStr) => {
  if (!dateTimeStr) return null;
  // ElDatePicker 需要 Date 对象或 ISO 字符串
  return new Date(dateTimeStr);
};

const fetchReminders = async () => {
  if (!currentPetId.value) {
    reminders.value = [];
    return;
  }
  try {
    const { data, error } = await supabase
      .from('reminders')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('due_date', { ascending: true });
    if (error) throw error;
    reminders.value = data.map(r => ({ 
        ...r, 
        // due_date for display is handled in template or computed if needed
      }));
  } catch (error) {
    console.error('获取提醒事项失败:', error.message);
    ElMessage.error('获取提醒事项失败: ' + error.message);
    reminders.value = [];
  }
};

const priorityTagType = (priority) => {
  if (priority === '高') return 'danger';
  if (priority === '中') return 'warning';
  return 'info'; // 低
};

const openAddDialog = () => {
  resetCurrentReminder();
  isEditMode.value = false;
  showAddDialog.value = true;
};

const saveReminder = async () => {
  if (!currentPetId.value) {
    ElMessage.error('请先选择一个宠物');
    return;
  }
  if (!currentReminder.value.title) {
    ElMessage.error('请输入提醒标题');
    return;
  }

  const reminderData = {
    ...currentReminder.value,
    pet_id: currentPetId.value,
    // due_date is already in correct format from date picker if value-format is set
    // or needs to be formatted to ISO string if it's a Date object
    due_date: currentReminder.value.due_date ? new Date(currentReminder.value.due_date).toISOString() : null
  };
  // Remove id if it's null (for insert)
  if (reminderData.id === null) {
    delete reminderData.id;
  }

  try {
    if (isEditMode.value) {
      const { error } = await supabase
        .from('reminders')
        .update(reminderData)
        .eq('id', currentReminder.value.id);
      if (error) throw error;
      ElMessage.success('提醒更新成功！');
    } else {
      const { error } = await supabase
        .from('reminders')
        .insert(reminderData);
      if (error) throw error;
      ElMessage.success('提醒添加成功！');
    }
    showAddDialog.value = false;
    fetchReminders();
  } catch (error) {
    console.error('保存提醒失败:', error.message);
    ElMessage.error('保存提醒失败: ' + error.message);
  }
};

const editReminder = (reminder) => {
  isEditMode.value = true;
  currentReminder.value = { 
      ...reminder,
      due_date: formatDateForInput(reminder.due_date) // Ensure date picker gets correct format
    };
  showAddDialog.value = true;
};

const deleteReminder = async (id) => {
  try {
    await ElMessageBox.confirm('确定要删除此提醒吗？', '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });
    const { error } = await supabase
      .from('reminders')
      .delete()
      .eq('id', id);
    if (error) throw error;
    ElMessage.success('提醒删除成功！');
    fetchReminders();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除提醒失败:', error.message);
      ElMessage.error('删除提醒失败: ' + error.message);
    }
  }
};

const toggleReminderStatus = async (reminder) => {
  try {
    const newStatus = !reminder.is_completed;
    const { error } = await supabase
      .from('reminders')
      .update({ is_completed: newStatus })
      .eq('id', reminder.id);
    if (error) throw error;
    
    // 更新本地数据
    reminder.is_completed = newStatus;
    ElMessage.success(`提醒状态已更新为: ${newStatus ? '已完成' : '未完成'}`);
    
    // 触发首页数据刷新
    window.dispatchEvent(new CustomEvent('reminderStatusChanged'));
  } catch (error) {
    console.error('更新提醒状态失败:', error.message);
    ElMessage.error('更新提醒状态失败: ' + error.message);
  }
};

const resetCurrentReminder = () => {
  isEditMode.value = false;
  currentReminder.value = {
    id: null,
    title: '',
    due_date: '',
    priority: '中',
    notes: '',
    is_completed: false
  };
};

const handleCurrentPetChanged = (event) => {
  currentPetId.value = event.detail.petId;
  fetchReminders();
};

onMounted(() => {
  fetchReminders();
  window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true });
});

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
});

</script>

<style scoped>
.reminders-view {
  padding: 20px;
}

.reminder-actions {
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