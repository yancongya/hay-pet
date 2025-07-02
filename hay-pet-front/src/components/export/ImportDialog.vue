<template>
  <el-dialog
    v-model="visible"
    title="导入体重记录"
    width="600px"
    :before-close="handleClose"
  >
    <!-- 步骤指示器 -->
    <el-steps :active="currentStep" align-center class="import-steps">
      <el-step title="选择文件" />
      <el-step title="预览数据" />
      <el-step title="导入完成" />
    </el-steps>

    <!-- 步骤1: 文件选择 -->
    <div v-if="currentStep === 0" class="step-content">
      <el-upload
        ref="uploadRef"
        class="upload-area"
        drag
        :auto-upload="false"
        :show-file-list="false"
        :on-change="handleFileChange"
        accept=".csv,.json"
      >
        <el-icon class="el-icon--upload"><UploadFilled /></el-icon>
        <div class="el-upload__text">
          将文件拖到此处，或<em>点击上传</em>
        </div>
        <template #tip>
          <div class="el-upload__tip">
            支持 CSV 和 JSON 格式文件，文件大小不超过 10MB
          </div>
        </template>
      </el-upload>

      <!-- 已选择的文件 -->
      <div v-if="selectedFile" class="selected-file">
        <el-card>
          <div class="file-info">
            <el-icon><Document /></el-icon>
            <div class="file-details">
              <div class="file-name">{{ selectedFile.name }}</div>
              <div class="file-meta">
                {{ formatFileSize(selectedFile.size) }} • 
                {{ selectedFile.type || '未知类型' }}
              </div>
            </div>
            <el-button 
              type="danger" 
              size="small" 
              text 
              @click="removeFile"
            >
              <el-icon><Delete /></el-icon>
            </el-button>
          </div>
        </el-card>
      </div>

      <!-- 导入选项 -->
      <div v-if="selectedFile" class="import-options">
        <el-form :model="importOptions" label-width="120px" size="default">
          <el-form-item label="重复处理">
            <el-radio-group v-model="importOptions.skipDuplicates">
              <el-radio :value="true">跳过重复记录</el-radio>
              <el-radio :value="false">覆盖重复记录</el-radio>
            </el-radio-group>
            <div class="option-description">
              重复记录判断依据：相同日期的记录
            </div>
          </el-form-item>
          
          <el-form-item label="数据验证">
            <el-switch v-model="importOptions.validateData" />
            <div class="option-description">
              开启后将验证日期格式和体重数值的有效性
            </div>
          </el-form-item>
        </el-form>
      </div>
    </div>

    <!-- 步骤2: 数据预览 -->
    <div v-if="currentStep === 1" class="step-content">
      <div class="preview-header">
        <el-alert
          :title="`解析成功，共找到 ${previewData.length} 条记录`"
          type="success"
          :closable="false"
        />
      </div>

      <!-- 数据预览表格 -->
      <el-table 
        :data="previewData.slice(0, 10)" 
        class="preview-table"
        max-height="300"
      >
        <el-table-column prop="date" label="日期" width="120" />
        <el-table-column label="体重" width="120">
          <template #default="{ row }">
            {{ formatPreviewWeight(row.weight) }}
          </template>
        </el-table-column>
        <el-table-column prop="notes" label="备注" show-overflow-tooltip />
        <el-table-column label="状态" width="80">
          <template #default="{ row }">
            <el-tag 
              :type="row.isValid ? 'success' : 'danger'" 
              size="small"
            >
              {{ row.isValid ? '有效' : '无效' }}
            </el-tag>
          </template>
        </el-table-column>
      </el-table>

      <div v-if="previewData.length > 10" class="preview-more">
        <el-text type="info">
          仅显示前10条记录，导入时将处理全部 {{ previewData.length }} 条记录
        </el-text>
      </div>

      <!-- 验证结果 -->
      <div v-if="validationErrors.length > 0" class="validation-errors">
        <el-alert
          title="数据验证警告"
          type="warning"
          :closable="false"
        >
          <ul>
            <li v-for="error in validationErrors.slice(0, 5)" :key="error">
              {{ error }}
            </li>
            <li v-if="validationErrors.length > 5">
              还有 {{ validationErrors.length - 5 }} 个错误...
            </li>
          </ul>
        </el-alert>
      </div>
    </div>

    <!-- 步骤3: 导入结果 -->
    <div v-if="currentStep === 2" class="step-content">
      <div class="import-result">
        <el-result
          :icon="importResult.success ? 'success' : 'error'"
          :title="importResult.success ? '导入成功' : '导入失败'"
        >
          <template #sub-title>
            <div v-if="importResult.success" class="result-details">
              <p>总记录数: {{ importResult.totalRecords }}</p>
              <p>成功导入: {{ importResult.importedRecords }}</p>
              <p v-if="importResult.skippedRecords > 0">
                跳过记录: {{ importResult.skippedRecords }}
              </p>
            </div>
            <div v-else class="error-details">
              {{ importResult.error }}
            </div>
          </template>
        </el-result>

        <!-- 错误详情 -->
        <div v-if="importResult.errors && importResult.errors.length > 0" class="import-errors">
          <el-collapse>
            <el-collapse-item title="查看错误详情">
              <ul>
                <li v-for="error in importResult.errors" :key="error">
                  {{ error }}
                </li>
              </ul>
            </el-collapse-item>
          </el-collapse>
        </div>
      </div>
    </div>

    <template #footer>
      <div class="dialog-footer">
        <el-button @click="handleClose">
          {{ currentStep === 2 ? '关闭' : '取消' }}
        </el-button>
        
        <el-button 
          v-if="currentStep === 0" 
          type="primary" 
          @click="nextStep"
          :disabled="!selectedFile"
        >
          下一步
        </el-button>
        
        <div v-if="currentStep === 1" class="step-buttons">
          <el-button @click="prevStep">上一步</el-button>
          <el-button 
            type="primary" 
            @click="startImport"
            :loading="importing"
            :disabled="!canImport"
          >
            {{ importing ? '导入中...' : '开始导入' }}
          </el-button>
        </div>
      </div>
    </template>
  </el-dialog>
