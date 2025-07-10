<template>
  <div class="professional-report">
    <!-- 报告头部 -->
    <header class="report-header">
      <div class="report-title">
        <h1>
          <el-icon><DataAnalysis /></el-icon>
          {{ reportTitle }}
        </h1>
        <div class="report-subtitle">{{ reportSubtitle }}</div>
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

    <!-- 宠物消费分析 -->
    <div class="pet-profile-card">
      <div class="profile-header">
        <div class="profile-icon">💰</div>
        <div class="profile-title">宠物消费分析</div>
      </div>

      <div class="profile-content">
        <div class="profile-row">
          <div class="profile-item">
            <span class="profile-label">姓名：</span>
            <span class="profile-value">{{ petInfo?.name || '未知' }}</span>
          </div>
          <div class="profile-item">
            <span class="profile-label">种类：</span>
            <span class="profile-value">{{ petInfo?.type || '未知' }}</span>
          </div>
          <div class="profile-item">
            <span class="profile-label">品种：</span>
            <span class="profile-value">{{ petInfo?.species || '未知' }}</span>
          </div>
          <div class="profile-item">
            <span class="profile-label">性别：</span>
            <span class="profile-value">{{ getGenderText(petInfo?.gender) }}</span>
          </div>
          <div class="profile-item" v-if="petInfo?.contract_date">
            <span class="profile-label">饲养时长：</span>
            <span class="profile-value">{{ calculateContractDuration(petInfo.contract_date) }}</span>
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
        <!-- 复制按钮 -->
        <div v-if="!isStreaming && analysisText" class="copy-actions">
          <el-tooltip content="复制内容" placement="top" :z-index="3000">
            <el-button
              @click="copyText"
              :icon="DocumentCopy"
              size="default"
              text
              class="copy-btn"
            />
          </el-tooltip>
          <el-tooltip content="复制Markdown" placement="top" :z-index="3000">
            <el-button
              @click="copyMarkdown"
              :icon="Document"
              size="default"
              text
              class="copy-btn"
            />
          </el-tooltip>
        </div>
      </header>

      <!-- 统计卡片 - 仅在花费分析时显示 -->
      <div v-if="analysisType === 'expense' && statistics && statistics.range" class="analysis-stats">
        <div class="analysis-stats-grid">
          <div class="analysis-stat-card">
            <div class="stat-card-icon">💰</div>
            <div class="stat-card-content">
              <div class="stat-card-label">总花费</div>
              <div class="stat-card-value">¥{{ statistics.range.total || 0 }}</div>
            </div>
          </div>
          <div class="analysis-stat-card">
            <div class="stat-card-icon">📊</div>
            <div class="stat-card-content">
              <div class="stat-card-label">平均花费</div>
              <div class="stat-card-value">¥{{ statistics.range.avg || 0 }}</div>
            </div>
          </div>
          <div class="analysis-stat-card">
            <div class="stat-card-icon">📈</div>
            <div class="stat-card-content">
              <div class="stat-card-label">最高花费</div>
              <div class="stat-card-value">¥{{ statistics.range.max || 0 }}</div>
            </div>
          </div>
          <div class="analysis-stat-card">
            <div class="stat-card-icon">🔢</div>
            <div class="stat-card-content">
              <div class="stat-card-label">消费次数</div>
              <div class="stat-card-value">{{ statistics.count || 0 }}</div>
            </div>
          </div>
        </div>
      </div>

      <!-- 移除加载状态文本提示，只保留标题右侧的状态指示器 -->

      <!-- DeepSeek思考过程 -->
      <div v-if="metadata?.hasThinking && metadata?.thinking" class="thinking-section">
        <el-collapse v-model="activeThinkingCollapse">
          <el-collapse-item name="thinking">
            <template #title>
              <div class="thinking-title">
                <div class="thinking-title-left">
                  <!-- 思考进行中状态：只显示加载动画和"思考中..." -->
                  <span v-if="isStreaming && !analysisText" class="streaming-indicator">
                    <el-icon class="is-loading"><Loading /></el-icon>
                    思考中...
                  </span>
                  <!-- 思考完成状态：显示绿色打勾图标和"思考完成" -->
                  <span v-else class="thinking-completed">
                    <el-icon class="thinking-check-icon"><Check /></el-icon>
                    思考完成
                  </span>
                </div>
                <el-tag size="small" type="info" class="thinking-title-tag">DeepSeek</el-tag>
              </div>
            </template>
            <div class="thinking-content">
              <div class="thinking-text">{{ metadata.thinking }}</div>
            </div>
          </el-collapse-item>
        </el-collapse>
      </div>

      <!-- 流式Markdown渲染显示 - 一旦有内容就立即显示 -->
      <StreamingMarkdown
        v-if="!metadata?.hasThinking || analysisText"
        :initial-text="analysisText"
        :show-controls="false"
        :typing-speed="0"
        ref="streamingMarkdownRef"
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
          <span v-if="metadata.duration">生成耗时：{{ formatDuration(metadata.duration) }}</span>
        </div>
      </div>

      <!-- 操作按钮 -->
      <div class="footer-actions">
        <el-button
          type="warning"
          @click="handleRegenerate"
          size="large"
          class="action-btn"
          :disabled="isStreaming"
        >
          <el-icon><Refresh /></el-icon>
          重新生成
        </el-button>
        <el-button
          @click="$emit('close')"
          size="large"
          class="action-btn"
        >
          关闭
        </el-button>
        <el-button
          type="success"
          @click="$emit('save')"
          :loading="savingReport"
          size="large"
          class="action-btn"
        >
          <el-icon><DocumentAdd /></el-icon>
          保存报告
        </el-button>
        <el-button
          type="primary"
          @click="$emit('export')"
          size="large"
          class="action-btn"
        >
          <el-icon><Download /></el-icon>
          导出报告
        </el-button>
        <el-button
          v-if="!isStreaming && analysisText && !previewImageUrl"
          type="primary"
          @click="exportAsImage"
          :loading="exportingImage"
          size="large"
          class="action-btn"
        >
          <el-icon><Picture /></el-icon>
          生成图片
        </el-button>

        <!-- 查看图片按钮 -->
        <PhotoProvider v-if="previewImageUrl">
          <PhotoConsumer
            :src="previewImageUrl"
            :intro="`${petInfo?.name || '宠物'} - AI健康分析报告`"
          >
            <el-button
              type="success"
              size="large"
              class="action-btn"
            >
              <el-icon><View /></el-icon>
              查看图片
            </el-button>
          </PhotoConsumer>
        </PhotoProvider>
      </div>
    </footer>
  </div>



  <!-- 隐藏的图片导出专用容器 -->
  <div
    ref="exportContainer"
    class="export-container"
    v-show="false"
  >
    <div class="export-report">
      <!-- 报告头部 -->
      <header class="export-header">
        <h1>🐾 {{ reportTitle }}</h1>
        <div class="export-subtitle">{{ reportSubtitle }}</div>
        <div class="export-meta">
          <div class="meta-item">
            📅 报告日期：{{ formatDate(reportDate) }}
          </div>
          <div class="meta-item" v-if="metadata?.provider">
            🤖 AI引擎：{{ metadata.provider }}
          </div>
        </div>
      </header>

      <!-- 宠物消费分析 -->
      <section class="export-section">
        <div class="export-profile-header">
          <div class="export-profile-icon">💰</div>
          <div class="export-profile-title">宠物消费分析</div>
        </div>

        <div class="export-profile-content">
          <div class="export-profile-row">
            <div class="export-profile-item">
              <span class="export-profile-label">姓名：</span>
              <span class="export-profile-value">{{ petInfo?.name || '未知' }}</span>
            </div>
            <div class="export-profile-item">
              <span class="export-profile-label">种类：</span>
              <span class="export-profile-value">{{ petInfo?.type || '未知' }}</span>
            </div>
            <div class="export-profile-item">
              <span class="export-profile-label">品种：</span>
              <span class="export-profile-value">{{ petInfo?.species || '未知' }}</span>
            </div>
            <div class="export-profile-item">
              <span class="export-profile-label">性别：</span>
              <span class="export-profile-value">{{ getGenderText(petInfo?.gender) }}</span>
            </div>
            <div class="export-profile-item" v-if="petInfo?.contract_date">
              <span class="export-profile-label">饲养时长：</span>
              <span class="export-profile-value">{{ calculateContractDuration(petInfo.contract_date) }}</span>
            </div>
          </div>


        </div>
      </section>

      <!-- AI分析内容 -->
      <section class="export-section">
        <h2>📊 分析报告</h2>

        <!-- 统计数据卡片 - 仅在花费分析时显示 -->
        <div v-if="analysisType === 'expense' && statistics && statistics.range" class="export-analysis-stats">
          <div class="export-analysis-stats-grid">
            <div class="export-analysis-stat-card">
              <div class="export-stat-card-icon">💰</div>
              <div class="export-stat-card-content">
                <div class="export-stat-card-label">总花费</div>
                <div class="export-stat-card-value">¥{{ statistics.range.total || 0 }}</div>
              </div>
            </div>
            <div class="export-analysis-stat-card">
              <div class="export-stat-card-icon">📊</div>
              <div class="export-stat-card-content">
                <div class="export-stat-card-label">平均花费</div>
                <div class="export-stat-card-value">¥{{ statistics.range.avg || 0 }}</div>
              </div>
            </div>
            <div class="export-analysis-stat-card">
              <div class="export-stat-card-icon">📈</div>
              <div class="export-stat-card-content">
                <div class="export-stat-card-label">最高花费</div>
                <div class="export-stat-card-value">¥{{ statistics.range.max || 0 }}</div>
              </div>
            </div>
            <div class="export-analysis-stat-card">
              <div class="export-stat-card-icon">🔢</div>
              <div class="export-stat-card-content">
                <div class="export-stat-card-label">消费次数</div>
                <div class="export-stat-card-value">{{ statistics.count || 0 }}</div>
              </div>
            </div>
          </div>
        </div>

        <!-- 图片导出时不包含思考过程，只显示最终分析结果 -->

        <div class="markdown-content" v-html="renderedMarkdown"></div>
      </section>

      <!-- 免责声明 -->
      <section class="export-section">
        <div class="disclaimer">
          ⚠️ <strong>重要提示</strong>: 本报告由AI智能分析生成，仅供参考。如有健康问题，请咨询专业兽医。
        </div>
      </section>

      <!-- 报告元数据 -->
      <footer class="export-footer">
        <div class="footer-info">
          <div>报告ID: {{ reportId }}</div>
          <div v-if="metadata?.model">使用模型: {{ metadata.model }}</div>
          <div v-if="metadata?.tokenUsage">消耗Token: {{ metadata.tokenUsage }}</div>
          <div v-if="metadata?.duration">生成耗时: {{ formatDuration(metadata.duration) }}</div>
        </div>
        <div class="footer-brand">
          本报告由 Hay!Pet 宠物健康管理系统生成
        </div>
      </footer>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, watch } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import {
  DataAnalysis, Calendar, Platform, User, Document, Loading,
  TrendCharts, ScaleToOriginal, Warning, InfoFilled, Apple, Trophy,
  DocumentAdd, Download, DocumentCopy, Picture, View, Cpu, Check, Refresh
} from '@element-plus/icons-vue';
import StreamingMarkdown from '@/components/common/StreamingMarkdown.vue';
import * as htmlToImage from 'html-to-image';
import { PhotoProvider, PhotoConsumer } from 'vue3-photo-preview';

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
  statistics: {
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

  structuredReport: {
    type: Object,
    default: null
  },
  savingReport: {
    type: Boolean,
    default: false
  },
  analysisType: {
    type: String,
    default: 'weight', // 'weight' | 'expense'
    validator: (value) => ['weight', 'expense'].includes(value)
  },
  reportTitle: {
    type: String,
    default: 'AI智能健康分析报告'
  },
  reportSubtitle: {
    type: String,
    default: '宠物体重健康评估与建议'
  }
});

