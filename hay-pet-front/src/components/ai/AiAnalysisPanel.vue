<template>
  <div class="ai-analysis-panel">
    <!-- AI分析控制区 -->
    <el-card class="analysis-control-card" shadow="hover">
      <template #header>
        <div class="card-header">
          <div class="header-left">
            <el-icon class="ai-icon"><TrendCharts /></el-icon>
            <span class="card-title">AI智能分析</span>
          </div>
          <div class="header-right">
            <el-tag 
              :type="aiModeTagType" 
              size="small"
              class="mode-tag"
            >
              {{ aiModeText }}
            </el-tag>
          </div>
        </div>
      </template>

      <!-- AI服务状态 -->
      <div class="service-status">
        <div class="status-item">
          <el-icon :class="serviceStatusIcon"><CircleCheck /></el-icon>
          <span class="status-text">{{ serviceStatusText }}</span>
        </div>
        
        <!-- WebLLM加载进度 -->
        <div v-if="isWebLLMMode && loadingProgress > 0 && loadingProgress < 100" class="loading-progress">
          <el-progress
            :percentage="loadingProgress"
            :status="loadingProgress === 100 ? 'success' : ''"
            :stroke-width="6"
          />
        </div>
      </div>

      <!-- 分析控制按钮 -->
      <div class="analysis-controls">
        <el-button
          type="primary"
          size="default"
          @click="startAnalysis"
          :loading="analyzing"
          :disabled="!canAnalyze"
          class="analyze-btn"
        >
          <el-icon v-if="!analyzing"><DataAnalysis /></el-icon>
          {{ analyzing ? '分析中...' : '开始AI分析' }}
        </el-button>

        <el-dropdown @command="handleModeSwitch" class="mode-switch">
          <el-button size="default" type="text">
            <el-icon><Setting /></el-icon>
            切换模式
          </el-button>
          <template #dropdown>
            <el-dropdown-menu>
              <el-dropdown-item command="webllm" :disabled="!webllmAvailable">
                <el-icon><Lock /></el-icon>
                本地模式 (WebLLM)
              </el-dropdown-item>
              <el-dropdown-item command="cloud" :disabled="!cloudAvailable">
                <el-icon><CloudFilled /></el-icon>
                云端模式
              </el-dropdown-item>
            </el-dropdown-menu>
          </template>
        </el-dropdown>
      </div>
    </el-card>

    <!-- AI分析结果 -->
    <el-card 
      v-if="analysisResult" 
      class="analysis-result-card" 
      shadow="hover"
    >
      <template #header>
        <div class="result-header">
          <div class="header-left">
            <el-icon class="result-icon"><DocumentChecked /></el-icon>
            <span class="card-title">分析报告</span>
          </div>
          <div class="header-right">
            <el-tag :type="healthScoreType" size="small">
              健康评分: {{ analysisResult.health_score }}/100
            </el-tag>
            <el-button 
              type="text" 
              size="small" 
              @click="exportAnalysis"
              class="export-btn"
            >
              <el-icon><Download /></el-icon>
              导出
            </el-button>
          </div>
        </div>
      </template>

      <div class="analysis-content">
        <!-- 体重趋势 -->
        <div class="analysis-section trend-section">
          <h4 class="section-title">
            <el-icon><TrendCharts /></el-icon>
            体重趋势
          </h4>
          <div class="trend-display">
            <el-tag :type="trendTagType" size="large" class="trend-tag">
              {{ trendText }}
            </el-tag>
            <span class="trend-description">{{ getTrendDescription() }}</span>
          </div>
        </div>

        <!-- 关键洞察 -->
        <div class="analysis-section insights-section">
          <h4 class="section-title">
            <el-icon><View /></el-icon>
            关键洞察
          </h4>
          <ul class="insights-list">
            <li 
              v-for="(insight, index) in analysisResult.key_insights" 
              :key="index"
              class="insight-item"
            >
              <el-icon class="insight-icon"><InfoFilled /></el-icon>
              {{ insight }}
            </li>
          </ul>
        </div>

        <!-- 专业建议 -->
        <div class="analysis-section recommendations-section">
          <h4 class="section-title">
            <el-icon><Guide /></el-icon>
            专业建议
          </h4>
          <ul class="recommendations-list">
            <li 
              v-for="(recommendation, index) in analysisResult.recommendations" 
              :key="index"
              class="recommendation-item"
            >
              <el-icon class="recommendation-icon"><Check /></el-icon>
              {{ recommendation }}
            </li>
          </ul>
        </div>

        <!-- 风险因素 -->
        <div 
          v-if="analysisResult.risk_factors && analysisResult.risk_factors.length > 0" 
          class="analysis-section risks-section"
        >
          <h4 class="section-title">
            <el-icon><WarningFilled /></el-icon>
            风险因素
          </h4>
          <ul class="risks-list">
            <li 
              v-for="(risk, index) in analysisResult.risk_factors" 
              :key="index"
              class="risk-item"
            >
              <el-icon class="risk-icon"><Warning /></el-icon>
              {{ risk }}
            </li>
          </ul>
        </div>

        <!-- 理想体重范围 -->
        <div 
          v-if="analysisResult.ideal_weight_range" 
          class="analysis-section weight-range-section"
        >
          <h4 class="section-title">
            <el-icon><ScaleToOriginal /></el-icon>
            理想体重范围
          </h4>
          <div class="weight-range-display">
            <span class="weight-range">
              {{ formatWeight(analysisResult.ideal_weight_range.min) }} - 
              {{ formatWeight(analysisResult.ideal_weight_range.max) }}
            </span>
            <span class="current-status">
              当前状态: {{ getWeightStatus() }}
            </span>
          </div>
        </div>

        <!-- 品种特异性注意事项 -->
        <div 
          v-if="analysisResult.breed_specific_notes && analysisResult.breed_specific_notes.length > 0" 
          class="analysis-section breed-notes-section"
        >
          <h4 class="section-title">
            <el-icon><Star /></el-icon>
            品种特异性注意事项
          </h4>
          <ul class="breed-notes-list">
            <li 
              v-for="(note, index) in analysisResult.breed_specific_notes" 
              :key="index"
              class="breed-note-item"
            >
              <el-icon class="breed-note-icon"><Star /></el-icon>
              {{ note }}
            </li>
          </ul>
        </div>

        <!-- 下次检查建议 -->
        <div v-if="analysisResult.next_checkup" class="analysis-section checkup-section">
          <h4 class="section-title">
            <el-icon><Calendar /></el-icon>
            下次检查建议
          </h4>
          <div class="checkup-info">
            <el-tag type="info" size="default">
              {{ analysisResult.next_checkup }}
            </el-tag>
          </div>
        </div>
      </div>

      <!-- 分析元数据 -->
      <div class="analysis-metadata">
        <el-divider />
        <div class="metadata-info">
          <span class="metadata-item">
            <el-icon><Clock /></el-icon>
            分析时间: {{ formatAnalysisTime() }}
          </span>
          <span class="metadata-item">
            <el-icon><Cpu /></el-icon>
            AI引擎: {{ analysisResult.metadata?.provider || '未知' }}
          </span>
        </div>
      </div>
    </el-card>

    <!-- 错误提示 -->
    <el-alert
      v-if="errorMessage"
      :title="errorMessage"
      type="error"
      :closable="true"
      @close="errorMessage = ''"
      class="error-alert"
    />
  </div>
