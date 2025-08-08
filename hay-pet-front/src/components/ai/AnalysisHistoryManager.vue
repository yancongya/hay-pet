<template>
  <div class="analysis-history-manager" :class="{ 'showing-report': selectedReport }">
    <!-- 历史记录列表视图 -->
    <div v-if="!selectedReport" class="history-list-view">
      <!-- 头部区域 -->
      <header class="panel-header">
        <div class="header-left">
          <div class="header-title">
            <el-icon class="title-icon"><Document /></el-icon>
            <h3>AI分析历史记录</h3>
            <span class="header-info">共 {{ filteredHistoryRecords.length }} 条记录</span>
          </div>
        </div>
        <div class="header-right">
          <!-- 筛选标签组 -->
          <div class="filter-group">
            <el-checkbox-group
              v-model="filterTypes"
              @change="handleFilterChange"
              class="filter-checkboxes"
            >
              <el-checkbox label="expense" class="filter-checkbox">
                💰 消费分析
              </el-checkbox>
              <el-checkbox label="weight" class="filter-checkbox">
                ⚖️ 体重分析
              </el-checkbox>
            </el-checkbox-group>
          </div>

          <el-button
            link
            size="small"
            @click="refreshHistory"
            :loading="loading"
            class="refresh-btn"
          >
            <el-icon><Refresh /></el-icon>
          </el-button>
          <el-button
            link
            size="small"
            type="danger"
            @click="clearAllHistory"
            :disabled="historyRecords.length === 0"
            class="clear-btn"
          >
            <el-icon><Delete /></el-icon>
          </el-button>
          <el-button text @click="$emit('close')" class="close-btn">
            <el-icon><Close /></el-icon>
          </el-button>
        </div>
      </header>

      <!-- 主内容区域 -->
      <main class="panel-main">
        <!-- 历史记录列表 -->
        <div v-if="loading" class="loading-state">
          <el-skeleton :rows="3" animated />
        </div>

        <div v-else-if="filteredHistoryRecords.length === 0" class="empty-state">
          <el-empty :description="historyRecords.length === 0 ? '暂无分析历史记录' : '暂无符合筛选条件的记录'">
            <el-button type="primary" @click="$emit('close')">
              去进行AI分析
            </el-button>
          </el-empty>
        </div>

        <div v-else class="history-list">
          <div
            v-for="record in filteredHistoryRecords"
            :key="record.id"
            class="history-item"
            @click="viewReport(record)"
          >
            <div class="item-header">
              <div class="pet-info">
                <el-icon><User /></el-icon>
                <span class="pet-name">{{ record.pet_name }}</span>
              </div>
              <div class="timestamp">
                {{ formatTime(record.report_date) }}
              </div>
            </div>

            <div class="item-content">
              <div class="metadata" v-if="record.analysis_metadata">
                <el-tag size="small" type="info">{{ record.analysis_metadata.provider || '未知' }}</el-tag>
                <el-tag size="small" type="success">{{ record.analysis_metadata.recordCount || 0 }}条记录</el-tag>
              </div>

              <div class="analysis-preview">
                <div class="preview-text">
                  {{ getAnalysisPreview(record) }}
                </div>
              </div>
            </div>

            <div class="item-actions" @click.stop>
              <el-button size="small" @click="viewReport(record)">
                <el-icon><View /></el-icon>
                查看详情
              </el-button>
              <el-button size="small" type="danger" @click="deleteRecord(record.id)">
                <el-icon><Delete /></el-icon>
                删除
              </el-button>
            </div>
          </div>
        </div>
      </main>
    </div>

    <!-- 报告详情视图 -->
    <ProfessionalAnalysisReport
      v-else
      :pet-info="selectedReportPetInfo"
      :analysis-text="selectedReport.analysis_content"
      :metadata="selectedReport.analysis_metadata || {}"
      :is-streaming="false"
      :saving-report="false"
      @close="backToList"
      @save="handleSave"
      @export="handleExport"
    />
  </div>
</template>

