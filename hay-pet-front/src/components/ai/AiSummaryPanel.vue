<template>
  <div class="ai-summary-panel">
    <!-- 配置区域 -->
    <div v-if="!isConfigured" class="config-section">
      <el-alert
        title="AI总结功能需要配置"
        type="info"
        :closable="false"
        show-icon
      >
        <template #default>
          <p>请先在设置中配置AI服务提供商和API Key</p>
          <el-button type="primary" size="small" @click="$router.push('/settings')">
            前往设置
          </el-button>
        </template>
      </el-alert>
    </div>

    <!-- 总结界面 -->
    <div v-else class="summary-section">
      <!-- 输入区域 -->
      <div class="input-section">
        <el-input
          v-model="inputText"
          type="textarea"
          :rows="6"
          placeholder="输入要总结的文本..."
          :disabled="loading"
          maxlength="5000"
          show-word-limit
        />
        
        <!-- 操作按钮 -->
        <div class="actions">
          <el-select
            v-model="selectedTemplate"
            placeholder="选择总结模式"
            style="width: 150px"
            size="small"
          >
            <el-option label="标准总结" value="default" />
            <el-option label="简要总结" value="brief" />
            <el-option label="详细总结" value="detailed" />
            <el-option label="要点总结" value="bullet" />
            <el-option label="分析总结" value="analysis" />
          </el-select>
          
          <el-button 
            type="primary" 
            @click="startSummary"
            :loading="loading"
            :disabled="!inputText.trim()"
          >
            <el-icon><MagicStick /></el-icon>
            {{ loading ? '总结中...' : '开始总结' }}
          </el-button>
          
          <el-button @click="clearAll" :disabled="loading">
            清空
          </el-button>
        </div>
      </div>

      <!-- 结果区域 -->
      <div v-if="summaryResult" class="result-section">
        <div class="result-header">
          <h4>总结结果</h4>
          <div class="result-actions">
            <el-button size="small" @click="copySummary">
              <el-icon><CopyDocument /></el-icon>
              复制
            </el-button>
            <el-button size="small" @click="exportSummary">
              <el-icon><Download /></el-icon>
              导出
            </el-button>
          </div>
        </div>
        
        <div class="result-content">
          <p>{{ summaryResult }}</p>
        </div>
        
        <!-- 元数据 -->
        <div class="result-meta">
          <el-tag size="small" type="info">
            {{ providerInfo.service }} - {{ providerInfo.provider }}
          </el-tag>
          <span class="timestamp">{{ formatTime(summaryTime) }}</span>
        </div>
      </div>

      <!-- 历史记录 -->
      <div v-if="summaryHistory.length > 0" class="history-section">
        <div class="history-header">
          <h4>历史记录</h4>
          <el-button size="small" @click="clearHistory">
            清空历史
          </el-button>
        </div>
        
        <div class="history-list">
          <div 
            v-for="(item, index) in summaryHistory" 
            :key="index"
            class="history-item"
            @click="loadHistoryItem(item)"
          >
            <div class="history-content">
              <p class="history-input">{{ item.input.substring(0, 100) }}...</p>
              <p class="history-output">{{ item.output.substring(0, 150) }}...</p>
            </div>
            <div class="history-meta">
              <el-tag size="small">{{ item.template }}</el-tag>
              <span class="history-time">{{ formatTime(item.timestamp) }}</span>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 状态信息 -->
    <div v-if="isConfigured" class="status-section">
      <el-descriptions :column="2" size="small" border>
        <el-descriptions-item label="当前提供商">
          {{ providerInfo.provider }}
        </el-descriptions-item>
        <el-descriptions-item label="服务类型">
          {{ providerInfo.service }}
        </el-descriptions-item>
      </el-descriptions>
      
      <el-button size="small" @click="testConfig" :loading="testing">
        测试配置
      </el-button>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { MagicStick, CopyDocument, Download } from '@element-plus/icons-vue';
import { simpleAIService } from '@/services/simpleAiService';
import { globalSettings } from '@/utils/settings';
import dayjs from 'dayjs';

// 响应式数据
const inputText = ref('');
const summaryResult = ref('');
const summaryTime = ref(null);
const selectedTemplate = ref('default');
const loading = ref(false);
const testing = ref(false);
const summaryHistory = ref([]);

// 计算属性
const isConfigured = computed(() => {
  const cloudConfig = globalSettings.aiConfig.cloud;
  const provider = cloudConfig.provider;
  const config = cloudConfig[provider];
  return config && config.apiKey && config.apiKey.trim();
});

const providerInfo = computed(() => {
  return simpleAIService.getCurrentProviderInfo();
});

// 方法
const startSummary = async () => {
  if (!inputText.value.trim()) {
    ElMessage.warning('请输入要总结的文本');
    return;
  }

  loading.value = true;
  
  try {
    // 获取模板
    const template = getTemplatePrompt(selectedTemplate.value);
    
    // 执行总结
    const result = await simpleAIService.summarize(inputText.value, {
      template: template
    });
    
    summaryResult.value = result;
    summaryTime.value = new Date();
    
    // 保存到历史记录
    addToHistory({
      input: inputText.value,
      output: result,
      template: selectedTemplate.value,
      timestamp: summaryTime.value
    });
    
    ElMessage.success('总结完成！');
  } catch (error) {
    console.error('总结失败:', error);
    ElMessage.error(error.message);
  } finally {
    loading.value = false;
  }
};