</template>

<script setup>
import { ref, computed, watch } from 'vue';
import { ElMessage } from 'element-plus';
import { UploadFilled, Document, Delete } from '@element-plus/icons-vue';
import Papa from 'papaparse';
import { importWeightRecords } from '@/utils/dataExport';
import { formatWeight } from '@/utils/settings';

const props = defineProps({
  modelValue: {
    type: Boolean,
    default: false
  },
  petId: {
    type: String,
    required: true
  }
});

const emit = defineEmits(['update:modelValue', 'imported']);

const visible = computed({
  get: () => props.modelValue,
  set: (value) => emit('update:modelValue', value)
});

const currentStep = ref(0);
const selectedFile = ref(null);
const previewData = ref([]);
const validationErrors = ref([]);
const importing = ref(false);
const importResult = ref({});

const importOptions = ref({
  skipDuplicates: true,
  validateData: true
});

// 检查是否可以导入
const canImport = computed(() => {
  return previewData.value.length > 0 && 
         (validationErrors.value.length === 0 || !importOptions.value.validateData);
});

// 处理文件选择
const handleFileChange = (file) => {
  if (file.size > 10 * 1024 * 1024) {
    ElMessage.error('文件大小不能超过 10MB');
    return;
  }
  
  selectedFile.value = file.raw;
};

// 移除文件
const removeFile = () => {
  selectedFile.value = null;
  previewData.value = [];
  validationErrors.value = [];
};

// 格式化文件大小
const formatFileSize = (bytes) => {
  if (bytes === 0) return '0 B';
  const k = 1024;
  const sizes = ['B', 'KB', 'MB', 'GB'];
  const i = Math.floor(Math.log(bytes) / Math.log(k));
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
};

// 格式化预览体重
const formatPreviewWeight = (weight) => {
  if (typeof weight === 'number') {
    return formatWeight(weight);
  }
  return `${weight} g`;
};

// 下一步
const nextStep = async () => {
  if (currentStep.value === 0 && selectedFile.value) {
    await parseFileForPreview();
    currentStep.value = 1;
  }
};

// 上一步
const prevStep = () => {
  if (currentStep.value > 0) {
    currentStep.value--;
  }
};

// 解析文件预览
const parseFileForPreview = async () => {
  try {
    const fileExtension = selectedFile.value.name.split('.').pop().toLowerCase();
    let parsedData;

    if (fileExtension === 'csv') {
      parsedData = await parseCSVForPreview(selectedFile.value);
    } else if (fileExtension === 'json') {
      parsedData = await parseJSONForPreview(selectedFile.value);
    } else {
      throw new Error('不支持的文件格式');
    }

    // 验证数据
    const errors = [];
    const validatedData = parsedData.map((record, index) => {
      const isValidDate = record.date && !isNaN(Date.parse(record.date));
      const isValidWeight = record.weight && !isNaN(parseFloat(record.weight)) && parseFloat(record.weight) > 0;
      
      if (!isValidDate) {
        errors.push(`第${index + 1}行: 日期格式无效`);
      }
      if (!isValidWeight) {
        errors.push(`第${index + 1}行: 体重数据无效`);
      }

      return {
        ...record,
        isValid: isValidDate && isValidWeight
      };
    });

    previewData.value = validatedData;
    validationErrors.value = errors;
  } catch (error) {
    ElMessage.error(`文件解析失败: ${error.message}`);
    currentStep.value = 0;
  }
};