<script setup>
import { ref, onMounted, computed } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import {
  Document, Close, Refresh, Delete, User, View
} from '@element-plus/icons-vue';
import { supabase } from '@/utils/supabase';
import ProfessionalAnalysisReport from './ProfessionalAnalysisReport.vue';
import AnalysisReportService from '@/services/analysisReportService.js';

// Props和Emits
const props = defineProps({
  initialFilter: {
    type: String,
    default: 'all',
    validator: (value) => ['all', 'expense', 'weight'].includes(value)
  }
});

const emit = defineEmits(['close']);

// 响应式数据
const historyRecords = ref([]);
const selectedReport = ref(null);
const loading = ref(false);

// 筛选相关数据
const filterTypes = ref([]);

// 初始化筛选类型
const initializeFilters = () => {
  switch (props.initialFilter) {
    case 'expense':
      filterTypes.value = ['expense'];
      break;
    case 'weight':
      filterTypes.value = ['weight'];
      break;
    default:
      filterTypes.value = ['expense', 'weight'];
  }
};

// 计算属性
const selectedReportPetInfo = computed(() => {
  if (!selectedReport.value) return {};

  return {
    name: selectedReport.value.pet_name,
    species: selectedReport.value.analysis_metadata?.petSpecies || '未知',
    birth_date: selectedReport.value.analysis_metadata?.petBirthDate || null
  };
});

// 筛选后的历史记录
const filteredHistoryRecords = computed(() => {
  if (filterTypes.value.length === 0) return [];

  return historyRecords.value.filter(record => {
    const analysisType = record.analysis_metadata?.analysisType;

    // 如果没有analysisType字段，尝试通过其他方式判断
    if (!analysisType) {
      // 通过recordCount和其他字段推断类型
      // 消费分析通常有更多记录，体重分析记录较少
      const recordCount = record.analysis_metadata?.recordCount || 0;
      const hasExpenseKeywords = record.analysis_content?.includes('消费') ||
                                 record.analysis_content?.includes('花费') ||
                                 record.analysis_content?.includes('支出');
      const hasWeightKeywords = record.analysis_content?.includes('体重') ||
                                record.analysis_content?.includes('重量') ||
                                record.analysis_content?.includes('kg');

      // 如果有明确的关键词，优先使用关键词判断
      if (hasExpenseKeywords && !hasWeightKeywords) {
        return filterTypes.value.includes('expense');
      }
      if (hasWeightKeywords && !hasExpenseKeywords) {
        return filterTypes.value.includes('weight');
      }

      // 如果都没有明确关键词，暂时显示在所有筛选中
      return true;
    }

    return filterTypes.value.includes(analysisType);
  });
});

// 方法
// 处理筛选类型变化
const handleFilterChange = (value) => {
  // 确保至少选中一个类型
  if (value.length === 0) {
    // 如果用户试图取消所有选择，恢复到之前的状态
    return;
  }
  filterTypes.value = value;
};

const refreshHistory = async () => {
  loading.value = true;
  try {
    const { data, error } = await supabase
      .from('ai_analysis_reports')
      .select('*')
      .order('report_date', { ascending: false })
      .limit(50);

    if (error) throw error;

    const records = data || [];

    // 对S3存储的报告，获取内容预览
    for (const record of records) {
      if (record.storage_type === 'binfen_s3' && record.storage_path && !record.analysis_content) {
        try {
          const result = await AnalysisReportService.getReport(record.id);
          if (result.success && result.data.analysis_content) {
            // 只保存前200个字符作为预览，避免内存占用过大
            const content = result.data.analysis_content;
            record.preview_content = content.length > 200 ? content.substring(0, 200) : content;
          }
        } catch (previewError) {
          console.warn(`获取报告 ${record.id} 预览失败:`, previewError);
          // 预览失败不影响整体加载
        }
      }
    }

    historyRecords.value = records;
  } catch (error) {
    console.error('加载历史记录失败:', error);
    ElMessage.error('加载历史记录失败');
    historyRecords.value = [];
  } finally {
    loading.value = false;
  }
};

