<template>
  <el-dialog
    v-model="visible"
    title="导出花费记录"
    width="450px"
    :before-close="handleClose"
    class="export-dialog"
  >
    <el-form :model="exportForm" label-width="90px" size="default" class="export-form">
      <!-- 导出格式 -->
      <el-form-item label="导出格式">
        <div class="format-info">
          <el-tag type="success" size="default">压缩包格式</el-tag>
          <span class="format-desc">包含CSV、JSON、图片和说明文档</span>
        </div>
      </el-form-item>

      <!-- 日期范围 -->
      <el-form-item label="日期范围">
        <el-radio-group v-model="exportForm.dateRangeType" @change="handleDateRangeTypeChange" class="inline-radio-group">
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

      <!-- 类别筛选 -->
      <el-form-item label="类别筛选">
        <el-radio-group v-model="exportForm.categoryFilterType" @change="handleCategoryFilterTypeChange" class="inline-radio-group">
          <el-radio value="all">全部类别</el-radio>
          <el-radio value="selected">选择类别</el-radio>
        </el-radio-group>
      </el-form-item>

      <!-- 选择类别 -->
      <el-form-item v-if="exportForm.categoryFilterType === 'selected'" label="选择类别">
        <el-select
          v-model="exportForm.selectedCategories"
          multiple
          placeholder="请选择要导出的类别"
          style="width: 100%"
          collapse-tags
          collapse-tags-tooltip
        >
          <el-option
            v-for="category in availableCategories"
            :key="category"
            :label="category"
            :value="category"
          />
        </el-select>
      </el-form-item>

      <!-- 隐私设置 -->
      <el-form-item label="隐私设置">
        <el-checkbox v-model="exportForm.hideAmounts">
          隐藏金额信息（导出时显示为***）
        </el-checkbox>
      </el-form-item>



      <!-- 文件名 -->
      <el-form-item label="文件名">
        <el-input
          v-model="exportForm.filename"
          placeholder="请输入文件名（不含扩展名）"
          maxlength="50"
          show-word-limit
        />
        <div class="filename-preview">预览: {{ exportForm.filename }}.zip</div>
      </el-form-item>

      <!-- 导出统计 -->
      <el-form-item label="导出统计">
        <div class="export-stats">
          <el-tag type="info" size="default">总记录数: {{ totalRecords }}</el-tag>
          <el-tag v-if="filteredRecords !== totalRecords" type="warning" size="default">
            筛选后: {{ filteredRecords }}
          </el-tag>
          <el-tag v-if="!exportForm.hideAmounts && totalAmount > 0" type="success" size="default">
            总金额: ¥{{ totalAmount.toFixed(2) }}
          </el-tag>
          <el-tag v-if="exportForm.hideAmounts" type="info" size="default">
            总金额: ***
          </el-tag>
        </div>
      </el-form-item>
    </el-form>

    <template #footer>
      <div class="dialog-footer">
        <el-button
          size="default"
          @click="handleClose"
          class="cancel-btn"
        >
          取消
        </el-button>
        <el-button
          type="primary"
          size="default"
          @click="handleExport"
          :loading="exporting"
          :disabled="!canExport"
          class="export-action-btn"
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
import { exportExpenseRecords } from '@/utils/expenseDataExport';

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
  dateRangeType: 'all',
  dateRange: null,
  categoryFilterType: 'all',
  selectedCategories: [],
  hideAmounts: false,
  filename: generateDefaultFilename()
});

// 生成默认文件名
function generateDefaultFilename() {
  const today = new Date().toISOString().split('T')[0];
  const petName = props.petInfo?.name || '宠物';
  return `${petName}-花费记录-${today}`;
}

// 获取可用的类别列表
const availableCategories = computed(() => {
  const categories = [...new Set(props.records.map(record => record.category))];
  return categories.filter(Boolean).sort();
});

// 计算总记录数
const totalRecords = computed(() => props.records.length);

