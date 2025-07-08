<template>
  <el-dialog
    v-model="visible"
    title="导入花费记录"
    width="700px"
    :close-on-click-modal="false"
    @close="handleClose"
    class="import-dialog"
  >
    <!-- 步骤导航 -->
    <div class="step-navigation">
      <el-steps :active="currentStep" align-center>
        <el-step title="选择文件" description="上传CSV或JSON文件"></el-step>
        <el-step title="数据预览" description="检查和验证数据"></el-step>
        <el-step title="导入确认" description="配置导入选项"></el-step>
      </el-steps>
    </div>

    <!-- 步骤内容 -->
    <div class="step-content">
      <!-- 步骤1: 文件选择 -->
      <div v-if="currentStep === 0" class="step-panel file-selection-panel">
        <div class="panel-header">
          <h3>选择导入文件</h3>
          <p>支持 CSV、JSON 和 ZIP 格式的花费记录文件</p>
        </div>

        <div class="upload-container">
          <el-upload
            ref="uploadRef"
            :auto-upload="false"
            :show-file-list="false"
            :limit="1"
            accept=".csv,.json,.zip"
            @change="handleFileChange"
            @remove="handleFileRemove"
            drag
            class="upload-dragger"
          >
            <div class="upload-content">
              <el-icon class="upload-icon">
                <UploadFilled />
              </el-icon>
              <div class="upload-text">
                <div class="primary-text">将文件拖拽到此处，或点击选择文件</div>
                <div class="secondary-text">支持 CSV、JSON 和 ZIP 格式文件</div>
              </div>
            </div>
          </el-upload>
        </div>

        <!-- 文件信息卡片 -->
        <div v-if="fileInfo" class="file-info-card">
          <div class="file-header">
            <!-- 左侧：文件图标 + 文件名 -->
            <div class="file-left">
              <div class="file-icon-wrapper">
                <el-icon class="file-type-icon">
                  <Document />
                </el-icon>
              </div>
              <div class="file-name">{{ getDisplayFileName() }}</div>
            </div>

            <!-- 右侧：文件大小 + 格式 + 状态 + 删除按钮 -->
            <div class="file-right">
              <span class="file-size">{{ formatFileSize(fileInfo.size) }}</span>
              <span class="file-format-badge">{{ fileInfo.format }}</span>

              <div class="file-status">
                <el-tag v-if="fileInfo.isLoading" type="info" effect="light" class="status-tag">
                  <el-icon class="is-loading"><Loading /></el-icon>
                  解析中...
                </el-tag>
                <el-tag v-else-if="fileInfo.isValid === true" type="success" effect="light" class="status-tag">
                  <el-icon><SuccessFilled /></el-icon>
                  格式正确
                </el-tag>
                <el-tag v-else-if="fileInfo.isValid === false" type="danger" effect="light" class="status-tag">
                  <el-icon><WarningFilled /></el-icon>
                  格式错误
                </el-tag>
              </div>

              <el-button
                text
                size="small"
                @click="clearFile"
                class="delete-btn"
                title="删除文件"
              >
                <el-icon><Delete /></el-icon>
              </el-button>
            </div>
          </div>

          <div v-if="fileInfo.isValid === false && fileInfo.error" class="file-error">
            <el-alert
              :title="fileInfo.error"
              type="error"
              :closable="false"
              show-icon
            />
          </div>
        </div>


      </div>

      <!-- 步骤2: 数据预览 -->
      <div v-if="currentStep === 1" class="step-panel">
        <div class="preview-header">
          <h3>数据预览</h3>
          <p>请检查解析后的数据，红色标记的行存在验证错误</p>
        </div>

        <div v-if="parsedData && parsedData.length > 0" class="data-preview">
          <div class="preview-stats">
            <el-tag type="info">共 {{ parsedData.length }} 条记录</el-tag>
            <el-tag v-if="validationErrors.length > 0" type="warning">
              {{ validationErrors.length }} 个错误
            </el-tag>
            <el-tag v-if="duplicateRecords.length > 0" type="warning">
              {{ duplicateRecords.length }} 条重复
            </el-tag>
          </div>

          <el-table
            :data="previewTableData"
            max-height="300"
            class="preview-table"
            :row-class-name="getRowClassName"
          >
            <el-table-column prop="date" label="日期" width="120"></el-table-column>
            <el-table-column prop="category" label="类别" width="100"></el-table-column>
            <el-table-column prop="amount" label="金额" width="100">
              <template #default="{ row }">
                ¥{{ row.amount }}
              </template>
            </el-table-column>
            <el-table-column prop="description" label="描述" show-overflow-tooltip></el-table-column>
            <el-table-column label="状态" width="120">
              <template #default="{ row }">
                <div class="status-cell">
                  <el-icon v-if="row.hasError" color="#F56C6C"><WarningFilled /></el-icon>
                  <el-icon v-else-if="row.isDuplicate" color="#E6A23C"><Warning /></el-icon>
                  <el-icon v-else color="#67C23A"><SuccessFilled /></el-icon>
                  <span v-if="row.isDuplicate" class="duplicate-reason">{{ row.duplicateReason }}</span>
                </div>
              </template>
            </el-table-column>
          </el-table>

          <!-- 错误详情 -->
          <div v-if="validationErrors.length > 0" class="error-details">
            <el-collapse>
              <el-collapse-item title="查看错误详情">
                <div class="error-list">
                  <div v-for="(error, index) in validationErrors" :key="index" class="error-item">
                    <span class="error-row">第{{ error.row }}行:</span>
                    <span class="error-message">{{ error.message }}</span>
                  </div>
                </div>
              </el-collapse-item>
            </el-collapse>
          </div>

          <!-- 重复详情 -->
          <div v-if="duplicateDetails.length > 0" class="duplicate-details">
            <el-collapse>
              <el-collapse-item title="查看重复详情">
                <div class="duplicate-list">
                  <div v-for="(detail, index) in duplicateDetails" :key="index" class="duplicate-item">
                    <div class="duplicate-header">
                      <span class="duplicate-row">第{{ detail.record.originalRow }}行:</span>
                      <el-tag type="warning" size="small">{{ detail.reason }}</el-tag>
                    </div>
                    <div class="duplicate-content">
                      <div class="record-info">
                        <strong>导入记录:</strong> {{ detail.record.date }} | {{ detail.record.category }} | ¥{{ detail.record.amount }}
                      </div>
                      <div v-if="detail.duplicateWith" class="existing-info">
                        <strong>现有记录:</strong> {{ detail.duplicateWith.date }} | {{ detail.duplicateWith.category }} | ¥{{ detail.duplicateWith.amount }}
                      </div>
                    </div>
                  </div>
                </div>
              </el-collapse-item>
            </el-collapse>
          </div>
        </div>

        <div v-else class="no-data">
          <el-empty description="暂无数据"></el-empty>
        </div>
      </div>

      <!-- 步骤3: 导入确认 -->
      <div v-if="currentStep === 2" class="step-panel confirm-panel">
        <div class="panel-header">
          <h3>导入确认</h3>
          <p>请确认导入设置并开始导入</p>
        </div>

        <!-- 导入统计概览 -->
        <div class="stats-overview">
          <div class="stats-row">
            <div class="stat-card">
              <div class="stat-number">{{ parsedData?.length || 0 }}</div>
              <div class="stat-label">总记录数</div>
            </div>
            <div class="stat-card success">
              <div class="stat-number">{{ validRecordsCount }}</div>
              <div class="stat-label">有效记录</div>
            </div>
            <div class="stat-card danger" v-if="validationErrors.length > 0">
              <div class="stat-number">{{ validationErrors.length }}</div>
              <div class="stat-label">错误记录</div>
            </div>
            <div class="stat-card warning" v-if="duplicateRecords.length > 0">
              <div class="stat-number">{{ duplicateRecords.length }}</div>
              <div class="stat-label">重复记录</div>
            </div>
            <div class="stat-card primary">
              <div class="stat-number">{{ estimatedImportCount }}</div>
              <div class="stat-label">预计导入</div>
            </div>
          </div>
        </div>

        <!-- 导入选项 -->
        <div class="import-options-grid">
          <div class="option-group">
            <div class="option-title">
              <el-icon><Warning /></el-icon>
              <span>重复数据处理</span>
            </div>
            <el-radio-group v-model="importOptions.duplicateStrategy" class="option-radios">
              <el-radio value="skip">跳过</el-radio>
              <el-radio value="overwrite">覆盖</el-radio>
              <el-radio value="import">都保留</el-radio>
            </el-radio-group>
          </div>

          <div class="option-group">
            <div class="option-title">
              <el-icon><WarningFilled /></el-icon>
              <span>错误数据处理</span>
            </div>
            <el-radio-group v-model="importOptions.errorStrategy" class="option-radios">
              <el-radio value="skip">跳过错误</el-radio>
              <el-radio value="abort">遇到错误停止</el-radio>
            </el-radio-group>
          </div>
        </div>

        <!-- 导入进度 -->
        <div v-if="importing" class="import-progress">
          <el-progress
            :percentage="importProgress"
            :status="importStatus"
            :stroke-width="8"
          ></el-progress>
          <p class="progress-text">{{ importProgressText }}</p>
        </div>
      </div>
    </div>

    <template #footer>
      <div class="dialog-footer">
        <el-button @click="handleClose">取消</el-button>

        <!-- 步骤导航按钮 -->
        <div class="step-buttons">
          <el-button
            v-if="currentStep > 0"
            @click="prevStep"
            :disabled="importing"
          >
            上一步
          </el-button>

          <el-button
            v-if="currentStep < 2"
            type="primary"
            @click="nextStep"
            :disabled="!canProceedToNext"
          >
            下一步
          </el-button>

          <el-button
            v-if="currentStep === 2"
            type="primary"
            @click="handleImport"
            :disabled="!canImport || importing"
            :loading="importing"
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
import { ElMessage, ElMessageBox } from 'element-plus';
import {
  UploadFilled,
  Document,
  WarningFilled,
  Warning,
  SuccessFilled,
  Loading,
  CircleClose,
  RefreshRight,
  CirclePlus,
  CloseBold,
  Delete
} from '@element-plus/icons-vue';
import Papa from 'papaparse';
import JSZip from 'jszip';
import {
  parseCSVData,
  parseJSONData,
  validateImportData,
  cleanImportData,
  detectDuplicateRecords
} from '@/utils/expenseDataExport';
import { supabase } from '@/utils/supabase';