const clearAllHistory = async () => {
  try {
    await ElMessageBox.confirm(
      '确定要清空所有分析历史记录吗？此操作不可恢复。',
      '确认清空',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );
    
    const { error } = await supabase
      .from('ai_analysis_reports')
      .delete()
      .neq('id', '00000000-0000-0000-0000-000000000000'); // 删除所有记录
    
    if (error) throw error;
    
    historyRecords.value = [];
    ElMessage.success('历史记录已清空');
  } catch (error) {
    if (error.message) {
      console.error('清空历史记录失败:', error);
      ElMessage.error('清空历史记录失败');
    }
    // 用户取消不显示错误
  }
};

const viewReport = async (record) => {
  try {
    console.log('查看报告:', record.id, '存储类型:', record.storage_type);

    // 如果是S3存储的报告，需要从S3读取完整内容
    if (record.storage_type === 'binfen_s3' && record.storage_path && !record.analysis_content) {
      console.log('从S3读取报告内容...');

      const result = await AnalysisReportService.getReport(record.id);
      if (result.success && result.data.analysis_content) {
        selectedReport.value = result.data;
        console.log('S3报告内容读取成功');
      } else {
        console.error('S3报告内容读取失败:', result.error);
        ElMessage.error('读取报告内容失败');
        selectedReport.value = record; // 降级显示原始记录
      }
    } else {
      // 数据库存储的报告直接显示
      selectedReport.value = record;
    }
  } catch (error) {
    console.error('查看报告失败:', error);
    ElMessage.error('查看报告失败');
    selectedReport.value = record; // 降级显示原始记录
  }
};

const backToList = () => {
  selectedReport.value = null;
};

