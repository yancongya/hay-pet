<template>
  <div class="professional-report">
    <!-- 报告头部 -->
    <header class="report-header">
      <div class="report-title">
        <h1>
          <el-icon><DataAnalysis /></el-icon>
          AI智能健康分析报告
        </h1>
        <div class="report-subtitle">宠物体重健康评估与建议</div>
      </div>
      <div class="report-meta">
        <div class="meta-item">
          <el-icon><Calendar /></el-icon>
          <span>报告日期：{{ formatDate(reportDate) }}</span>
        </div>
        <div class="meta-item" v-if="metadata?.provider">
          <el-icon><Platform /></el-icon>
          <span>AI引擎：{{ metadata.provider }}</span>
        </div>
      </div>
    </header>

    <!-- 宠物信息卡片 -->
    <div class="pet-info-card">
      <div class="card-header">
        <el-icon><User /></el-icon>
        <span>宠物档案</span>
      </div>
      <div class="pet-details">
        <div class="detail-row-inline">
          <div class="detail-item">
            <span class="label">姓名：</span>
            <span class="value">{{ petInfo?.name || '未知' }}</span>
          </div>
          <div class="detail-item">
            <span class="label">品种：</span>
            <span class="value">{{ petInfo?.species || '未知' }}</span>
          </div>
          <div class="detail-item">
            <span class="label">年龄：</span>
            <span class="value">{{ petInfo?.birth_date ? calculateAge(petInfo.birth_date) : '未知' }}</span>
          </div>
        </div>
      </div>
    </div>

    <!-- 分析内容 -->
    <section class="analysis-content">
      <header class="content-header">
        <el-icon><Document /></el-icon>
        <span>分析报告</span>
        <span v-if="isStreaming" class="streaming-indicator">
          <el-icon class="is-loading"><Loading /></el-icon>
          正在生成...
        </span>
      </header>

      <!-- 加载状态 - 只在真正没有任何内容且正在分析时显示 -->
      <div v-if="!analysisText && isStreaming && !hasStartedStreaming" class="loading-placeholder">
        <div class="loading-text">
          <el-icon class="is-loading"><Loading /></el-icon>
          AI正在分析宠物健康数据，请稍候...
        </div>
      </div>

      <!-- 流式文本显示 - 一旦有内容就立即显示 -->
      <StreamingText
        v-else
        :initial-text="analysisText"
        :show-controls="!isStreaming"
        :typing-speed="0"
        ref="streamingTextRef"
        class="report-content"
      />
    </section>

    <!-- 报告章节（如果AI返回结构化数据） -->
    <div v-if="structuredReport" class="structured-sections">
      <!-- 健康评估 -->
      <section v-if="structuredReport.healthAssessment" class="report-section">
        <header class="section-header">
          <el-icon><TrendCharts /></el-icon>
          <span>健康评估</span>
        </header>
        <div class="assessment-score" v-if="structuredReport.healthScore">
          <div class="score-circle" :class="getScoreClass(structuredReport.healthScore)">
            <span class="score-number">{{ structuredReport.healthScore }}</span>
            <span class="score-label">分</span>
          </div>
          <div class="score-description">
            {{ getScoreDescription(structuredReport.healthScore) }}
          </div>
        </div>
        <p class="section-text">{{ structuredReport.healthAssessment }}</p>
      </section>

      <!-- 体重趋势 -->
      <section v-if="structuredReport.weightTrend" class="report-section">
        <header class="section-header">
          <el-icon><ScaleToOriginal /></el-icon>
          <span>体重趋势</span>
        </header>
        <p class="section-text">{{ structuredReport.weightTrend }}</p>
      </section>

      <!-- 营养建议 -->
      <section v-if="structuredReport.nutritionAdvice" class="report-section">
        <header class="section-header">
          <el-icon><Apple /></el-icon>
          <span>营养建议</span>
        </header>
        <p class="section-text">{{ structuredReport.nutritionAdvice }}</p>
      </section>

      <!-- 运动建议 -->
      <section v-if="structuredReport.exerciseAdvice" class="report-section">
        <header class="section-header">
          <el-icon><Trophy /></el-icon>
          <span>运动建议</span>
        </header>
        <p class="section-text">{{ structuredReport.exerciseAdvice }}</p>
      </section>

      <!-- 注意事项 -->
      <section v-if="structuredReport.precautions" class="report-section">
        <header class="section-header">
          <el-icon><Warning /></el-icon>
          <span>注意事项</span>
        </header>
        <p class="section-text">{{ structuredReport.precautions }}</p>
      </section>
    </div>

    <!-- 报告底部 -->
    <footer class="report-footer">
      <div class="footer-note">
        <div class="note-header">
          <div class="note-title">
            <el-icon><InfoFilled /></el-icon>
            <span>本报告由AI智能分析生成，仅供参考。如有健康问题，请咨询专业兽医。</span>
          </div>
          <div class="note-time">
            <span>生成时间：{{ formatDateTime(reportDate) }}</span>
          </div>
        </div>
      </div>
      <div class="footer-meta">
        <div class="meta-row">
          <span>报告ID：{{ reportId }}</span>
        </div>
        <div class="meta-row" v-if="metadata">
          <span v-if="metadata.model">使用模型：{{ metadata.model }}</span>
          <span v-if="metadata.tokenUsage">消耗Token：{{ metadata.tokenUsage }}</span>
          <span v-if="metadata.duration">耗时：{{ metadata.duration }}ms</span>
        </div>
      </div>

      <!-- 操作按钮 -->
      <div class="footer-actions">
        <el-button @click="$emit('close')">关闭</el-button>
        <el-button type="success" @click="$emit('save')" :loading="savingReport">
          <el-icon><DocumentAdd /></el-icon>
          保存报告
        </el-button>
        <el-button type="primary" @click="$emit('export')">
          <el-icon><Download /></el-icon>
          导出报告
        </el-button>
      </div>
    </footer>
  </div>
