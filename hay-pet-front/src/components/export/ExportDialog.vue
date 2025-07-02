<template>
  <el-dialog
    v-model="visible"
    title="导出体重记录"
    width="500px"
    :before-close="handleClose"
  >
    <el-form :model="exportForm" label-width="100px" size="default">
      <!-- 导出格式 -->
      <el-form-item label="导出格式">
        <el-radio-group v-model="exportForm.format">
          <el-radio value="csv">CSV格式</el-radio>
          <el-radio value="json">JSON格式</el-radio>
        </el-radio-group>
        <div class="format-description">
          <span v-if="exportForm.format === 'csv'">
            CSV格式适合在Excel等表格软件中查看和编辑
          </span>
          <span v-else>
            JSON格式包含完整的元数据信息，适合程序处理
          </span>
        </div>
      </el-form-item>

      <!-- 日期范围 -->
      <el-form-item label="日期范围">
        <el-radio-group v-model="exportForm.dateRangeType" @change="handleDateRangeTypeChange">
          <el-radio value="all">全部记录</el-radio>
          <el-radio value="custom">自定义范围</el-radio>
        </el-radio-group>
      </el-form-item>

      <!-- 自定义日期范围 -->
      <el-form-item v-if="exportForm.dateRangeType === 'custom'" label="选择日期">
        <el-date-picker
          v-model="exportForm.dateRange"
          type="daterange"
          range-separator="至"
          start-placeholder="开始日期"
          end-placeholder="结束日期"
          format="YYYY-MM-DD"
          value-format="YYYY-MM-DD"
          style="width: 100%"
        />
      </el-form-item>

      <!-- 文件名 -->
      <el-form-item label="文件名">
        <el-input
          v-model="exportForm.filename"
          placeholder="请输入文件名（不含扩展名）"
          maxlength="50"
          show-word-limit
        />
        <div class="filename-preview">
          预览: {{ exportForm.filename }}.{{ exportForm.format }}
        </div>
      </el-form-item>

      <!-- 导出统计 -->
      <el-form-item label="导出统计">
        <div class="export-stats">
          <el-tag type="info">总记录数: {{ totalRecords }}</el-tag>
          <el-tag v-if="filteredRecords !== totalRecords" type="warning">
            筛选后: {{ filteredRecords }}
          </el-tag>
        </div>
      </el-form-item>
    </el-form>

    <template #footer>
      <div class="dialog-footer">
        <el-button @click="handleClose">取消</el-button>
        <el-button 
          type="primary" 
          @click="handleExport"
          :loading="exporting"
          :disabled="!canExport"
        >
          <el-icon v-if="!exporting"><Download /></el-icon>
          {{ exporting ? '导出中...' : '开始导出' }}
        </el-button>
      </div>
    </template>
  </el-dialog>
</template>

<script setup>
import { ref, computed, watch } from 'vue';
import { ElMessage } from 'element-plus';
import { Download } from '@element-plus/icons-vue';
import { exportWeightRecords } from '@/utils/dataExport';

const props = defineProps({
  modelValue: {
    type: Boolean,
    default: false
  },
  records: {
    type: Array,
    default: () => []
  },
  petInfo: {
    type: Object,
    default: () => ({})
  }
});

const emit = defineEmits(['update:modelValue', 'exported']);

const visible = computed({
  get: () => props.modelValue,
  set: (value) => emit('update:modelValue', value)
});

const exporting = ref(false);

const exportForm = ref({
  format: 'csv',
  dateRangeType: 'all',
  dateRange: null,
  filename: generateDefaultFilename()
});

// 生成默认文件名
function generateDefaultFilename() {
  const today = new Date().toISOString().split('T')[0];
  const petName = props.petInfo.name || '宠物';
  return `${petName}-体重记录-${today}`;
}

// 计算总记录数
const totalRecords = computed(() => props.records.length);

// 计算筛选后的记录数
const filteredRecords = computed(() => {
  if (exportForm.value.dateRangeType === 'all') {
    return totalRecords.value;
  }
  
  if (!exportForm.value.dateRange || !exportForm.value.dateRange[0] || !exportForm.value.dateRange[1]) {
    return totalRecords.value;
  }

  const [startDate, endDate] = exportForm.value.dateRange;
  return props.records.filter(record => {
    const recordDate = new Date(record.date);
    return recordDate >= new Date(startDate) && recordDate <= new Date(endDate);
  }).length;
});

// 检查是否可以导出
const canExport = computed(() => {
  if (filteredRecords.value === 0) return false;
  if (!exportForm.value.filename.trim()) return false;
  if (exportForm.value.dateRangeType === 'custom' && !exportForm.value.dateRange) return false;
  return true;
});

// 处理日期范围类型变化
const handleDateRangeTypeChange = (type) => {
  if (type === 'all') {
    exportForm.value.dateRange = null;
  }
};

// 处理导出
const handleExport = async () => {
  if (!canExport.value) {
    ElMessage.warning('请检查导出设置');
    return;
  }

  exporting.value = true;
  
  try {
    const options = {
      format: exportForm.value.format,
      filename: exportForm.value.filename,
      petInfo: props.petInfo,
      dateRange: exportForm.value.dateRangeType === 'custom' ? {
        start: exportForm.value.dateRange[0],
        end: exportForm.value.dateRange[1]
      } : null
    };

    const result = await exportWeightRecords(props.records, options);
    
    ElMessage.success(`导出成功！共导出 ${result.recordCount} 条记录`);
    emit('exported', result);
    handleClose();
  } catch (error) {
    console.error('导出失败:', error);
    ElMessage.error(`导出失败: ${error.message}`);
  } finally {
    exporting.value = false;
  }
};

// 处理关闭
const handleClose = () => {
  if (!exporting.value) {
    visible.value = false;
  }
};

// 监听宠物信息变化，更新默认文件名
watch(() => props.petInfo, (newPetInfo) => {
  exportForm.value.filename = generateDefaultFilename();
}, { deep: true });

// 监听对话框显示状态，重置表单
watch(visible, (newVisible) => {
  if (newVisible) {
    exportForm.value = {
      format: 'csv',
      dateRangeType: 'all',
      dateRange: null,
      filename: generateDefaultFilename()
    };
  }
});
</script>

<style scoped>
.format-description {
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-top: 4px;
}

.filename-preview {
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-top: 4px;
}

.export-stats {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
}

:deep(.el-form-item__label) {
  font-weight: 500;
}

:deep(.el-radio-group) {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

:deep(.el-radio) {
  margin-right: 0;
}
</style>