const deleteRecord = async (recordId) => {
  try {
    await ElMessageBox.confirm(
      '确定要删除这条分析记录吗？',
      '确认删除',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    const { error } = await supabase
      .from('ai_analysis_reports')
      .delete()
      .eq('id', recordId);
    
    if (error) throw error;
    
    // 从本地列表中移除
    historyRecords.value = historyRecords.value.filter(record => record.id !== recordId);
    
    ElMessage.success('记录已删除');
  } catch (error) {
    if (error.message) {
      console.error('删除记录失败:', error);
      ElMessage.error('删除记录失败');
    }
    // 用户取消不显示错误
  }
};

const formatTime = (timestamp) => {
  const date = new Date(timestamp);
  return date.toLocaleString('zh-CN');
};

const getAnalysisPreview = (record) => {
  // 优先使用预览内容（S3报告的预加载内容）
  const content = record.preview_content || record.analysis_content;

  if (content) {
    // 移除Markdown格式，获取纯文本预览
    const plainText = content
      .replace(/[#*`_~]/g, '') // 移除Markdown标记
      .replace(/\n+/g, ' ') // 将换行替换为空格
      .trim();

    return plainText.length > 150 ? plainText.substring(0, 150) + '...' : plainText;
  }

  // 如果是S3存储的报告但没有预览内容，显示特殊提示
  if (record.storage_type === 'binfen_s3' && record.storage_path) {
    return '📊 AI分析报告已生成，点击查看详细内容...';
  }

  return '暂无内容';
};

const handleSave = () => {
  // 历史记录中的报告不需要再次保存
  ElMessage.info('此报告已保存在历史记录中');
};

const handleExport = (exportData) => {
  // 导出功能由ProfessionalAnalysisReport组件处理
  // 这里可以添加额外的导出逻辑，比如记录导出日志等
  console.log('导出报告:', exportData);
};

// 生命周期
onMounted(() => {
  initializeFilters();
  refreshHistory();
});
</script>

<style scoped>
/* 面板容器 */
.analysis-history-manager {
  background: var(--el-bg-color);
  border-radius: 16px;
  box-shadow: 0 8px 32px rgba(0, 0, 0, 0.12);
  overflow: hidden;
  max-width: 1000px;
  width: 100%;
  height: 80vh;
  max-height: 80vh;
  display: flex;
  flex-direction: column;
}

/* 当显示报告时的样式调整 - 移除容器样式 */
.analysis-history-manager.showing-report {
  background: transparent;
  border-radius: 0;
  box-shadow: none;
  overflow: visible;
  height: auto;
  max-height: none;
  max-width: none;
  width: auto;
}

.history-list-view {
  height: 100%;
  display: flex;
  flex-direction: column;
}

/* 头部区域 */
.panel-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 20px 24px;
  border-bottom: 1px solid var(--el-border-color-light);
  background: var(--el-bg-color);
  flex-shrink: 0;
}

.header-left {
  display: flex;
  align-items: center;
  gap: 16px;
}

.header-title {
  display: flex;
  align-items: center;
  gap: 12px;
}

.title-icon {
  font-size: 20px;
  color: var(--el-color-primary);
}

.header-title h3 {
  margin: 0;
  font-size: 18px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.header-info {
  color: var(--el-text-color-regular);
  font-size: 14px;
}

.header-right {
  display: flex;
  align-items: center;
  gap: 16px;
  flex-wrap: wrap;
}

.filter-group {
  display: flex;
  align-items: center;
}

.filter-checkboxes {
  display: flex;
  gap: 16px;
}

.filter-checkbox {
  margin-right: 0 !important;
  font-size: 14px;
  white-space: nowrap;
}

.filter-checkbox :deep(.el-checkbox__label) {
  font-size: 14px;
  color: var(--el-text-color-regular);
  padding-left: 8px;
}

.filter-checkbox :deep(.el-checkbox__input.is-checked .el-checkbox__inner) {
  background-color: var(--el-color-primary);
  border-color: var(--el-color-primary);
}

/* 响应式设计 */
@media (max-width: 768px) {
  .header-right {
    flex-direction: column;
    align-items: flex-end;
    gap: 12px;
  }

  .filter-group {
    order: -1;
    width: 100%;
  }

  .filter-checkboxes {
    justify-content: center;
    gap: 12px;
  }

  .filter-checkbox {
    font-size: 13px;
  }
}

.refresh-btn,
.clear-btn,
.close-btn {
  color: var(--el-text-color-regular);
  transition: color 0.3s ease;
}

.refresh-btn:hover {
  color: var(--el-color-primary);
}

.clear-btn:hover {
  color: var(--el-color-danger);
}

.close-btn:hover {
  color: var(--el-color-danger);
}

/* 主内容区域 */
.panel-main {
  flex: 1;
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

/* 加载和空状态 */
.loading-state {
  padding: 24px;
}

.empty-state {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 40px;
}

/* 历史记录列表 */
.history-list {
  flex: 1;
  overflow-y: auto;
  padding: 16px 24px;
}

.history-item {
  background: var(--el-bg-color);
  border: 1px solid var(--el-border-color-light);
  border-radius: 12px;
  padding: 16px;
  margin-bottom: 12px;
  cursor: pointer;
  transition: all 0.3s ease;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.04);
}

.history-item:hover {
  border-color: var(--el-color-primary);
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.15);
  transform: translateY(-1px);
}

/* 历史记录项样式 */
.item-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 12px;
}

.pet-info {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--el-color-primary);
}

.pet-name {
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.timestamp {
  color: var(--el-text-color-placeholder);
  font-size: 12px;
}

.item-content {
  margin-bottom: 12px;
}

.metadata {
  display: flex;
  gap: 8px;
  margin-bottom: 8px;
}

.analysis-preview {
  color: var(--el-text-color-regular);
  font-size: 14px;
  line-height: 1.5;
}

.preview-text {
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
  text-overflow: ellipsis;
}

.item-actions {
  display: flex;
  gap: 8px;
  justify-content: flex-end;
}



/* 响应式设计 */
@media (max-width: 768px) {
  .panel-header {
    padding: 16px 20px;
  }

  .header-left {
    gap: 12px;
  }

  .header-title h3 {
    font-size: 16px;
  }

  .header-info {
    font-size: 12px;
  }

  .history-list {
    padding: 12px 16px;
  }

  .history-item {
    padding: 12px;
  }

  .item-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .timestamp {
    align-self: flex-end;
  }
}
</style>