// Emits
const emit = defineEmits(['close', 'save', 'export', 'regenerate']);

// Refs
const streamingMarkdownRef = ref(null);
const exportContainer = ref(null);
const activeThinkingCollapse = ref(['thinking']); // 默认展开思考过程

// 跟踪是否已经开始接收流式内容
const hasStartedStreaming = ref(false);

// 导出图片相关状态
const exportingImage = ref(false);
const previewImageUrl = ref('');

// 计算属性
const reportDate = computed(() => new Date());
const reportId = computed(() => `RPT-${Date.now().toString(36).toUpperCase()}`);

// 处理Markdown表格和特殊格式
const processMarkdownTables = (html) => {
  const lines = html.split('\n');
  const processedLines = [];
  let inTable = false;
  let tableRows = [];

  for (let i = 0; i < lines.length; i++) {
    const line = lines[i].trim();

    // 检查是否是表格行（包含 | 分隔符）
    if (line.includes('|') && line.split('|').length >= 3) {
      // 检查下一行是否是分隔符行（如 |---|---|---|）
      const nextLine = i + 1 < lines.length ? lines[i + 1].trim() : '';
      const isSeparatorLine = /^\|?[\s\-\|:]+\|?$/.test(nextLine);

      if (!inTable) {
        // 开始新表格
        inTable = true;
        tableRows = [];
      }

      // 处理表格行
      if (!isSeparatorLine && !/^\|?[\s\-\|:]+\|?$/.test(line)) {
        const cells = line.split('|').map(cell => cell.trim()).filter(cell => cell !== '');
        const isHeaderRow = tableRows.length === 0;
        const tag = isHeaderRow ? 'th' : 'td';
        const rowHtml = `<tr>${cells.map(cell => `<${tag}>${cell}</${tag}>`).join('')}</tr>`;
        tableRows.push(rowHtml);
      }

      // 跳过分隔符行
      if (isSeparatorLine) {
        i++; // 跳过分隔符行
      }
    } else {
      // 非表格行，如果之前在表格中，结束表格
      if (inTable) {
        const tableHtml = `<table class="markdown-table">${tableRows.join('')}</table>`;
        processedLines.push(tableHtml);
        inTable = false;
        tableRows = [];
      }

      // 处理特殊的预格式化表格（如你截图中的格式）
      if (line.includes('|') && (line.includes('---') || line.includes('元/月') || line.includes('%'))) {
        // 将这种格式转换为表格
        const formattedLine = `<div class="formatted-table-row">${line}</div>`;
        processedLines.push(formattedLine);
      } else {
        processedLines.push(line);
      }
    }
  }

  // 处理最后的表格
  if (inTable && tableRows.length > 0) {
    const tableHtml = `<table class="markdown-table">${tableRows.join('')}</table>`;
    processedLines.push(tableHtml);
  }

  return processedLines.join('\n');
};