const props = defineProps({
  modelValue: {
    type: Boolean,
    default: false
  },
  petInfo: {
    type: Object,
    default: () => ({})
  }
});

const emit = defineEmits(['update:modelValue', 'imported']);

const visible = computed({
  get: () => props.modelValue,
  set: (value) => emit('update:modelValue', value)
});

// 步骤管理
const currentStep = ref(0);
const uploadRef = ref();

// 文件和数据状态
const fileInfo = ref(null);
const parsedData = ref([]);
const validationErrors = ref([]);
const duplicateRecords = ref([]);
const duplicateDetails = ref([]); // 存储重复详情
const importMetadata = ref(null); // 存储导入文件的元数据

// 导入状态
const importing = ref(false);
const importProgress = ref(0);
const importStatus = ref('');
const importProgressText = ref('');
const importForm = ref({});

// 导入选项
const importOptions = ref({
  duplicateStrategy: 'skip', // skip, overwrite, import
  errorStrategy: 'skip' // skip, abort
});

// 计算属性
const previewTableData = computed(() => {
  return parsedData.value.slice(0, 10); // 只显示前10条用于预览
});

const validRecordsCount = computed(() => {
  return parsedData.value.length - validationErrors.value.length;
});

const estimatedImportCount = computed(() => {
  let count = validRecordsCount.value;

  if (importOptions.value.duplicateStrategy === 'skip') {
    count -= duplicateRecords.value.length;
  }

  return Math.max(0, count);
});