</template>

<script setup>
import { ref, computed, watch } from 'vue';
import {
  DataAnalysis, Calendar, Platform, User, Document, Loading,
  TrendCharts, ScaleToOriginal, Warning, InfoFilled, Apple, Trophy,
  DocumentAdd, Download
} from '@element-plus/icons-vue';
import StreamingText from '@/components/common/StreamingText.vue';

// Props
const props = defineProps({
  petInfo: {
    type: Object,
    default: () => ({})
  },
  analysisText: {
    type: String,
    default: ''
  },
  metadata: {
    type: Object,
    default: () => ({})
  },
  isStreaming: {
    type: Boolean,
    default: false
  },
  typingSpeed: {
    type: Number,
    default: 0
  },
  latestWeight: {
    type: [String, Number],
    default: null
  },
  structuredReport: {
    type: Object,
    default: null
  },
  savingReport: {
    type: Boolean,
    default: false
  }
});

// Emits
const emit = defineEmits(['close', 'save', 'export']);

// Refs
const streamingTextRef = ref(null);

// 跟踪是否已经开始接收流式内容
const hasStartedStreaming = ref(false);

// 计算属性
const reportDate = computed(() => new Date());
const reportId = computed(() => `RPT-${Date.now().toString(36).toUpperCase()}`);

// 方法
const formatDate = (date) => {
  return new Date(date).toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'long',
    day: 'numeric'
  });
};

const formatDateTime = (date) => {
  return new Date(date).toLocaleString('zh-CN');
};

// 监听分析文本变化，一旦有内容就标记为已开始流式传输
watch(() => props.analysisText, (newText) => {
  if (newText && newText.trim().length > 0) {
    hasStartedStreaming.value = true;
  }
}, { immediate: true });

// 监听流式状态变化，重置时清除标记
watch(() => props.isStreaming, (newStreaming) => {
  if (!newStreaming) {
    // 分析完成时保持标记，避免闪烁
  } else {
    // 开始新的分析时重置标记
    if (!props.analysisText) {
      hasStartedStreaming.value = false;
    }
  }
});

const calculateAge = (birthDate) => {
  const birth = new Date(birthDate);
  const now = new Date();
  const diffTime = Math.abs(now - birth);
  const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));
  
  if (diffDays < 30) {
    return `${diffDays}天`;
  } else if (diffDays < 365) {
    const months = Math.floor(diffDays / 30);
    return `${months}个月`;
  } else {
    const years = Math.floor(diffDays / 365);
    const months = Math.floor((diffDays % 365) / 30);
    return months > 0 ? `${years}岁${months}个月` : `${years}岁`;
  }
};

const getScoreClass = (score) => {
  if (score >= 90) return 'excellent';
  if (score >= 80) return 'good';
  if (score >= 70) return 'fair';
  return 'poor';
};

const getScoreDescription = (score) => {
  if (score >= 90) return '优秀';
  if (score >= 80) return '良好';
  if (score >= 70) return '一般';
  return '需要关注';
};

// 暴露方法
defineExpose({
  getStreamingText: () => streamingTextRef.value,
  getReportContent: () => props.analysisText
});
</script>

<style scoped>
.professional-report {
  max-width: 800px;
  margin: 0 auto;
  background: #fff;
  border-radius: 12px;
  overflow: hidden;
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.08);
}

/* 报告头部 */
.report-header {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
  padding: 24px;
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
}