</template>

<script setup>
import { ref, computed, onMounted, watch, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { 
  TrendCharts, DataAnalysis, Setting, Lock, CloudFilled, 
  DocumentChecked, Download, View, InfoFilled, Guide, 
  Check, WarningFilled, Warning, ScaleToOriginal, Star, 
  Calendar, Clock, Cpu, CircleCheck 
} from '@element-plus/icons-vue';
import { aiAnalysisService } from '@/services/aiService';
import { globalSettings, formatWeight } from '@/utils/settings';

const props = defineProps({
  petInfo: {
    type: Object,
    required: true
  },
  weightRecords: {
    type: Array,
    required: true
  }
});

const emit = defineEmits(['analysis-complete', 'mode-changed']);

// 响应式状态
const analyzing = ref(false);
const analysisResult = ref(null);
const errorMessage = ref('');
const loadingProgress = ref(0);
const webllmAvailable = ref(false);
const cloudAvailable = ref(true); // 简化：假设云端服务总是可用

// 计算属性
const aiMode = computed(() => globalSettings.aiConfig?.mode || 'webllm');
const isWebLLMMode = computed(() => aiMode.value === 'webllm');

const aiModeText = computed(() => {
  return isWebLLMMode.value ? '本地模式' : '云端模式';
});

const aiModeTagType = computed(() => {
  return isWebLLMMode.value ? 'success' : 'primary';
});

const canAnalyze = computed(() => {
  return props.weightRecords.length > 0 && !analyzing.value;
});

const serviceStatusIcon = computed(() => {
  return 'status-icon success';
});

const serviceStatusText = computed(() => {
  if (isWebLLMMode.value) {
    if (loadingProgress.value > 0 && loadingProgress.value < 100) {
      return '模型加载中...';
    }
    return webllmAvailable.value ? 'WebLLM就绪' : 'WebLLM不可用';
  } else {
    return cloudAvailable.value ? '云端服务就绪' : '云端服务不可用';
  }
});

const healthScoreType = computed(() => {
  if (!analysisResult.value) return 'info';
  const score = analysisResult.value.health_score;
  if (score >= 80) return 'success';
  if (score >= 60) return 'warning';
  return 'danger';
});

const trendTagType = computed(() => {
  if (!analysisResult.value) return 'info';
  const trend = analysisResult.value.trend;
  switch (trend) {
    case 'stable': return 'success';
    case 'increasing': return 'warning';
    case 'decreasing': return 'danger';
    case 'fluctuating': return 'info';
    default: return 'info';
  }
});

const trendText = computed(() => {
  if (!analysisResult.value) return '';
  const trendMap = {
    'increasing': '上升趋势',
    'decreasing': '下降趋势', 
    'stable': '稳定',
    'fluctuating': '波动'
  };
  return trendMap[analysisResult.value.trend] || '未知';
});

// 简化的服务可用性检查
const checkServiceAvailability = async () => {
  try {
    if (isWebLLMMode.value) {
      webllmAvailable.value = await aiAnalysisService.isReady();
    }
    // 云端服务假设总是可用
  } catch (error) {
    console.error('检查服务可用性失败:', error);
    webllmAvailable.value = false;
  }
};

const startAnalysis = async () => {
  if (!canAnalyze.value) return;
  
  analyzing.value = true;
  errorMessage.value = '';
  
  try {
    const result = await aiAnalysisService.analyzeWeightData(
      props.petInfo,
      props.weightRecords,
      {
        analysisDepth: globalSettings.aiConfig?.preferences?.analysisDepth || 'comprehensive',
        includeBreedSpecific: globalSettings.aiConfig?.preferences?.includeBreedSpecific !== false
      }
    );
    
    // 解析AI返回的结果
    if (result.choices && result.choices[0]?.message?.content) {
      try {
        analysisResult.value = JSON.parse(result.choices[0].message.content);
        analysisResult.value.metadata = {
          provider: result.model || 'WebLLM',
          timestamp: new Date().toISOString()
        };
        
        ElMessage.success('AI分析完成！');
        emit('analysis-complete', analysisResult.value);
      } catch (parseError) {
        throw new Error('AI返回结果格式错误');
      }
    } else {
      throw new Error('AI返回结果为空');
    }
  } catch (error) {
    console.error('AI分析失败:', error);
    errorMessage.value = `分析失败: ${error.message}`;
    ElMessage.error(`AI分析失败: ${error.message}`);
  } finally {
    analyzing.value = false;
  }
};

const handleModeSwitch = async (mode) => {
  if (mode === aiMode.value) return;
  
  try {
    await ElMessageBox.confirm(
      `确定要切换到${mode === 'webllm' ? '本地模式' : '云端模式'}吗？`,
      '切换AI模式',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'info'
      }
    );
    
    globalSettings.aiConfig.mode = mode;
    emit('mode-changed', mode);
    ElMessage.success(`已切换到${mode === 'webllm' ? '本地模式' : '云端模式'}`);
    
    // 重新检查服务可用性
    await checkServiceAvailability();
  } catch (error) {
    // 用户取消
  }
};