const canProceedToNext = computed(() => {
  if (currentStep.value === 0) {
    return fileInfo.value && fileInfo.value.isValid;
  }
  if (currentStep.value === 1) {
    return parsedData.value.length > 0;
  }
  return false;
});

const canImport = computed(() => {
  return parsedData.value.length > 0 &&
         (importOptions.value.errorStrategy === 'skip' || validationErrors.value.length === 0);
});

// 步骤导航
const nextStep = () => {
  if (currentStep.value < 2) {
    currentStep.value++;
  }
};

const prevStep = () => {
  if (currentStep.value > 0) {
    currentStep.value--;
  }
};

// 处理文件选择
const handleFileChange = async (file) => {
  console.log('文件选择:', file);

  const info = {
    name: file.name,
    size: file.size,
    type: file.raw.type,
    format: detectFileFormat(file.name),
    isValid: null, // 初始状态为null，表示正在解析
    isLoading: true
  };

  fileInfo.value = info;

  // 解析文件内容
  try {
    await parseFileContent(file.raw, info.format);
    fileInfo.value.isValid = true;
    fileInfo.value.isLoading = false;
  } catch (error) {
    console.error('文件解析失败:', error);
    ElMessage.error('文件解析失败: ' + error.message);
    fileInfo.value.isValid = false;
    fileInfo.value.isLoading = false;
    fileInfo.value.error = error.message;
  }
};

// 处理文件移除
const handleFileRemove = () => {
  fileInfo.value = null;
  parsedData.value = [];
  validationErrors.value = [];
  duplicateRecords.value = [];
  importMetadata.value = null;
  currentStep.value = 0;
};

// 检测文件格式
const detectFileFormat = (filename) => {
  const ext = filename.split('.').pop().toLowerCase();
  switch (ext) {
    case 'csv': return 'CSV';
    case 'json': return 'JSON';
    case 'zip': return 'ZIP';
    default: return '未知';
  }
};

// 解析文件内容
const parseFileContent = async (file, format) => {
  let data = [];

  if (format === 'CSV') {
    const content = await readFileAsText(file);
    data = await parseCSVData(content);
  } else if (format === 'JSON') {
    const content = await readFileAsText(file);
    data = parseJSONData(content);
  } else if (format === 'ZIP') {
    data = await parseZIPFile(file);
  } else {
    throw new Error('不支持的文件格式');
  }

  // 数据清洗
  const cleanedData = cleanImportData(data);
  parsedData.value = cleanedData;

  // 验证数据
  const validation = validateImportData(cleanedData);
  validationErrors.value = validation.errors;

  // 检测重复数据 - 从数据库获取现有数据进行比较
  const existingRecords = await getExistingRecords();
  const duplicateResult = await detectDuplicateRecords(cleanedData, existingRecords);
  duplicateRecords.value = duplicateResult.totalDuplicates;

  // 保存重复详情用于显示
  duplicateDetails.value = duplicateResult.duplicateDetails || [];

  // 标记数据状态
  markDataStatus();
};

// 读取文件为文本
const readFileAsText = (file) => {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = (e) => resolve(e.target.result);
    reader.onerror = () => reject(new Error('文件读取失败'));
    reader.readAsText(file);
  });
};

// 解析ZIP文件
const parseZIPFile = async (file) => {
  try {
    const zip = new JSZip();
    const zipContent = await zip.loadAsync(file);

    // 查找元数据文件
    const metadataFile = Object.keys(zipContent.files).find(name => name === 'metadata.json');
    if (metadataFile) {
      try {
        const metadataContent = await zipContent.files[metadataFile].async('text');
        importMetadata.value = JSON.parse(metadataContent);
        console.log('读取到元数据:', importMetadata.value);
      } catch (error) {
        console.warn('读取元数据失败:', error);
        importMetadata.value = null;
      }
    }

    // 查找数据文件
    const jsonFile = Object.keys(zipContent.files).find(name =>
      name.endsWith('.json') && !name.includes('stats') && !name.includes('download_stats') && name !== 'metadata.json'
    );
    const csvFile = Object.keys(zipContent.files).find(name => name.endsWith('.csv'));

    let data = [];

    if (jsonFile) {
      // 解析JSON数据文件
      const jsonContent = await zipContent.files[jsonFile].async('text');
      data = parseJSONData(jsonContent);
    } else if (csvFile) {
      // 解析CSV数据文件
      const csvContent = await zipContent.files[csvFile].async('text');
      data = await parseCSVData(csvContent);
    } else {
      throw new Error('ZIP文件中未找到有效的数据文件（JSON或CSV）');
    }

    // 处理图片文件
    const imageFiles = Object.keys(zipContent.files).filter(name =>
      name.startsWith('images/') && !name.endsWith('/')
    );

    // 为每条记录匹配对应的图片
    if (imageFiles.length > 0) {
      data = await processImagesFromZip(data, zipContent, imageFiles);
    }

    return data;
  } catch (error) {
    throw new Error('ZIP文件解析失败: ' + error.message);
  }
};