const getTemplatePrompt = (templateKey) => {
  const cloudConfig = globalSettings.aiConfig.cloud;
  const templates = cloudConfig.promptTemplates || {};

  switch (templateKey) {
    case 'brief':
      return templates.brief || '请用简洁的Markdown格式总结核心要点，突出最重要的信息：\n\n{text}';
    case 'detailed':
      return templates.detailed || '请提供详细的Markdown格式分析报告，包含表格、背景信息、关键发现、具体建议和注意事项：\n\n{text}';
    case 'bullet':
      return templates.bullet || '请用Markdown格式的清晰要点列表总结，每个要点简洁明了且具有实用价值：\n\n{text}';
    case 'analysis':
      return templates.analysis || '请进行深入的专业分析，使用Markdown格式输出，包含趋势分析、见解和预测性建议：\n\n{text}';
    default:
      return cloudConfig.summaryPrompt || '请对以下内容进行专业分析和总结，使用Markdown格式输出，重点突出关键信息和实用建议：\n\n{text}';
  }
};

const clearAll = () => {
  inputText.value = '';
  summaryResult.value = '';
  summaryTime.value = null;
};

const copySummary = async () => {
  try {
    await navigator.clipboard.writeText(summaryResult.value);
    ElMessage.success('已复制到剪贴板');
  } catch (error) {
    ElMessage.error('复制失败');
  }
};

const exportSummary = () => {
  const content = `原文：\n${inputText.value}\n\n总结：\n${summaryResult.value}\n\n时间：${formatTime(summaryTime.value)}`;
  const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `AI总结_${dayjs().format('YYYY-MM-DD_HH-mm-ss')}.txt`;
  a.click();
  URL.revokeObjectURL(url);
};

const addToHistory = (item) => {
  summaryHistory.value.unshift(item);
  // 限制历史记录数量
  if (summaryHistory.value.length > 10) {
    summaryHistory.value = summaryHistory.value.slice(0, 10);
  }
  // 保存到本地存储
  localStorage.setItem('ai-summary-history', JSON.stringify(summaryHistory.value));
};

const loadHistoryItem = (item) => {
  inputText.value = item.input;
  summaryResult.value = item.output;
  summaryTime.value = item.timestamp;
  selectedTemplate.value = item.template;
};

const clearHistory = async () => {
  try {
    await ElMessageBox.confirm('确定要清空历史记录吗？', '确认', {
      type: 'warning'
    });
    summaryHistory.value = [];
    localStorage.removeItem('ai-summary-history');
    ElMessage.success('历史记录已清空');
  } catch {
    // 用户取消
  }
};

const testConfig = async () => {
  testing.value = true;

  try {
    const result = await simpleAIService.testCurrentConfig();

    if (result.success) {
      ElMessage.success('配置测试成功！');
    } else {
      ElMessage.error(`配置测试失败: ${result.error}`);
    }
  } catch (error) {
    ElMessage.error(`测试失败: ${error.message}`);
  } finally {
    testing.value = false;
  }
};

const formatTime = (time) => {
  return dayjs(time).format('YYYY-MM-DD HH:mm:ss');
};

// 生命周期
onMounted(() => {
  // 加载历史记录
  const saved = localStorage.getItem('ai-summary-history');
  if (saved) {
    try {
      summaryHistory.value = JSON.parse(saved);
    } catch (error) {
      console.error('加载历史记录失败:', error);
    }
  }
});
</script>

<style scoped>
.ai-summary-panel {
  padding: 20px;
}

.config-section {
  margin-bottom: 20px;
}

.input-section {
  margin-bottom: 20px;
}

.actions {
  display: flex;
  gap: 12px;
  margin-top: 12px;
  align-items: center;
}

.result-section {
  margin-bottom: 20px;
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  padding: 16px;
}

.result-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 12px;
}

.result-header h4 {
  margin: 0;
  color: #303133;
}

.result-actions {
  display: flex;
  gap: 8px;
}

.result-content {
  background: #f8f9fa;
  padding: 16px;
  border-radius: 6px;
  margin-bottom: 12px;
}

.result-content p {
  margin: 0;
  line-height: 1.6;
  white-space: pre-wrap;
}

.result-meta {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-size: 12px;
  color: #909399;
}

.history-section {
  margin-bottom: 20px;
}

.history-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 12px;
}

.history-header h4 {
  margin: 0;
  color: #303133;
}

.history-list {
  max-height: 300px;
  overflow-y: auto;
}

.history-item {
  border: 1px solid #e4e7ed;
  border-radius: 6px;
  padding: 12px;
  margin-bottom: 8px;
  cursor: pointer;
  transition: all 0.2s;
}

.history-item:hover {
  border-color: #409eff;
  background: #f0f9ff;
}

.history-content p {
  margin: 0 0 8px 0;
  font-size: 14px;
}

.history-input {
  color: #606266;
}

.history-output {
  color: #303133;
  font-weight: 500;
}

.history-meta {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-size: 12px;
}

.history-time {
  color: #909399;
}

.status-section {
  border-top: 1px solid #e4e7ed;
  padding-top: 16px;
  display: flex;
  justify-content: space-between;
  align-items: flex-end;
}
</style>