.report-title h1 {
  margin: 0;
  font-size: 24px;
  font-weight: 600;
  display: flex;
  align-items: center;
  gap: 8px;
}

.report-subtitle {
  font-size: 14px;
  opacity: 0.9;
  margin-top: 4px;
}

.report-meta {
  text-align: right;
}

.meta-item {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 14px;
  margin-bottom: 4px;
}

/* 宠物信息卡片 */
.pet-info-card {
  margin: 20px;
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  overflow: hidden;
}

.card-header {
  background: #f8f9fa;
  padding: 12px 16px;
  border-bottom: 1px solid #e4e7ed;
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 600;
  color: #606266;
}

.pet-details {
  padding: 16px;
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 12px;
}

.detail-row {
  display: flex;
  align-items: center;
}

.detail-row-inline {
  display: flex;
  flex-wrap: nowrap;
  gap: 32px;
  align-items: center;
  justify-content: flex-start;
}

.detail-item {
  display: flex;
  align-items: center;
  flex-shrink: 0;
}

.label {
  font-weight: 500;
  color: #909399;
  min-width: 60px;
}

.value {
  color: #303133;
}

.weight-highlight {
  font-weight: 600;
  color: #409eff;
}

/* 分析内容 */
.analysis-content {
  margin: 20px;
}

.content-header {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: 16px;
  font-weight: 600;
  color: #303133;
}

.streaming-indicator {
  margin-left: auto;
  color: #409eff;
  font-size: 14px;
  display: flex;
  align-items: center;
  gap: 4px;
}

.loading-placeholder {
  padding: 40px 20px;
  text-align: center;
  min-height: 120px;
  display: flex;
  align-items: center;
  justify-content: center;
}

.loading-text {
  color: #909399;
  font-size: 14px;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
}

/* 流式文本组件样式调整 */
.analysis-content .streaming-text {
  background: #f8f9fa;
  border-radius: 8px;
  padding: 16px;
  min-height: 200px;
}

/* 结构化章节 */
.structured-sections {
  margin: 20px;
}

.report-section {
  margin-bottom: 24px;
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  overflow: hidden;
}

.section-header {
  background: #f8f9fa;
  padding: 12px 16px;
  border-bottom: 1px solid #e4e7ed;
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 600;
  color: #606266;
}

/* 简化后的章节文本样式 */
.report-section .section-text {
  margin: 16px 0 0 0;
  padding: 16px;
  line-height: 1.6;
  color: #303133;
}

/* 健康评估特殊样式 */
.report-section .assessment-score {
  padding: 16px;
}

.report-section .assessment-score + .section-text {
  margin-top: 0;
}

/* 健康评分 */
.assessment-score {
  display: flex;
  align-items: center;
  gap: 16px;
  margin-bottom: 16px;
}

.score-circle {
  width: 80px;
  height: 80px;
  border-radius: 50%;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  font-weight: bold;
  color: white;
}

.score-circle.excellent { background: #67c23a; }
.score-circle.good { background: #409eff; }
.score-circle.fair { background: #e6a23c; }
.score-circle.poor { background: #f56c6c; }

.score-number {
  font-size: 24px;
  line-height: 1;
}

.score-label {
  font-size: 12px;
  opacity: 0.9;
}

.score-description {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
}

/* 报告底部 */
.report-footer {
  background: #f8f9fa;
  padding: 16px 20px;
  border-top: 1px solid #e4e7ed;
}

.footer-note {
  margin-bottom: 8px;
}

.note-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
}

.note-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 14px;
  color: #909399;
  flex: 1;
}

.note-time {
  font-size: 12px;
  color: #c0c4cc;
  white-space: nowrap;
}

.footer-meta {
  font-size: 12px;
  color: #c0c4cc;
  margin-bottom: 16px;
}

.meta-row {
  display: flex;
  justify-content: space-between;
  margin-bottom: 4px;
}

.meta-row:last-child {
  margin-bottom: 0;
}

.footer-actions {
  display: flex;
  justify-content: center;
  gap: 12px;
  padding-top: 16px;
  border-top: 1px solid #e4e7ed;
}

@media (max-width: 768px) {
  .report-header {
    flex-direction: column;
    gap: 16px;
  }

  .pet-details {
    grid-template-columns: 1fr;
  }

  .assessment-score {
    flex-direction: column;
    text-align: center;
  }

  .detail-row-inline {
    flex-direction: column;
    gap: 12px;
    align-items: flex-start;
  }

  .detail-item {
    min-width: auto;
  }

  .note-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .note-time {
    align-self: flex-end;
  }

  .meta-row {
    flex-direction: column;
    gap: 4px;
  }
}
</style>