// 处理ZIP中的图片文件
const processImagesFromZip = async (data, zipContent, imageFiles) => {
  console.log('开始处理ZIP中的图片文件...');
  console.log('找到的图片文件:', imageFiles);

  // 创建图片文件映射
  const imageMap = new Map();

  for (const imagePath of imageFiles) {
    try {
      console.log('处理图片文件:', imagePath);
      const imageBlob = await zipContent.files[imagePath].async('blob');
      const imageName = imagePath.split('/').pop();
      console.log('图片文件名:', imageName, '大小:', imageBlob.size, 'bytes');

      // 根据文件扩展名设置正确的MIME类型
      const fileExt = imageName.split('.').pop().toLowerCase();
      const mimeTypeMap = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'gif': 'image/gif',
        'webp': 'image/webp',
        'bmp': 'image/bmp'
      };
      const mimeType = mimeTypeMap[fileExt] || 'image/jpeg';

      // 创建带有正确MIME类型的新blob
      const typedBlob = new Blob([imageBlob], { type: mimeType });
      console.log('设置MIME类型:', mimeType, '文件扩展名:', fileExt);

      // 存储 blob 对象而不是 URL，用于后续上传
      imageMap.set(imageName, typedBlob);
    } catch (error) {
      console.warn(`处理图片 ${imagePath} 失败:`, error);
    }
  }

  console.log('图片文件映射创建完成，共', imageMap.size, '个图片文件');

  // 为数据记录匹配图片
  return data.map(record => {
    console.log('处理记录:', record.id, '原始图片信息:', record.images);

    if (record.id) {
      const recordImages = [];

      // 查找匹配的图片文件
      for (const [imageName, imageBlob] of imageMap) {
        // 解析图片文件名格式: record_{recordId}_{type}.{ext}
        // recordId 可能是数字ID或UUID格式
        const match = imageName.match(/^record_([^_]+)_(.+)\.(.+)$/);
        if (match) {
          const [, recordId, type, ext] = match;
          console.log('解析图片文件名:', { imageName, recordId, type, ext });

          // 检查是否匹配当前记录（支持数字ID和UUID）
          if (record.id && record.id.toString() === recordId) {
            console.log('找到匹配的图片:', imageName, '对应记录:', record.id);
            recordImages.push({
              name: imageName,
              type: type,
              blob: imageBlob
            });
          }
        } else {
          console.warn('图片文件名格式不匹配:', imageName);
        }
      }

      if (recordImages.length > 0) {
        console.log('记录', record.id, '匹配到', recordImages.length, '张图片');
        return {
          ...record,
          images: recordImages
        };
      } else {
        console.log('记录', record.id, '没有匹配到图片');
      }
    }

    return record;
  });
};

// 上传单张图片到 Supabase
const uploadImageToSupabase = async (imageBlob, imageName, userId) => {
  try {
    const fileExt = imageName.split('.').pop();
    const fileName = `${userId}/expense-images/${Date.now()}_${Math.random().toString(36).substr(2, 9)}.${fileExt}`;

    // 上传到存储
    const { data: uploadData, error: uploadError } = await supabase.storage
      .from('pet-media')
      .upload(fileName, imageBlob, {
        contentType: imageBlob.type || 'image/jpeg',
        cacheControl: '3600',
        upsert: false
      });

    if (uploadError) {
      throw new Error(`图片上传失败: ${uploadError.message}`);
    }

    // 获取公开URL
    const { data: { publicUrl } } = supabase.storage
      .from('pet-media')
      .getPublicUrl(fileName);

    return {
      url: publicUrl,
      path: fileName
    };
  } catch (error) {
    console.error('图片上传失败:', error);
    throw error;
  }
};





// 获取现有记录用于重复检测
const getExistingRecords = async () => {
  try {
    if (!props.petInfo?.id) {
      return [];
    }

    const { data, error } = await supabase
      .from('expense_records')
      .select('id, date, category, amount, description')
      .eq('pet_id', props.petInfo.id);

    if (error) {
      console.error('获取现有记录失败:', error);
      return [];
    }

    return data || [];
  } catch (error) {
    console.error('获取现有记录失败:', error);
    return [];
  }
};

// 标记数据状态
const markDataStatus = () => {
  parsedData.value.forEach((record, index) => {
    record.hasError = validationErrors.value.some(error => error.row === index + 1);
    record.isDuplicate = duplicateRecords.value.includes(index);

    // 添加重复详情
    const duplicateDetail = duplicateDetails.value.find(d => d.index === index);
    if (duplicateDetail) {
      record.duplicateReason = duplicateDetail.reason;
      record.duplicateWith = duplicateDetail.duplicateWith;
    }
  });
};

// 获取表格行样式
const getRowClassName = ({ row, rowIndex }) => {
  if (row.hasError) return 'error-row';
  if (row.isDuplicate) return 'warning-row';
  return '';
};

// 格式化文件大小
const formatFileSize = (bytes) => {
  if (bytes === 0) return '0 Bytes';
  const k = 1024;
  const sizes = ['Bytes', 'KB', 'MB', 'GB'];
  const i = Math.floor(Math.log(bytes) / Math.log(k));
  return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
};