const getTrendDescription = () => {
  if (!analysisResult.value) return '';
  
  const descriptions = {
    'increasing': '体重呈上升趋势，需要关注是否过度增长',
    'decreasing': '体重呈下降趋势，需要关注营养状况',
    'stable': '体重保持稳定，这是健康的表现',
    'fluctuating': '体重波动较大，建议规律饮食和运动'
  };
  
  return descriptions[analysisResult.value.trend] || '';
};

const getWeightStatus = () => {
  if (!analysisResult.value?.ideal_weight_range || !props.weightRecords.length) {
    return '无法评估';
  }
  
  const currentWeight = props.weightRecords[props.weightRecords.length - 1]?.weight;
  const { min, max } = analysisResult.value.ideal_weight_range;
  
  if (currentWeight < min) return '偏轻';
  if (currentWeight > max) return '偏重';
  return '正常';
};

const formatAnalysisTime = () => {
  if (!analysisResult.value?.metadata?.timestamp) return '未知';
  return new Date(analysisResult.value.metadata.timestamp).toLocaleString('zh-CN');
};

const exportAnalysis = () => {
  // 实现分析结果导出功能
  const exportData = {
    petInfo: props.petInfo,
    analysisResult: analysisResult.value,
    exportTime: new Date().toISOString()
  };
  
  const blob = new Blob([JSON.stringify(exportData, null, 2)], { 
    type: 'application/json' 
  });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `${props.petInfo.name}-AI分析报告-${new Date().toISOString().split('T')[0]}.json`;
  a.click();
  URL.revokeObjectURL(url);
  
  ElMessage.success('分析报告已导出');
};

