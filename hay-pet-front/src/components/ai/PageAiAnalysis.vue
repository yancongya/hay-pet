<template>
  <div class="page-ai-analysis">
    <!-- AI分析按钮 -->
    <el-button
      type="primary"
      size="small"
      @click="showAnalysisDialog = true"
      :disabled="!hasContent"
    >
      <el-icon><MagicStick /></el-icon>
      AI分析
    </el-button>

    <!-- AI分析对话框 -->
    <el-dialog
      v-model="showAnalysisDialog"
      :title="`${pageTitle} - AI分析`"
      width="800px"
      :close-on-click-modal="false"
    >
      <div class="analysis-dialog">
        <!-- 分析类型选择 -->
        <div class="analysis-type-section">
          <h4>选择分析类型</h4>
          <el-radio-group v-model="selectedAnalysisType" size="small">
            <el-radio-button
              v-for="type in availableAnalysisTypes"
              :key="type.key"
              :value="type.key"
            >
              {{ type.label }}
            </el-radio-button>
          </el-radio-group>
        </div>

        <!-- 自定义prompt -->
        <div class="custom-prompt-section">
          <h4>自定义分析要求（可选）</h4>
          <el-input
            v-model="customPrompt"
            type="textarea"
            :rows="3"
            placeholder="输入特定的分析要求，例如：重点关注健康风险、分析行为模式等..."
            size="small"
          />
        </div>

        <!-- 内容预览 -->
        <div class="content-preview-section">
          <h4>分析内容预览</h4>
          <div class="content-preview">
            {{ contentPreview }}
          </div>
        </div>

        <!-- 分析结果 -->
        <div v-if="analysisResult" class="analysis-result-section">
          <h4>分析结果</h4>
          <div class="analysis-result">
            <div class="result-content">
              {{ analysisResult }}
            </div>
            <div class="result-actions">
              <el-button size="small" @click="copyResult">
                <el-icon><DocumentCopy /></el-icon>
                复制结果
              </el-button>
              <el-button size="small" @click="exportResult">
                <el-icon><Download /></el-icon>
                导出结果
              </el-button>
            </div>
          </div>
        </div>
      </div>

      <template #footer>
        <div class="dialog-footer">
          <el-button @click="showAnalysisDialog = false">取消</el-button>
          <el-button
            type="primary"
            @click="performAnalysis"
            :loading="analyzing"
            :disabled="!hasContent"
          >
            <el-icon><MagicStick /></el-icon>
            开始分析
          </el-button>
        </div>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, watch } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { 
  MagicStick, DocumentCopy, Download 
} from '@element-plus/icons-vue';
import { simpleAIService } from '@/services/simpleAiService';
import { createPrompt, promptTemplates } from '@/utils/promptBuilder';

// Props
const props = defineProps({
  // 页面类型，用于确定分析类型
  pageType: {
    type: String,
    required: true,
    validator: (value) => ['health', 'behavior', 'nutrition', 'expense', 'timeline', 'general'].includes(value)
  },
  // 页面标题
  pageTitle: {
    type: String,
    default: 'AI分析'
  },
  // 要分析的内容
  content: {
    type: String,
    required: true
  },
  // 上下文信息（如宠物信息）
  context: {
    type: Object,
    default: () => ({})
  }
});

// 响应式数据
const showAnalysisDialog = ref(false);
const analyzing = ref(false);
const selectedAnalysisType = ref('analysis');
const customPrompt = ref('');
const analysisResult = ref('');

// 计算属性
const hasContent = computed(() => {
  return props.content && props.content.trim().length > 0;
});

const contentPreview = computed(() => {
  const content = props.content || '';
  return content.length > 200 ? content.substring(0, 200) + '...' : content;
});

const availableAnalysisTypes = computed(() => {
  const baseTypes = [
    { key: 'brief', label: '简要分析' },
    { key: 'detailed', label: '详细分析' },
    { key: 'analysis', label: '深度分析' }
  ];

  // 根据页面类型添加特定的分析类型
  const pageSpecificTypes = {
    health: [
      { key: 'health', label: '健康分析' }
    ],
    behavior: [
      { key: 'behavior', label: '行为分析' }
    ],
    nutrition: [
      { key: 'nutrition', label: '营养分析' }
    ]
  };

  const specificTypes = pageSpecificTypes[props.pageType] || [];
  return [...baseTypes, ...specificTypes];
});

// 方法
const performAnalysis = async () => {
  if (!hasContent.value) {
    ElMessage.warning('没有可分析的内容');
    return;
  }

  analyzing.value = true;
  analysisResult.value = '';

  try {
    let finalResult;

    if (customPrompt.value.trim()) {
      // 使用自定义prompt
      finalResult = await simpleAIService.analyzeWithCustomPrompt(
        props.content,
        customPrompt.value,
        {
          context: props.context,
          pageType: props.pageType
        }
      );
    } else {
      // 使用预设的分析类型
      finalResult = await simpleAIService.analyzeForPage(
        props.content,
        props.pageType,
        selectedAnalysisType.value,
        props.context
      );
    }

    analysisResult.value = finalResult;
    ElMessage.success('分析完成！');
  } catch (error) {
    console.error('AI分析失败:', error);
    ElMessage.error(`分析失败: ${error.message}`);
  } finally {
    analyzing.value = false;
  }
};

const copyResult = async () => {
  if (!analysisResult.value) return;

  try {
    await navigator.clipboard.writeText(analysisResult.value);
    ElMessage.success('分析结果已复制到剪贴板');
  } catch (error) {
    ElMessage.error('复制失败');
  }
};

const exportResult = () => {
  if (!analysisResult.value) return;

  const content = `${props.pageTitle} - AI分析结果\n\n` +
                 `分析时间: ${new Date().toLocaleString()}\n` +
                 `分析类型: ${selectedAnalysisType.value}\n\n` +
                 `分析结果:\n${analysisResult.value}`;

  const blob = new Blob([content], { type: 'text/plain;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = `${props.pageTitle}_AI分析_${new Date().toISOString().slice(0, 10)}.txt`;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(url);

  ElMessage.success('分析结果已导出');
};

// 监听对话框关闭，重置状态
watch(showAnalysisDialog, (newVal) => {
  if (!newVal) {
    analysisResult.value = '';
    customPrompt.value = '';
    selectedAnalysisType.value = 'analysis';
  }
});
</script>

<style scoped>
.page-ai-analysis {
  display: inline-block;
}

.analysis-dialog {
  padding: 0;
}

.analysis-type-section,
.custom-prompt-section,
.content-preview-section,
.analysis-result-section {
  margin-bottom: 24px;
}

.analysis-type-section h4,
.custom-prompt-section h4,
.content-preview-section h4,
.analysis-result-section h4 {
  margin: 0 0 12px 0;
  font-size: 14px;
  font-weight: 600;
  color: #303133;
}

.content-preview {
  background: #f8f9fa;
  padding: 12px;
  border-radius: 6px;
  font-size: 13px;
  color: #606266;
  line-height: 1.5;
  max-height: 120px;
  overflow-y: auto;
}

.analysis-result {
  border: 1px solid #e4e7ed;
  border-radius: 6px;
  overflow: hidden;
}

.result-content {
  padding: 16px;
  background: #fafafa;
  font-size: 14px;
  line-height: 1.6;
  white-space: pre-wrap;
  max-height: 300px;
  overflow-y: auto;
}

.result-actions {
  padding: 12px 16px;
  background: #fff;
  border-top: 1px solid #e4e7ed;
  display: flex;
  gap: 8px;
}

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 8px;
}
</style>