// 获取显示的文件名
const getDisplayFileName = () => {
  if (!fileInfo.value) return '';

  // 如果有元数据且包含宠物名称，生成新的文件名
  if (importMetadata.value && importMetadata.value.petName) {
    const today = new Date().toISOString().split('T')[0];
    const petName = importMetadata.value.petName;
    const extension = fileInfo.value.name.split('.').pop();
    return `${petName}-花费记录-${today}.${extension}`;
  }

  // 否则使用原始文件名
  return fileInfo.value.name;
};

// 处理导入
const handleImport = async () => {
  if (!canImport.value) {
    ElMessage.error('数据验证未通过，无法导入');
    return;
  }

  try {
    const confirmed = await ElMessageBox.confirm(
      `确定要导入 ${estimatedImportCount.value} 条记录吗？`,
      '确认导入',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    if (confirmed) {
      importing.value = true;
      importProgress.value = 0;
      importStatus.value = '';

      await performImport();

      ElMessage.success(`导入成功！共导入 ${estimatedImportCount.value} 条记录`);
      emit('imported', {
        recordCount: estimatedImportCount.value,
        totalRecords: parsedData.value.length,
        errors: validationErrors.value.length,
        duplicates: duplicateRecords.value.length
      });

      handleClose();
    }
  } catch (error) {
    if (error !== 'cancel') {
      console.error('导入失败:', error);
      ElMessage.error('导入失败: ' + error.message);
    }
  } finally {
    importing.value = false;
  }
};

// 执行导入
const performImport = async () => {
  // 获取当前用户信息
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) {
    throw new Error('用户未登录');
  }

  const recordsToImport = [];

  // 根据策略过滤数据
  const recordsToOverwrite = []; // 需要覆盖的记录

  parsedData.value.forEach((record, index) => {
    // 跳过错误记录
    if (importOptions.value.errorStrategy === 'skip' && record.hasError) {
      return;
    }

    // 处理重复记录
    if (record.isDuplicate) {
      if (importOptions.value.duplicateStrategy === 'skip') {
        return; // 跳过重复记录
      } else if (importOptions.value.duplicateStrategy === 'overwrite') {
        // 覆盖现有记录
        const duplicateDetail = duplicateDetails.value.find(d => d.index === index);
        if (duplicateDetail && duplicateDetail.duplicateWith && duplicateDetail.duplicateWith.id) {
          recordsToOverwrite.push({
            existingId: duplicateDetail.duplicateWith.id,
            newData: {
              date: record.date,
              category: record.category,
              amount: record.amount,
              description: record.description,
              images: record.images,
              pet_id: props.petInfo.id
            }
          });
          return; // 不添加到新增记录中
        }
      }
      // 如果是 'import' 策略，继续添加到新增记录中
    }

    console.log('准备导入记录:', record.id, '图片数量:', record.images ? record.images.length : 0);
    recordsToImport.push({
      date: record.date,
      category: record.category,
      amount: record.amount,
      description: record.description,
      images: record.images,
      pet_id: props.petInfo.id
    });
  });

  // 先处理覆盖记录
  if (recordsToOverwrite.length > 0) {
    importProgressText.value = `正在覆盖 ${recordsToOverwrite.length} 条现有记录...`;

    for (const overwriteRecord of recordsToOverwrite) {
      try {
        // 处理图片上传
        let imageUrls = [];
        let imagePaths = [];

        if (overwriteRecord.newData.images && Array.isArray(overwriteRecord.newData.images) && overwriteRecord.newData.images.length > 0) {
          for (const image of overwriteRecord.newData.images) {
            if (image && typeof image === 'object' && image.blob) {
              try {
                const uploadResult = await uploadImageToSupabase(image.blob, image.name, user.id);
                imageUrls.push(uploadResult.url);
                imagePaths.push(uploadResult.path);
              } catch (error) {
                console.warn(`覆盖记录图片上传失败:`, error);
              }
            }
          }
        }

        // 更新现有记录
        const updateData = {
          ...overwriteRecord.newData,
          image_urls: imageUrls,
          image_paths: imagePaths
        };
        delete updateData.images; // 移除临时字段

        const { error: updateError } = await supabase
          .from('expense_records')
          .update(updateData)
          .eq('id', overwriteRecord.existingId);

        if (updateError) {
          console.error('覆盖记录失败:', updateError);
        } else {
          console.log('成功覆盖记录:', overwriteRecord.existingId);
        }
      } catch (error) {
        console.error('处理覆盖记录失败:', error);
      }
    }
  }

  // 批量导入新记录到数据库
  const batchSize = 5; // 减少批次大小，因为需要处理图片上传
  const totalBatches = Math.ceil(recordsToImport.length / batchSize);

  for (let i = 0; i < totalBatches; i++) {
    const batch = recordsToImport.slice(i * batchSize, (i + 1) * batchSize);

    importProgressText.value = `正在导入第 ${i + 1}/${totalBatches} 批数据...`;

    // 处理批次中的每条记录
    for (let j = 0; j < batch.length; j++) {
      const record = batch[j];

      try {
        // 处理图片上传
        let imageUrls = [];
        let imagePaths = [];

        console.log('处理记录图片:', record.images);
        if (record.images && Array.isArray(record.images) && record.images.length > 0) {
          importProgressText.value = `正在上传第 ${i * batchSize + j + 1} 条记录的图片...`;
          console.log('开始上传', record.images.length, '张图片');

          for (const image of record.images) {
            console.log('处理图片:', image);
            if (image && typeof image === 'object' && image.blob) {
              try {
                console.log('上传图片:', image.name, '大小:', image.blob.size);
                const uploadResult = await uploadImageToSupabase(image.blob, image.name, user.id);
                console.log('图片上传成功:', uploadResult);
                imageUrls.push(uploadResult.url);
                imagePaths.push(uploadResult.path);
              } catch (error) {
                console.warn(`图片 ${image.name} 上传失败:`, error);
              }
            } else {
              console.warn('图片对象格式不正确:', image);
            }
          }
        } else {
          console.log('记录没有图片或图片格式不正确');
        }

        // 准备记录数据
        const recordData = {
          user_id: user.id,
          pet_id: record.pet_id,
          category: record.category,
          amount: record.amount,
          date: record.date,
          description: record.description || null,
          image_url: imageUrls.length > 0 ? imageUrls[0] : null,
          image_path: imagePaths.length > 0 ? imagePaths[0] : null,
          additional_images: imageUrls.length > 1 ? JSON.stringify(imageUrls.slice(1)) : null,
          additional_image_paths: imagePaths.length > 1 ? JSON.stringify(imagePaths.slice(1)) : null
        };

        // 插入到数据库
        const { error } = await supabase
          .from('expense_records')
          .insert([recordData]);

        if (error) {
          throw error;
        }

      } catch (error) {
        console.error(`记录 ${i * batchSize + j + 1} 导入失败:`, error);
        if (importOptions.value.errorStrategy === 'abort') {
          throw new Error(`导入在第 ${i * batchSize + j + 1} 条记录时失败: ${error.message}`);
        }
      }
    }

    importProgress.value = Math.round(((i + 1) / totalBatches) * 100);
  }

  importProgressText.value = '导入完成';
  importProgress.value = 100;
  importStatus.value = 'success';
};