// 简化的CSV解析（用于预览）
const parseCSVForPreview = (file) => {
  return new Promise((resolve, reject) => {
    // 使用Papa Parse进行解析，与主解析函数保持一致
    Papa.parse(file, {
      header: true,
      skipEmptyLines: true,
      encoding: 'utf-8',
      comments: '#',
      delimiter: ',',
      quoteChar: '"',
      escapeChar: '"',
      transformHeader: (header) => {
        return header.trim().replace(/^["']|["']$/g, '');
      },
      complete: (results) => {
        try {
          const records = results.data
            .filter(row => {
              return row && typeof row === 'object' &&
                     (row['日期'] || row['date']) &&
                     (row['体重(kg)'] || row['体重(g)'] || row['weight']);
            })
            .map(row => {
              const dateStr = row['日期'] || row['date'] || '';
              let weight = 0;

              if (row['体重(g)']) {
                weight = parseFloat(row['体重(g)']);
              } else if (row['体重(kg)']) {
                weight = parseFloat(row['体重(kg)']) * 1000; // 转换为克
              } else if (row['weight']) {
                weight = parseFloat(row['weight']);
              }

              // 标准化日期格式
              let normalizedDate = '';
              try {
                const date = new Date(dateStr);
                if (!isNaN(date.getTime())) {
                  normalizedDate = date.toISOString().split('T')[0]; // YYYY-MM-DD格式
                } else {
                  normalizedDate = dateStr; // 保持原格式
                }
              } catch (e) {
                normalizedDate = dateStr; // 保持原格式
              }

              return {
                date: normalizedDate,
                weight: weight,
                notes: row['备注'] || row['notes'] || ''
              };
            })
            .filter(record => record.date && record.weight > 0);

          resolve(records);
        } catch (error) {
          reject(new Error(`数据转换失败: ${error.message}`));
        }
      },
      error: (error) => {
        reject(new Error(`CSV文件读取失败: ${error.message}`));
      }
    });
  });
};

// 简化的JSON解析（用于预览）
const parseJSONForPreview = (file) => {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = (e) => {
      try {
        const jsonData = JSON.parse(e.target.result);
        let records;

        if (jsonData.metadata && jsonData.records) {
          records = jsonData.records.map(record => ({
            date: record.date,
            weight: record.weight.grams || record.weight,
            notes: record.notes || ''
          }));
        } else if (Array.isArray(jsonData)) {
          records = jsonData;
        } else {
          throw new Error('不支持的JSON格式');
        }

        resolve(records);
      } catch (error) {
        reject(error);
      }
    };
    reader.onerror = () => reject(new Error('文件读取失败'));
    reader.readAsText(file, 'utf-8');
  });
};

// 开始导入
const startImport = async () => {
  importing.value = true;
  
  try {
    const result = await importWeightRecords(selectedFile.value, props.petId, importOptions.value);
    importResult.value = { success: true, ...result };
    currentStep.value = 2;
    emit('imported', result);
  } catch (error) {
    importResult.value = { 
      success: false, 
      error: error.message 
    };
    currentStep.value = 2;
  } finally {
    importing.value = false;
  }
};

// 处理关闭
const handleClose = () => {
  if (!importing.value) {
    visible.value = false;
  }
};

// 重置状态
const resetState = () => {
  currentStep.value = 0;
  selectedFile.value = null;
  previewData.value = [];
  validationErrors.value = [];
  importing.value = false;
  importResult.value = {};
  importOptions.value = {
    skipDuplicates: true,
    validateData: true
  };
};

// 监听对话框显示状态
watch(visible, (newVisible) => {
  if (newVisible) {
    resetState();
  }
});
</script>

<style scoped>
.import-steps {
  margin-bottom: 30px;
}

.step-content {
  min-height: 300px;
  padding: 20px 0;
}

.upload-area {
  margin-bottom: 20px;
}

.selected-file {
  margin-bottom: 20px;
}

.file-info {
  display: flex;
  align-items: center;
  gap: 12px;
}

.file-details {
  flex: 1;
}

.file-name {
  font-weight: 500;
  color: var(--el-text-color-primary);
}

.file-meta {
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-top: 4px;
}

.import-options {
  border-top: 1px solid var(--el-border-color-light);
  padding-top: 20px;
}

.option-description {
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-top: 4px;
}

.preview-header {
  margin-bottom: 16px;
}

.preview-table {
  margin-bottom: 16px;
}

.preview-more {
  text-align: center;
  margin-bottom: 16px;
}

.validation-errors {
  margin-top: 16px;
}

.validation-errors ul {
  margin: 8px 0 0 0;
  padding-left: 20px;
}

.import-result {
  text-align: center;
}

.result-details p {
  margin: 8px 0;
  font-size: 14px;
}

.error-details {
  color: var(--el-color-danger);
  font-size: 14px;
}

.import-errors {
  margin-top: 20px;
  text-align: left;
}

.import-errors ul {
  margin: 0;
  padding-left: 20px;
}

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
}

.step-buttons {
  display: flex;
  gap: 12px;
}
</style>