// 生命周期
onMounted(() => {
  // 使用 nextTick 确保组件完全挂载后再执行异步操作
  nextTick(async () => {
    try {
      await checkServiceAvailability();
    } catch (error) {
      console.error('AI分析面板初始化失败:', error);
    }
  });
});

// 监听AI模式变化
watch(aiMode, async () => {
  await checkServiceAvailability();
});
</script>

<style scoped>
.ai-analysis-panel {
  display: flex;
  flex-direction: column;
  gap: 20px;
}

.analysis-control-card,
.analysis-result-card {
  border-radius: 12px;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.header-left {
  display: flex;
  align-items: center;
  gap: 8px;
}

.ai-icon,
.result-icon {
  font-size: 20px;
  color: var(--el-color-primary);
}

.card-title {
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.mode-tag {
  font-weight: 500;
}

.service-status {
  margin-bottom: 16px;
}

.status-item {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 12px;
}

.status-icon {
  font-size: 16px;
}

.status-icon.success {
  color: var(--el-color-success);
}

.status-text {
  font-size: 14px;
  color: var(--el-text-color-regular);
}

.loading-progress {
  margin-top: 8px;
}

.progress-text {
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.analysis-controls {
  display: flex;
  align-items: center;
  gap: 12px;
}

.analyze-btn {
  flex: 1;
  height: 40px;
  font-weight: 500;
}

.mode-switch {
  flex-shrink: 0;
}

.analysis-content {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

.analysis-section {
  padding: 16px;
  background: var(--el-fill-color-lighter);
  border-radius: 8px;
}

.section-title {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 0 0 12px 0;
  font-size: 14px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.trend-display {
  display: flex;
  align-items: center;
  gap: 12px;
}

.trend-tag {
  font-weight: 500;
}

.trend-description {
  font-size: 14px;
  color: var(--el-text-color-regular);
}

.insights-list,
.recommendations-list,
.risks-list,
.breed-notes-list {
  margin: 0;
  padding: 0;
  list-style: none;
}

.insight-item,
.recommendation-item,
.risk-item,
.breed-note-item {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  margin-bottom: 8px;
  font-size: 14px;
  line-height: 1.5;
}

.insight-icon {
  color: var(--el-color-info);
  margin-top: 2px;
  flex-shrink: 0;
}

.recommendation-icon {
  color: var(--el-color-success);
  margin-top: 2px;
  flex-shrink: 0;
}

.risk-icon {
  color: var(--el-color-warning);
  margin-top: 2px;
  flex-shrink: 0;
}

.breed-note-icon {
  color: var(--el-color-primary);
  margin-top: 2px;
  flex-shrink: 0;
}

.weight-range-display {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.weight-range {
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.current-status {
  font-size: 14px;
  color: var(--el-text-color-regular);
}

.checkup-info {
  display: flex;
  align-items: center;
}

.analysis-metadata {
  margin-top: 16px;
}

.metadata-info {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-size: 12px;
  color: var(--el-text-color-secondary);
}

.metadata-item {
  display: flex;
  align-items: center;
  gap: 4px;
}

.error-alert {
  margin-top: 16px;
}

.export-btn {
  padding: 4px 8px;
}

@media (max-width: 768px) {
  .analysis-controls {
    flex-direction: column;
    align-items: stretch;
  }
  
  .analyze-btn {
    flex: none;
  }
  
  .metadata-info {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }
}
</style>