// 清除文件
const clearFile = () => {
  fileInfo.value = null;
  parsedData.value = [];
  validationErrors.value = [];
  duplicateRecords.value = [];
  importMetadata.value = null;
  // 重置上传组件
  if (uploadRef.value) {
    uploadRef.value.clearFiles();
  }
};

// 关闭对话框
const handleClose = () => {
  visible.value = false;
  currentStep.value = 0;
  fileInfo.value = null;
  parsedData.value = [];
  validationErrors.value = [];
  duplicateRecords.value = [];
  importMetadata.value = null;
  importing.value = false;
  importProgress.value = 0;
  importStatus.value = '';
  importProgressText.value = '';
  uploadRef.value?.clearFiles();
};

// 监听对话框显示状态，重置数据
watch(visible, (newVisible) => {
  if (newVisible) {
    importOptions.value = {
      duplicateStrategy: 'skip',
      errorStrategy: 'skip'
    };
  }
});
</script>

<style scoped>
/* 对话框样式 */
.import-dialog {
  --el-dialog-padding-primary: 20px;
}

/* 移除对话框标题栏背景色 - 使用更高优先级覆盖全局样式 */
.import-dialog :deep(.el-dialog__header) {
  background: transparent !important;
  background-color: transparent !important;
  background-image: none !important;
  border-bottom: none !important;
  padding: 16px 20px 0 !important;
  box-shadow: none !important;
  border-radius: 0 !important;
}

.import-dialog :deep(.el-dialog__title) {
  color: var(--el-text-color-primary) !important;
  font-weight: 600 !important;
}

/* 确保整个对话框没有额外的背景 */
.import-dialog :deep(.el-dialog) {
  background: var(--el-bg-color) !important;
}

.import-dialog :deep(.el-dialog__body) {
  background: transparent !important;
}

/* 步骤导航 */
.step-navigation {
  margin-bottom: 24px;
  padding: 0 20px;
}

:deep(.el-steps) {
  --el-steps-simple-border-radius: 4px;
}

:deep(.el-step__title) {
  font-size: 14px;
  line-height: 20px;
  margin-top: 8px;
}

:deep(.el-step__description) {
  font-size: 12px;
  line-height: 16px;
  margin-top: 4px;
}

/* 步骤内容 */
.step-content {
  min-height: 400px;
  padding: 0 20px;
}

.step-panel {
  animation: fadeIn 0.3s ease-in-out;
}

@keyframes fadeIn {
  from { opacity: 0; transform: translateY(10px); }
  to { opacity: 1; transform: translateY(0); }
}

/* 文件上传区域 */
.upload-area {
  width: 100%;
  margin: 0 auto;
}

.upload-dragger {
  width: 100%;
  border: 2px dashed var(--el-border-color);
  border-radius: 8px;
  background-color: var(--el-bg-color-page);
  transition: all 0.3s ease;
}

.upload-dragger:hover {
  border-color: var(--el-color-primary);
  background-color: var(--el-color-primary-light-9);
}

.upload-content {
  padding: 60px 20px;
  text-align: center;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
}

.upload-icon {
  font-size: 48px;
  color: var(--el-color-primary);
  margin-bottom: 16px;
  display: block;
}

.upload-text {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
}

.upload-text p {
  margin: 0;
  font-size: 16px;
  color: var(--el-text-color-regular);
  text-align: center;
}

.upload-hint {
  font-size: 14px !important;
  color: var(--el-text-color-secondary) !important;
  margin-top: 8px !important;
}

/* 文件信息卡片 */
.file-info-card {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 16px;
  background: var(--el-bg-color-page);
  border: 1px solid var(--el-border-color-light);
  border-radius: 8px;
}

.file-icon {
  font-size: 32px;
  color: var(--el-color-primary);
}

.file-details h4 {
  margin: 0 0 8px 0;
  font-size: 16px;
  color: var(--el-text-color-primary);
}

.file-details p {
  margin: 4px 0;
  font-size: 14px;
  color: var(--el-text-color-secondary);
}