// 渲染Markdown内容用于导出
const renderedMarkdown = computed(() => {
  if (!props.analysisText) return '';

  // 简单的Markdown渲染，转换为HTML
  let html = props.analysisText
    // 标题 (按从多到少的顺序处理，避免冲突)
    .replace(/^##### (.*$)/gim, '<h5>$1</h5>')
    .replace(/^#### (.*$)/gim, '<h4>$1</h4>')
    .replace(/^### (.*$)/gim, '<h3>$1</h3>')
    .replace(/^## (.*$)/gim, '<h2>$1</h2>')
    .replace(/^# (.*$)/gim, '<h1>$1</h1>')
    // 粗体
    .replace(/\*\*(.*?)\*\*/g, '<strong>$1</strong>')
    // 斜体
    .replace(/\*(.*?)\*/g, '<em>$1</em>')
    // 列表项 (支持多种格式)
    .replace(/^[\*\-\+] (.*$)/gim, '<li>$1</li>')
    .replace(/^\d+\. (.*$)/gim, '<li>$1</li>');

  // 处理表格
  html = processMarkdownTables(html);

  // 处理连续的列表项，将它们包装在ul标签中
  html = html.replace(/(<li>.*?<\/li>(\s*<li>.*?<\/li>)*)/gs, '<ul>$1</ul>');

  // 处理段落 - 将连续的非标签行包装为段落
  const lines = html.split('\n');
  const processedLines = [];
  let currentParagraph = [];

  for (const line of lines) {
    const trimmedLine = line.trim();

    // 如果是空行，结束当前段落
    if (!trimmedLine) {
      if (currentParagraph.length > 0) {
        processedLines.push(`<p>${currentParagraph.join(' ')}</p>`);
        currentParagraph = [];
      }
      continue;
    }

    // 如果是标题、列表或已经是HTML标签，直接添加
    if (trimmedLine.match(/^<(h[1-6]|ul|li)/)) {
      if (currentParagraph.length > 0) {
        processedLines.push(`<p>${currentParagraph.join(' ')}</p>`);
        currentParagraph = [];
      }
      processedLines.push(trimmedLine);
    } else {
      // 普通文本行，添加到当前段落
      currentParagraph.push(trimmedLine);
    }
  }

  // 处理最后的段落
  if (currentParagraph.length > 0) {
    processedLines.push(`<p>${currentParagraph.join(' ')}</p>`);
  }

  return processedLines.join('');
});

// 计算年龄
const calculateAge = (birthDate) => {
  if (!birthDate) return '未知';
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

// 获取性别显示文本
const getGenderText = (gender) => {
  const genderMap = {
    'male': '雄性',
    'female': '雌性',
    'unknown': '未知'
  };
  return genderMap[gender] || '未知';
};

// 计算饲养时长
const calculateContractDuration = (contractDate) => {
  if (!contractDate) return '未知';
  const contract = new Date(contractDate);
  const now = new Date();
  const diffTime = Math.abs(now - contract);
  const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));

  if (diffDays < 30) {
    return `${diffDays}天`;
  } else if (diffDays < 365) {
    const months = Math.floor(diffDays / 30);
    return `${months}个月`;
  } else {
    const years = Math.floor(diffDays / 365);
    const months = Math.floor((diffDays % 365) / 30);
    return months > 0 ? `${years}年${months}个月` : `${years}年`;
  }
};

// 格式化耗时
const formatDuration = (duration) => {
  if (!duration) return '未知';

  const ms = parseInt(duration);

  // 5秒内显示毫秒
  if (ms <= 5000) {
    return `${ms}ms`;
  }
  // 5秒到1分钟显示秒（保留一位小数）
  else if (ms < 60000) {
    const seconds = (ms / 1000).toFixed(1);
    return `${seconds}秒`;
  }
  // 超过1分钟显示分钟和秒
  else {
    const minutes = Math.floor(ms / 60000);
    const seconds = Math.floor((ms % 60000) / 1000);
    return seconds > 0 ? `${minutes}分${seconds}秒` : `${minutes}分钟`;
  }
};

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
watch(() => props.isStreaming, (newStreaming, oldStreaming) => {
  if (!newStreaming) {
    // 分析完成时保持标记，避免闪烁
  } else {
    // 开始新的分析时重置标记
    if (!props.analysisText) {
      hasStartedStreaming.value = false;
    }
  }
});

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

// 复制方法
const copyText = async () => {
  try {
    if (!streamingMarkdownRef.value) {
      ElMessage.error('暂无内容可复制');
      return;
    }

    // 获取渲染后的纯文本内容
    const renderedHtml = streamingMarkdownRef.value.renderedHtml;
    const tempDiv = document.createElement('div');
    tempDiv.innerHTML = renderedHtml;
    const plainText = tempDiv.textContent || tempDiv.innerText || '';

    await navigator.clipboard.writeText(plainText);
    ElMessage.success('内容已复制到剪贴板');
  } catch (error) {
    ElMessage.error('复制失败');
  }
};

const copyMarkdown = async () => {
  try {
    if (!props.analysisText) {
      ElMessage.error('暂无内容可复制');
      return;
    }

    // 复制原始Markdown文本
    await navigator.clipboard.writeText(props.analysisText);
    ElMessage.success('Markdown已复制到剪贴板');
  } catch (error) {
    ElMessage.error('复制失败');
  }
};

// 重新生成报告
const handleRegenerate = async () => {
  try {
    // 确认对话框
    await ElMessageBox.confirm(
      '确定要重新生成报告吗？当前的分析结果将被清空。',
      '重新生成确认',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    // 清空当前状态
    previewImageUrl.value = '';

    // 触发重新生成事件
    emit('regenerate');

    ElMessage.success('开始重新生成报告...');
  } catch (error) {
    // 用户取消操作
    if (error === 'cancel') {
      return;
    }
    ElMessage.error('重新生成失败');
  }
};

// 导出为图片
const exportAsImage = async () => {
  if (!props.analysisText) {
    ElMessage.error('暂无内容可导出');
    return;
  }

  exportingImage.value = true;
  previewImageUrl.value = '';

  // 获取导出容器引用，放在外层作用域
  const exportElement = exportContainer.value;
  if (!exportElement) {
    ElMessage.error('找不到导出容器');
    exportingImage.value = false;
    return;
  }

  try {
    // 临时显示导出容器以便截图
    exportElement.style.display = 'block';
    exportElement.style.position = 'absolute';
    exportElement.style.left = '-9999px';
    exportElement.style.top = '0';

    // 等待DOM更新
    await new Promise(resolve => setTimeout(resolve, 100));

    // 获取导出容器的实际内容
    const exportReportElement = exportElement.querySelector('.export-report');

    // 配置导出选项
    const options = {
      quality: 0.95,
      pixelRatio: 2,
      backgroundColor: '#ffffff',
      width: 800, // 固定宽度，确保一致性
      height: exportReportElement.scrollHeight + 50, // 减少额外高度
      skipFonts: true,
      includeQueryParams: false,
      filter: (node) => {
        // 只保留导出相关的元素
        if (node.tagName === 'LINK' || node.tagName === 'SCRIPT') {
          return false;
        }
        return true;
      }
    };

    // 生成PNG图片
    let dataUrl;
    try {
      dataUrl = await htmlToImage.toPng(exportReportElement, options);
    } catch (cssError) {
      console.warn('使用完整选项失败，尝试简化配置:', cssError);
      // 如果遇到CSS错误，使用更简单的配置
      const simpleOptions = {
        quality: 0.95,
        pixelRatio: 2,
        backgroundColor: '#ffffff',
        width: 800,
        skipFonts: true,
        filter: (node) => {
          const allowedTags = ['DIV', 'P', 'H1', 'H2', 'H3', 'H4', 'H5', 'H6', 'SPAN', 'STRONG', 'EM', 'UL', 'OL', 'LI', 'TABLE', 'TR', 'TD', 'TH', 'THEAD', 'TBODY', 'HEADER', 'SECTION', 'FOOTER'];
          return !node.tagName || allowedTags.includes(node.tagName);
        }
      };
      dataUrl = await htmlToImage.toPng(exportReportElement, simpleOptions);
    }

    previewImageUrl.value = dataUrl;

    ElMessage.success('图片已生成，点击"查看图片"按钮可预览');
  } catch (error) {
    console.error('导出图片失败:', error);
    ElMessage.error(`导出图片失败: ${error.message}`);
  } finally {
    // 隐藏导出容器
    if (exportElement) {
      exportElement.style.display = 'none';
    }
    exportingImage.value = false;
  }
};



// 暴露方法
defineExpose({
  getStreamingMarkdown: () => streamingMarkdownRef.value,
  getReportContent: () => props.analysisText,
  getRenderedHtml: () => streamingMarkdownRef.value?.renderedHtml,
  exportAsImage
});
</script>

<style scoped>
.professional-report {
  max-width: 800px;
  margin: 0 auto;
  background: var(--el-bg-color);
  border-radius: 12px;
  box-shadow: 0 10px 40px rgba(0, 0, 0, 0.15);
  overflow: hidden;
  display: flex;
  flex-direction: column;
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

/* 宠物档案卡片 - 质检报告风格 */
.pet-profile-card {
  margin: 20px;
  background: #ffffff;
  border-radius: 12px;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  overflow: hidden;
}

.profile-header {
  text-align: center;
  padding: 24px 20px 16px;
  background: linear-gradient(135deg, #f8f9fa 0%, #ffffff 100%);
}

.profile-icon {
  font-size: 24px;
  margin-bottom: 8px;
}

.profile-title {
  font-size: 20px;
  font-weight: 600;
  color: #303133;
  margin-bottom: 8px;
}



.profile-content {
  padding: 24px;
  border-top: 1px solid var(--el-border-color-lighter);
}

.profile-row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 24px;
}

.profile-item {
  display: flex;
  align-items: center;
  flex: 1;
}

.profile-label {
  font-size: 14px;
  color: #909399;
  margin-right: 8px;
  min-width: 40px;
}

.profile-value {
  font-size: 14px;
  color: #303133;
  font-weight: 500;
}

.weight-highlight {
  font-weight: 600;
  color: #409eff;
}

/* 分析内容 */
.analysis-content {
  margin: 20px;
  max-height: 400px;
  overflow-y: auto;
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  background: #fff;
}

.content-header {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 16px 24px;
  background: var(--el-fill-color-extra-light);
  border-bottom: 1px solid var(--el-border-color-lighter);
  font-weight: 600;
  color: #303133;
  position: sticky;
  top: 0;
  z-index: 10;
  margin: -1px -1px 0 -1px;
  border-radius: 8px 8px 0 0;
}

.streaming-indicator {
  margin-left: auto;
  color: #409eff;
  font-size: 14px;
  display: flex;
  align-items: center;
  gap: 4px;
}

.copy-actions {
  margin-left: auto;
  display: flex;
  align-items: center;
  gap: 4px;
}

/* 统一按钮样式 */
.copy-btn {
  color: #606266;
  padding: 8px;
  min-width: auto;
  height: 32px;
  border-radius: 6px;
  transition: all 0.3s ease;
}

.copy-btn:hover {
  color: #409eff;
  background-color: #f0f9ff;
  transform: none;
}

.action-btn {
  min-width: 120px;
  height: 40px;
  border-radius: 8px;
  font-weight: 500;
  transition: all 0.3s ease;
}

.action-btn:hover {
  transform: none;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
}

.loading-placeholder {
  padding: 40px 16px;
  text-align: center;
  min-height: 120px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: #fff;
}

.loading-text {
  color: #909399;
  font-size: 14px;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
}

/* 流式Markdown组件样式调整 */
.analysis-content .streaming-markdown {
  background: transparent;
  border: none;
  padding: 0;
  margin: 0;
}

.analysis-content .streaming-markdown .markdown-content {
  background: #fff;
  border: none;
  border-radius: 0;
  padding: 16px;
  min-height: auto;
  max-height: none;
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

/* 图片导出优化样式 */
@media print, screen {
  .professional-report {
    /* 确保导出时的字体渲染 */
    -webkit-font-smoothing: antialiased;
    -moz-osx-font-smoothing: grayscale;
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Helvetica Neue", Helvetica, Arial, sans-serif;
  }

  /* 确保所有文本在导出时可见 */
  .professional-report * {
    color: inherit !important;
    background: inherit !important;
  }

  /* 优化表格在图片中的显示 */
  .professional-report table {
    border-collapse: collapse;
    width: 100%;
  }

  .professional-report th,
  .professional-report td {
    border: 1px solid #ddd;
    padding: 8px;
    text-align: left;
  }
}



/* 导出容器样式 */
.export-container {
  position: absolute;
  left: -9999px;
  top: 0;
  width: 800px;
  background: white;
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Helvetica Neue", Helvetica, Arial, sans-serif;
}

.export-report {
  width: 800px !important;
  padding: 20px !important;
  background: white !important;
  color: #2c3e50 !important;
  line-height: 1.3 !important;
  font-size: 13px !important;
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Helvetica Neue", Helvetica, Arial, sans-serif !important;
}

.export-header {
  text-align: center;
  margin-bottom: 16px;
  padding-bottom: 10px;
  border-bottom: 2px solid #409EFF;
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  margin: -20px -20px 16px -20px;
  padding: 16px 20px 10px 20px;
}

.export-header h1 {
  font-size: 22px;
  color: #2c3e50;
  margin: 0 0 4px 0;
  font-weight: 700;
  letter-spacing: 1px;
}

.export-subtitle {
  font-size: 13px;
  color: #6c757d;
  margin-bottom: 8px;
  font-weight: 500;
}

.export-meta {
  display: flex;
  justify-content: center;
  gap: 24px;
  font-size: 11px;
  color: #495057;
  font-weight: 500;
}

.export-section {
  margin-bottom: 10px !important;
}

.export-section h2 {
  font-size: 14px;
  color: white;
  margin: 0 0 6px 0;
  padding: 4px 10px;
  background: linear-gradient(90deg, #409EFF 0%, #67C23A 100%);
  border-radius: 4px;
  font-weight: 600;
  letter-spacing: 0.5px;
  box-shadow: 0 1px 3px rgba(0,0,0,0.1);
}

/* 导出版本宠物档案样式 - 质检报告风格 */
.export-profile-header {
  text-align: center;
  margin-bottom: 6px;
}

.export-profile-icon {
  font-size: 16px;
  margin-bottom: 4px;
}

.export-profile-title {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
  margin-bottom: 4px;
}



.export-profile-content {
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  padding: 8px 10px;
  border-radius: 6px;
  border: 1px solid #dee2e6;
  box-shadow: 0 1px 2px rgba(0,0,0,0.05);
}

.export-profile-row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
}

.export-profile-item {
  display: flex;
  align-items: center;
  flex: 1;
}

.export-profile-label {
  font-weight: 600;
  color: #2c3e50;
  font-size: 12px;
  margin-right: 4px;
  min-width: 32px;
}

.export-profile-value {
  color: #495057;
  font-size: 12px;
  font-weight: 500;
}

.pet-info-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 6px;
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  padding: 8px 10px;
  border-radius: 6px;
  border: 1px solid #dee2e6;
  box-shadow: 0 1px 2px rgba(0,0,0,0.05);
}

.info-item {
  display: flex;
}

.info-item .label {
  font-weight: 600;
  color: #2c3e50;
  min-width: 50px;
  font-size: 12px;
}

.info-item .value {
  color: #495057;
  font-size: 12px;
  font-weight: 500;
}

.markdown-content {
  line-height: 1.3 !important;
  color: #2c3e50 !important;
  font-size: 13px !important;
}

.markdown-content h1,
.markdown-content h2,
.markdown-content h3 {
  color: #2c3e50 !important;
  margin: 8px 0 4px 0 !important;
  font-weight: 600 !important;
}

.markdown-content h1 {
  font-size: 16px;
  border-bottom: 2px solid #409EFF;
  padding-bottom: 3px;
}

.markdown-content h2 {
  font-size: 14px;
  border-left: 3px solid #409EFF;
  padding-left: 6px;
  background: rgba(64, 158, 255, 0.05);
  padding: 2px 6px;
  border-radius: 3px;
}

.markdown-content h3 {
  font-size: 13px;
  color: #495057;
  padding-left: 6px;
  border-left: 2px solid #67C23A;
}

.markdown-content p {
  margin: 4px 0 !important;
  line-height: 1.3 !important;
  text-align: justify;
}

.markdown-content strong {
  color: #e74c3c !important;
  font-weight: 600 !important;
}

.markdown-content em {
  color: #8e44ad !important;
  font-style: italic !important;
}

.markdown-content ul {
  margin: 4px 0 !important;
  padding-left: 16px !important;
}

.markdown-content li {
  margin: 1px 0 !important;
  color: #2c3e50 !important;
  line-height: 1.2 !important;
  position: relative;
}

.markdown-content li::marker {
  color: #409EFF;
  font-weight: bold;
}

.markdown-content .markdown-table {
  width: 100% !important;
  border-collapse: collapse !important;
  margin: 6px 0 !important;
  font-size: 12px !important;
  border: 1px solid #ddd !important;
}

.markdown-content .markdown-table th,
.markdown-content .markdown-table td {
  border: 1px solid #ddd !important;
  padding: 4px 6px !important;
  text-align: left !important;
  vertical-align: top !important;
  line-height: 1.2 !important;
}

.markdown-content .markdown-table th {
  background: #f8f9fa !important;
  font-weight: 600 !important;
  color: #2c3e50 !important;
  font-size: 11px !important;
}

.markdown-content .markdown-table td {
  color: #2c3e50 !important;
  font-size: 11px !important;
}

.markdown-content .formatted-table-row {
  font-family: 'Courier New', monospace !important;
  font-size: 11px !important;
  line-height: 1.4 !important;
  background: #f8f9fa !important;
  border: 1px solid #e9ecef !important;
  border-radius: 3px !important;
  padding: 4px 6px !important;
  margin: 2px 0 !important;
  white-space: pre-wrap !important;
  overflow-x: auto !important;
  color: #2c3e50 !important;
}

.disclaimer {
  background: linear-gradient(135deg, #fff3cd 0%, #ffeaa7 100%);
  border: 1px solid #f39c12;
  border-radius: 6px;
  padding: 6px 10px;
  color: #856404;
  font-size: 11px;
  line-height: 1.2;
  box-shadow: 0 1px 3px rgba(0,0,0,0.1);
  position: relative;
}

.disclaimer::before {
  content: "⚠️";
  color: #e67e22;
  font-weight: bold;
  margin-right: 4px;
}

.export-footer {
  margin-top: 12px;
  padding-top: 8px;
  border-top: 1px solid #dee2e6;
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-size: 10px;
  color: #6c757d;
  background: #f8f9fa;
  margin-left: -20px;
  margin-right: -20px;
  margin-bottom: -20px;
  padding-left: 20px;
  padding-right: 20px;
  padding-bottom: 8px;
}

.footer-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.footer-brand {
  font-style: italic;
  font-weight: 500;
}

.meta-row:last-child {
  margin-bottom: 0;
}

.footer-actions {
  display: flex;
  justify-content: center;
  gap: 16px;
  padding: 20px 0;
  margin-top: 20px;
  border-top: 1px solid var(--el-border-color-lighter);
  background: var(--el-bg-color);
  position: relative;
  z-index: 10;
  flex-wrap: wrap;
}

/* DeepSeek思考过程样式 */
.thinking-section {
  margin: 16px 0;
}

.thinking-title {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
  font-weight: 600;
  color: #2c3e50;
}

.thinking-title-left {
  display: flex;
  align-items: center;
  gap: 8px;
}

.thinking-title-tag {
  margin-left: auto;
}

.thinking-content {
  padding: 16px;
  background: #fafafa;
  border-radius: 6px;
  border: 1px solid #e0e0e0;
}

.thinking-text {
  font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
  font-size: 14px;
  line-height: 1.6;
  color: #666666; /* 设置为灰色，与最终分析结果的黑色文本形成视觉区分 */
  white-space: pre-wrap;
  word-break: break-word;
}

/* 思考完成状态样式 */
.thinking-completed {
  display: flex;
  align-items: center;
  gap: 6px;
  font-weight: 600;
}

.thinking-check-icon {
  color: #67c23a; /* Element Plus 成功绿色 */
  font-size: 16px;
}

/* 导出版本样式优化 - 移除思考过程相关样式 */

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

  .footer-actions {
    flex-direction: column;
    gap: 16px;
    padding: 20px 16px;
  }

  .action-btn {
    width: 100%;
    height: 44px; /* 移动端更大的触摸目标 */
    min-width: auto;
  }

  .stats-grid {
    grid-template-columns: 1fr 1fr !important;
  }

  .export-stats-grid {
    grid-template-columns: 1fr 1fr !important;
  }

  .profile-stats-grid {
    grid-template-columns: repeat(2, 1fr) !important;
    gap: 4px;
  }

  .export-profile-stats-grid {
    grid-template-columns: repeat(2, 1fr) !important;
    gap: 2px;
  }

  .profile-stat-bar {
    padding: 4px 6px;
    min-height: 36px;
  }

  .stat-bar-label {
    font-size: 9px;
  }

  .stat-bar-value {
    font-size: 11px;
  }

  .export-profile-stat-bar {
    padding: 2px 3px;
    min-height: 20px;
  }

  .export-stat-bar-label {
    font-size: 6px;
  }

  .export-stat-bar-value {
    font-size: 7px;
  }

  .analysis-stats-grid {
    grid-template-columns: repeat(2, 1fr) !important;
    gap: 6px;
  }

  .analysis-stat-card {
    padding: 6px;
    min-height: 40px;
  }

  .stat-card-label {
    font-size: 10px;
  }

  .stat-card-value {
    font-size: 12px;
  }
}

/* 分析报告内统计卡片样式 */
.analysis-stats {
  margin: 16px 0;
  padding: 12px;
  background: #f8f9fa;
  border-radius: 8px;
  border: 1px solid #e9ecef;
}

.analysis-stats-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 8px;
}

.analysis-stat-card {
  background: white;
  border: 1px solid #dee2e6;
  border-radius: 6px;
  padding: 8px;
  display: flex;
  align-items: center;
  gap: 8px;
  min-height: 44px;
  transition: all 0.2s ease;
}

.analysis-stat-card:hover {
  border-color: #409EFF;
  box-shadow: 0 2px 4px rgba(64, 158, 255, 0.1);
}

.stat-card-icon {
  font-size: 16px;
  width: 24px;
  height: 24px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #409EFF 0%, #67C23A 100%);
  border-radius: 50%;
  color: white;
  flex-shrink: 0;
}

.stat-card-content {
  flex: 1;
  text-align: left;
}

.stat-card-label {
  font-size: 11px;
  color: #6c757d;
  margin-bottom: 2px;
  font-weight: 500;
}

.stat-card-value {
  font-size: 14px;
  font-weight: 600;
  color: #2c3e50;
}

/* 宠物档案内的统计横条样式 - 紧凑版本 */
.profile-stats {
  margin-top: 12px;
  padding-top: 12px;
  border-top: 1px solid #e9ecef;
}

.profile-stats-title {
  font-size: 12px;
  font-weight: 600;
  color: #2c3e50;
  margin-bottom: 8px;
  display: flex;
  align-items: center;
  gap: 4px;
}

.profile-stats-title::before {
  content: '📊';
  font-size: 14px;
}

.profile-stats-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 6px;
}

.profile-stat-bar {
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  border: 1px solid #dee2e6;
  border-radius: 6px;
  padding: 6px 8px;
  display: flex;
  align-items: center;
  gap: 6px;
  transition: all 0.3s ease;
  min-height: 40px;
}

.profile-stat-bar:hover {
  transform: translateY(-1px);
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
  border-color: #409EFF;
}

.stat-bar-icon {
  font-size: 12px;
  width: 20px;
  height: 20px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #409EFF 0%, #67C23A 100%);
  border-radius: 50%;
  color: white;
  flex-shrink: 0;
}

.stat-bar-content {
  flex: 1;
  text-align: left;
}

.stat-bar-label {
  font-size: 10px;
  color: #6c757d;
  margin-bottom: 1px;
  font-weight: 500;
  line-height: 1.2;
}

.stat-bar-value {
  font-size: 12px;
  font-weight: 600;
  color: #2c3e50;
  line-height: 1.2;
}

/* 导出版本的分析报告统计卡片样式 */
.export-analysis-stats {
  margin: 8px 0;
  padding: 8px;
  background: #f8f9fa;
  border-radius: 4px;
  border: 1px solid #e9ecef;
}

.export-analysis-stats-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 4px;
}

.export-analysis-stat-card {
  background: white;
  border: 1px solid #dee2e6;
  border-radius: 3px;
  padding: 4px;
  display: flex;
  align-items: center;
  gap: 4px;
  min-height: 28px;
}

.export-stat-card-icon {
  font-size: 10px;
  width: 16px;
  height: 16px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #409EFF 0%, #67C23A 100%);
  border-radius: 50%;
  color: white;
  flex-shrink: 0;
}

.export-stat-card-content {
  flex: 1;
  text-align: left;
}

.export-stat-card-label {
  font-size: 8px;
  color: #6c757d;
  margin-bottom: 1px;
  font-weight: 500;
  line-height: 1.1;
}

.export-stat-card-value {
  font-size: 10px;
  font-weight: 600;
  color: #2c3e50;
  line-height: 1.1;
}

/* 统计卡片样式 */
.statistics-cards {
  margin: 20px 0;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 16px;
}

.stat-card {
  background: linear-gradient(135deg, #fff 0%, #f8f9fa 100%);
  border: 1px solid #e9ecef;
  border-radius: 12px;
  padding: 16px;
  display: flex;
  align-items: center;
  gap: 12px;
  transition: all 0.3s ease;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.05);
}

.stat-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 16px rgba(0, 0, 0, 0.1);
  border-color: #409EFF;
}

.stat-icon {
  font-size: 24px;
  width: 40px;
  height: 40px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #409EFF 0%, #67C23A 100%);
  border-radius: 50%;
  color: white;
  flex-shrink: 0;
}

.stat-content {
  flex: 1;
}

.stat-value {
  font-size: 18px;
  font-weight: 600;
  color: #2c3e50;
  margin-bottom: 4px;
}

.stat-label {
  font-size: 12px;
  color: #6c757d;
  font-weight: 500;
}

/* 导出版本的统计卡片样式 */
.export-stats-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 8px;
  margin: 8px 0;
}

.export-stat-card {
  background: #f8f9fa;
  border: 1px solid #e9ecef;
  border-radius: 6px;
  padding: 8px;
  display: flex;
  align-items: center;
  gap: 6px;
  text-align: center;
}

.export-stat-icon {
  font-size: 16px;
  width: 24px;
  height: 24px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #409EFF 0%, #67C23A 100%);
  border-radius: 50%;
  color: white;
  flex-shrink: 0;
}

.export-stat-content {
  flex: 1;
}

.export-stat-value {
  font-size: 12px;
  font-weight: 600;
  color: #2c3e50;
  margin-bottom: 2px;
}

.export-stat-label {
  font-size: 10px;
  color: #6c757d;
  font-weight: 500;
}
</style>
