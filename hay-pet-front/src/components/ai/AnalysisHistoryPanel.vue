<template>
  <div class="analysis-history-panel">
    <!-- 标题栏 -->
    <div class="panel-header">
      <h3 class="panel-title">
        <el-icon><Document /></el-icon>
        AI分析历史记录
      </h3>
      <el-button text @click="$emit('close')" class="close-btn">
        <el-icon><Close /></el-icon>
      </el-button>
    </div>

    <!-- 内容区域 -->
    <div class="panel-content">
      <!-- 操作栏 -->
      <div class="action-bar">
        <div class="info-text">
          <span>共 {{ historyRecords.length }} 条记录</span>
        </div>
        <div class="action-buttons">
          <el-button size="small" @click="refreshHistory">
            <el-icon><Refresh /></el-icon>
            刷新
          </el-button>
          <el-button size="small" type="danger" @click="clearHistory" :disabled="historyRecords.length === 0">
            <el-icon><Delete /></el-icon>
            清空历史
          </el-button>
        </div>
      </div>

      <!-- 历史记录列表 -->
      <div v-if="historyRecords.length === 0" class="empty-state">
        <el-empty description="暂无分析历史记录">
          <el-button type="primary" @click="$emit('close')">
            去进行AI分析
          </el-button>
        </el-empty>
      </div>

      <div v-else class="history-list">
        <div
          v-for="record in historyRecords"
          :key="record.id"
          class="history-item"
        >
          <div class="item-header">
            <div class="pet-info">
              <el-icon><User /></el-icon>
              <span class="pet-name">{{ record.petName }}</span>
            </div>
            <div class="timestamp">
              {{ formatTime(record.timestamp) }}
            </div>
          </div>

          <div class="item-content">
            <div class="metadata">
              <el-tag size="small" type="info">{{ record.metadata.provider }}</el-tag>
              <el-tag size="small" type="success">{{ record.metadata.recordCount }}条记录</el-tag>
            </div>
            
            <div class="analysis-preview">
              <div class="preview-text">
                {{ getAnalysisPreview(record.analysisResult) }}
              </div>
            </div>
          </div>

          <div class="item-actions">
            <el-button size="small" @click="viewAnalysis(record)">
              <el-icon><View /></el-icon>
              查看详情
            </el-button>
            <el-button size="small" @click="exportRecord(record)">
              <el-icon><Download /></el-icon>
              导出
            </el-button>
            <el-button size="small" type="danger" @click="deleteRecord(record.id)">
              <el-icon><Delete /></el-icon>
              删除
            </el-button>
          </div>
        </div>
      </div>
    </div>

    <!-- 分析详情对话框 -->
    <el-dialog
      v-model="showDetailDialog"
      title="分析详情"
      width="700px"
      :close-on-click-modal="false"
    >
      <div v-if="selectedRecord" class="detail-content">
        <div class="detail-header">
          <h4>{{ selectedRecord.petName }} - AI分析报告</h4>
          <p class="detail-time">{{ formatTime(selectedRecord.timestamp) }}</p>
        </div>
        
        <div class="detail-body">
          <pre class="analysis-content">{{ selectedRecord.analysisResult.rawContent || selectedRecord.analysisResult }}</pre>
        </div>
      </div>

      <template #footer>
        <div class="dialog-footer">
          <el-button @click="showDetailDialog = false">关闭</el-button>
          <el-button type="primary" @click="exportRecord(selectedRecord)">
            <el-icon><Download /></el-icon>
            导出此记录
          </el-button>
        </div>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, onMounted } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import {
  Document, Close, Refresh, Delete, User, View, Download
} from '@element-plus/icons-vue';

// Props和Emits
const emit = defineEmits(['close']);

// 响应式数据
const historyRecords = ref([]);
const showDetailDialog = ref(false);
const selectedRecord = ref(null);

// 方法
const refreshHistory = () => {
  try {
    const stored = localStorage.getItem('ai-analysis-history');
    historyRecords.value = stored ? JSON.parse(stored) : [];
  } catch (error) {
    console.error('加载历史记录失败:', error);
    ElMessage.error('加载历史记录失败');
    historyRecords.value = [];
  }
};