/* 数据预览 */
.preview-header {
  margin-bottom: 20px;
}

.preview-header h3 {
  margin: 0 0 8px 0;
  font-size: 18px;
  color: var(--el-text-color-primary);
}

.preview-header p {
  margin: 0;
  font-size: 14px;
  color: var(--el-text-color-secondary);
}

.preview-stats {
  display: flex;
  gap: 12px;
  margin-bottom: 16px;
  flex-wrap: wrap;
  justify-content: flex-end;
}

.preview-table {
  margin-bottom: 16px;
}

:deep(.error-row) {
  background-color: rgba(245, 108, 108, 0.1);
}

:deep(.warning-row) {
  background-color: rgba(230, 162, 60, 0.1);
}

.error-details {
  margin-top: 16px;
}

.error-list {
  max-height: 200px;
  overflow-y: auto;
}

.error-item {
  display: flex;
  gap: 8px;
  margin-bottom: 8px;
  padding: 8px;
  background: var(--el-color-danger-light-9);
  border-radius: 4px;
}

.error-row {
  font-weight: 600;
  color: var(--el-color-danger);
  min-width: 60px;
}

.error-message {
  color: var(--el-text-color-regular);
}

/* 导入确认 */
.confirm-header {
  margin-bottom: 20px;
}

.confirm-header h3 {
  margin: 0 0 8px 0;
  font-size: 18px;
  color: var(--el-text-color-primary);
}

.confirm-header p {
  margin: 0;
  font-size: 14px;
  color: var(--el-text-color-secondary);
}