// 计算筛选后的记录数和总金额
const filteredData = computed(() => {
  let filtered = props.records;

  // 日期筛选
  if (exportForm.value.dateRangeType === 'custom' && 
      exportForm.value.dateRange && 
      exportForm.value.dateRange[0] && 
      exportForm.value.dateRange[1]) {
    const [startDate, endDate] = exportForm.value.dateRange;
    filtered = filtered.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate >= new Date(startDate) && recordDate <= new Date(endDate);
    });
  }

  // 类别筛选
  if (exportForm.value.categoryFilterType === 'selected' && 
      exportForm.value.selectedCategories.length > 0) {
    filtered = filtered.filter(record => 
      exportForm.value.selectedCategories.includes(record.category)
    );
  }

  const count = filtered.length;
  const amount = filtered.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0);

  return { count, amount };
});

const filteredRecords = computed(() => filteredData.value.count);
const totalAmount = computed(() => filteredData.value.amount);

// 检查是否可以导出
const canExport = computed(() => {
  if (filteredRecords.value === 0) return false;
  if (!exportForm.value.filename.trim()) return false;
  if (exportForm.value.dateRangeType === 'custom' && !exportForm.value.dateRange) return false;
  if (exportForm.value.categoryFilterType === 'selected' && exportForm.value.selectedCategories.length === 0) return false;
  return true;
});

// 处理日期范围类型变化
const handleDateRangeTypeChange = (type) => {
  if (type === 'all') {
    exportForm.value.dateRange = null;
  }
};

// 处理类别筛选类型变化
const handleCategoryFilterTypeChange = (type) => {
  if (type === 'all') {
    exportForm.value.selectedCategories = [];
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
      format: 'zip', // 明确指定为压缩包格式
      filename: exportForm.value.filename,
      petInfo: props.petInfo,
      dateRange: exportForm.value.dateRangeType === 'custom' ? {
        start: exportForm.value.dateRange[0],
        end: exportForm.value.dateRange[1]
      } : null,
      categories: exportForm.value.categoryFilterType === 'selected' ?
        exportForm.value.selectedCategories : [],
      includeImages: true,
      downloadImages: true, // 确保下载图片
      hideAmounts: exportForm.value.hideAmounts
    };

    const result = await exportExpenseRecords(props.records, options);
    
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
  if (newPetInfo && exportForm.value) {
    exportForm.value.filename = generateDefaultFilename();
  }
}, { deep: true, immediate: true });

// 监听对话框显示状态，重置表单
watch(visible, (newVisible) => {
  if (newVisible) {
    exportForm.value = {
      dateRangeType: 'all',
      dateRange: null,
      categoryFilterType: 'all',
      selectedCategories: [],
      hideAmounts: false,
      filename: generateDefaultFilename()
    };
  }
});


</script>

<style scoped>
.format-description,
.privacy-description,
.image-description {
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

.export-format-info {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.dialog-footer {
  display: flex;
  justify-content: center;
  gap: 12px;
}

/* 对话框整体样式 */
:deep(.export-dialog .el-dialog__body) {
  padding: 16px 20px;
}

:deep(.export-dialog .el-dialog__header) {
  padding: 16px 20px 0;
}

:deep(.export-dialog .el-dialog__footer) {
  padding: 12px 20px 16px;
}

/* 表单样式优化 */
.export-form {
  margin: 0;
}

:deep(.el-form-item) {
  margin-bottom: 20px;
  align-items: flex-start;
}

:deep(.el-form-item:last-child) {
  margin-bottom: 0;
}

:deep(.el-form-item__label) {
  font-weight: 500;
  color: #303133;
  font-size: 14px;
  line-height: 32px;
  text-align: right;
  padding-right: 12px;
}

:deep(.el-form-item__content) {
  line-height: 32px;
}

/* 格式信息样式 */
.format-info {
  display: flex;
  align-items: center;
  gap: 12px;
}

.format-desc {
  font-size: 13px;
  color: #606266;
}

/* 文件名预览 */
.filename-preview {
  font-size: 12px;
  color: #909399;
  margin-top: 8px;
}

/* 导出统计 */
.export-stats {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

/* 内联单选组 */
.inline-radio-group {
  display: flex;
  gap: 24px;
}

:deep(.inline-radio-group .el-radio) {
  margin-right: 0;
}

/* 对话框底部按钮 */
.dialog-footer {
  display: flex;
  justify-content: center;
  gap: 12px;
  padding: 0;
}

.cancel-btn {
  min-width: 80px;
  height: 36px;
}

.export-action-btn {
  min-width: 120px;
  height: 36px;
  font-weight: 500;
}
</style>