const clearHistory = async () => {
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
    
    localStorage.removeItem('ai-analysis-history');
    historyRecords.value = [];
    ElMessage.success('历史记录已清空');
  } catch {
    // 用户取消
  }
};

const viewAnalysis = (record) => {
  selectedRecord.value = record;
  showDetailDialog.value = true;
};

const exportRecord = (record) => {
  const exportData = {
    petName: record.petName,
    analysisResult: record.analysisResult,
    timestamp: record.timestamp,
    metadata: record.metadata
  };

  const blob = new Blob([JSON.stringify(exportData, null, 2)], {
    type: 'application/json'
  });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `${record.petName}-AI分析报告-${formatTime(record.timestamp, 'file')}.json`;
  a.click();
  URL.revokeObjectURL(url);

  ElMessage.success('分析记录已导出');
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

    const updatedRecords = historyRecords.value.filter(record => record.id !== recordId);
    localStorage.setItem('ai-analysis-history', JSON.stringify(updatedRecords));
    historyRecords.value = updatedRecords;
    
    ElMessage.success('记录已删除');
  } catch {
    // 用户取消
  }
};

const formatTime = (timestamp, format = 'display') => {
  const date = new Date(timestamp);
  if (format === 'file') {
    return date.toISOString().slice(0, 19).replace(/:/g, '-');
  }
  return date.toLocaleString('zh-CN');
};

const getAnalysisPreview = (analysisResult) => {
  const content = analysisResult.rawContent || analysisResult;
  if (typeof content === 'string') {
    return content.length > 100 ? content.substring(0, 100) + '...' : content;
  }
  return JSON.stringify(content).substring(0, 100) + '...';
};

// 生命周期
onMounted(() => {
  refreshHistory();
});
</script>

<style scoped>
.analysis-history-panel {
  background: var(--el-bg-color);
  border-radius: 12px;
  box-shadow: 0 10px 40px rgba(0, 0, 0, 0.15);
  width: 100%;
  max-width: 900px;
  max-height: 90vh;
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

.panel-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 24px;
  border-bottom: 1px solid var(--el-border-color-lighter);
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
}

.panel-title {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 0;
  font-size: 18px;
  font-weight: 600;
}

.close-btn {
  color: white;
}

.panel-content {
  flex: 1;
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

.action-bar {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px 24px;
  border-bottom: 1px solid #f0f0f0;
  background: #fafafa;
}

.info-text {
  color: #666;
  font-size: 14px;
}

.action-buttons {
  display: flex;
  gap: 8px;
}

.empty-state {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 40px;
}

.history-list {
  flex: 1;
  overflow-y: auto;
  padding: 16px 24px;
}

.history-item {
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  padding: 16px;
  margin-bottom: 12px;
  transition: all 0.3s ease;
}

.history-item:hover {
  border-color: #409eff;
  box-shadow: 0 2px 8px rgba(64, 158, 255, 0.1);
}

.item-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 12px;
}

.pet-info {
  display: flex;
  align-items: center;
  gap: 6px;
  font-weight: 600;
  color: #303133;
}

.timestamp {
  color: #909399;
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
  background: #f8f9fa;
  padding: 12px;
  border-radius: 6px;
  border-left: 3px solid #409eff;
}

.preview-text {
  color: #606266;
  font-size: 14px;
  line-height: 1.5;
}

.item-actions {
  display: flex;
  gap: 8px;
  justify-content: flex-end;
}

.detail-content {
  max-height: 60vh;
  overflow-y: auto;
}

.detail-header h4 {
  margin: 0 0 8px 0;
  color: #303133;
}

.detail-time {
  margin: 0 0 16px 0;
  color: #909399;
  font-size: 14px;
}

.analysis-content {
  background: #f8f9fa;
  padding: 16px;
  border-radius: 6px;
  white-space: pre-wrap;
  word-wrap: break-word;
  font-family: 'Courier New', monospace;
  font-size: 14px;
  line-height: 1.5;
  color: #303133;
  border: 1px solid #e4e7ed;
}

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
}
</style>