/* 导入确认内容 */
.confirm-content {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

/* 导入选项 */
.import-options {
  display: flex;
  flex-direction: column;
  gap: 20px;
}

.option-group h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.radio-group {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.radio-group .el-radio {
  margin-right: 0;
  margin-bottom: 0;
}

/* 导入统计 */
.import-statistics h4 {
  margin: 0 0 16px 0;
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
  gap: 12px;
  padding: 16px 0;
}

.stat-item {
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  padding: 8px;
  border-radius: 6px;
  background: var(--el-color-white);
  border: 1px solid var(--el-border-color-lighter);
}

.stat-item.highlight {
  background: var(--el-color-primary-light-9);
  border-color: var(--el-color-primary-light-7);
}

.stat-label {
  font-size: 12px;
  color: var(--el-text-color-secondary);
  margin-bottom: 4px;
}

.stat-value {
  font-size: 18px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.stat-value.valid {
  color: var(--el-color-success);
}

.stat-value.error {
  color: var(--el-color-danger);
}

.stat-value.warning {
  color: var(--el-color-warning);
}

.stat-value.primary {
  color: var(--el-color-primary);
}



/* 导入进度 */
.import-progress {
  margin-top: 20px;
  padding: 20px;
  background: var(--el-bg-color-page);
  border-radius: 8px;
  text-align: center;
}

.progress-text {
  margin-top: 12px;
  font-size: 14px;
  color: var(--el-text-color-secondary);
}

/* 底部按钮 */
.dialog-footer {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 12px;
}

.step-buttons {
  display: flex;
  gap: 12px;
}

/* 空数据状态 */
.no-data {
  text-align: center;
  padding: 40px 20px;
}

/* 文件选择面板样式 */
.file-selection-panel .panel-header {
  text-align: center;
  margin-bottom: 32px;
}

.file-selection-panel .panel-header h3 {
  margin: 0 0 8px 0;
  font-size: 20px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.file-selection-panel .panel-header p {
  margin: 0;
  font-size: 14px;
  color: var(--el-text-color-secondary);
}

.upload-container {
  margin-bottom: 24px;
}

.upload-dragger {
  width: 100%;
  border: 2px dashed var(--el-border-color);
  border-radius: 12px;
  background: var(--el-bg-color-page);
  transition: all 0.3s ease;
}

.upload-dragger:hover {
  border-color: var(--el-color-primary);
  background: var(--el-color-primary-light-9);
}

.upload-content {
  padding: 40px 20px;
  text-align: center;
}

.upload-icon {
  font-size: 48px;
  color: var(--el-color-primary);
  margin-bottom: 16px;
}

.upload-text .primary-text {
  font-size: 16px;
  color: var(--el-text-color-primary);
  margin-bottom: 8px;
}

.upload-text .secondary-text {
  font-size: 14px;
  color: var(--el-text-color-secondary);
}

/* 重新设计的文件信息卡片 - 细长横条布局 */
.file-selection-panel .file-info-card {
  background: var(--el-color-white);
  border: 1px solid var(--el-border-color-light);
  border-radius: 8px;
  padding: 12px 16px;
  margin-bottom: 24px;
  box-shadow: 0 1px 4px rgba(0, 0, 0, 0.04);
  min-height: 60px;
}

.file-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
}

.file-left {
  display: flex;
  align-items: center;
  gap: 12px;
  flex: 1;
  min-width: 0; /* 允许文本截断 */
}

.file-icon-wrapper {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 36px;
  height: 36px;
  background: var(--el-color-primary-light-9);
  border-radius: 8px;
  flex-shrink: 0;
}

.file-type-icon {
  font-size: 20px;
  color: var(--el-color-primary);
}

.file-name {
  font-size: 14px;
  font-weight: 500;
  color: var(--el-text-color-primary);
  word-break: break-all;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.file-right {
  display: flex;
  align-items: center;
  gap: 12px;
  flex-shrink: 0;
}

.file-size {
  font-size: 12px;
  color: var(--el-text-color-secondary);
  white-space: nowrap;
}

.file-format-badge {
  display: inline-flex;
  align-items: center;
  padding: 2px 6px;
  background: var(--el-color-info-light-9);
  color: var(--el-color-info);
  border-radius: 4px;
  font-size: 11px;
  font-weight: 500;
  text-transform: uppercase;
  white-space: nowrap;
}

.file-status {
  flex-shrink: 0;
}

.status-tag {
  font-size: 12px;
  padding: 4px 8px;
  border-radius: 6px;
  font-weight: 500;
  white-space: nowrap;
}

.status-tag .el-icon {
  margin-right: 2px;
  font-size: 12px;
}

.delete-btn {
  padding: 6px !important;
  border-radius: 6px !important;
  color: var(--el-text-color-secondary) !important;
  background: transparent !important;
  border: none !important;
  box-shadow: none !important;
  transition: all 0.2s ease !important;
  min-height: auto !important;
  height: auto !important;
}

.delete-btn:hover {
  background: var(--el-color-danger-light-9) !important;
  color: var(--el-color-danger) !important;
  box-shadow: none !important;
}

.delete-btn:focus {
  background: var(--el-color-danger-light-9) !important;
  color: var(--el-color-danger) !important;
  box-shadow: none !important;
  outline: none !important;
}

.delete-btn .el-icon {
  font-size: 16px;
  margin: 0 !important;
}

.file-error {
  margin-top: 16px;
}



/* 导入确认面板样式 */
.confirm-panel .panel-header {
  text-align: center;
  margin-bottom: 32px;
}

.confirm-panel .panel-header h3 {
  margin: 0 0 8px 0;
  font-size: 20px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.confirm-panel .panel-header p {
  margin: 0;
  font-size: 14px;
  color: var(--el-text-color-secondary);
}

/* 统计概览 */
.stats-overview {
  margin-bottom: 32px;
}

.stats-row {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
  gap: 16px;
}

.stat-card {
  background: var(--el-color-white);
  border: 1px solid var(--el-border-color-light);
  border-radius: 8px;
  padding: 16px;
  text-align: center;
  transition: all 0.3s ease;
}

.stat-card.success {
  border-color: var(--el-color-success-light-7);
  background: var(--el-color-success-light-9);
}

.stat-card.danger {
  border-color: var(--el-color-danger-light-7);
  background: var(--el-color-danger-light-9);
}

.stat-card.warning {
  border-color: var(--el-color-warning-light-7);
  background: var(--el-color-warning-light-9);
}

.stat-card.primary {
  border-color: var(--el-color-primary-light-7);
  background: var(--el-color-primary-light-9);
}

.stat-number {
  font-size: 24px;
  font-weight: 600;
  color: var(--el-text-color-primary);
  margin-bottom: 4px;
}

.stat-card.success .stat-number {
  color: var(--el-color-success);
}

.stat-card.danger .stat-number {
  color: var(--el-color-danger);
}

.stat-card.warning .stat-number {
  color: var(--el-color-warning);
}

.stat-card.primary .stat-number {
  color: var(--el-color-primary);
}

.stat-label {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}





/* 导入选项网格布局 */
.import-options-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 24px;
  padding: 16px 0;
  margin-bottom: 16px;
}

.option-group {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.option-title {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 14px;
  font-weight: 500;
  color: var(--el-text-color-primary);
}

.option-title .el-icon {
  font-size: 16px;
  color: var(--el-color-warning);
}

.option-radios {
  display: flex;
  flex-direction: row;
  gap: 16px;
  flex-wrap: wrap;
}

.option-radios .el-radio {
  margin-right: 0;
  margin-bottom: 0;
  font-size: 13px;
  white-space: nowrap;
}



/* 重复详情 */
.duplicate-details {
  margin-top: 16px;
}

.duplicate-list {
  max-height: 300px;
  overflow-y: auto;
}

.duplicate-item {
  padding: 12px 0;
  border-bottom: 1px solid #f0f0f0;
}

.duplicate-item:last-child {
  border-bottom: none;
}

.duplicate-header {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 8px;
}

.duplicate-row {
  font-weight: 500;
  color: #E6A23C;
}

.duplicate-content {
  font-size: 12px;
  color: #606266;
  line-height: 1.5;
}

.record-info, .existing-info {
  margin: 4px 0;
}

.status-cell {
  display: flex;
  align-items: center;
  gap: 4px;
}

.duplicate-reason {
  font-size: 10px;
  color: #E6A23C;
}

/* 响应式调整 */
@media (max-width: 768px) {
  .import-options-grid {
    grid-template-columns: 1fr;
    gap: 16px;
    padding: 0;
  }

  .option-title {
    font-size: 13px;
  }

  .option-radios {
    gap: 12px;
  }

  .option-radios .el-radio {
    font-size: 12px;
  }

  /* 移动端文件信息卡片调整 */
  .file-selection-panel .file-info-card {
    padding: 10px 12px;
    min-height: 56px;
  }

  .file-left {
    gap: 8px;
  }

  .file-icon-wrapper {
    width: 32px;
    height: 32px;
  }

  .file-type-icon {
    font-size: 18px;
  }

  .file-name {
    font-size: 13px;
  }

  .file-right {
    gap: 8px;
  }

  .file-size {
    font-size: 11px;
  }

  .file-format-badge {
    font-size: 10px;
    padding: 1px 4px;
  }

  .status-tag {
    font-size: 11px;
    padding: 3px 6px;
  }

  .delete-btn {
    padding: 4px !important;
  }

  .delete-btn .el-icon {
    font-size: 14px;
  }
}
</style>
