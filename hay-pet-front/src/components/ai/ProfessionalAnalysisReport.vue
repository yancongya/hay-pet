<template>
  <div class="professional-report">
    <!-- 报告头部 -->
    <header class="report-header">
      <div class="report-title">
        <h1>
          <span class="title-emoji">{{ titleEmoji }}</span>
          {{ petInfo?.name || '宠物' }}的 {{ dynamicReportTitle }}
        </h1>
        <div class="report-subtitle">{{ reportSubtitle }}</div>
      </div>
      <!-- 移除报告日期和AI引擎信息 -->
    </header>

    <!-- 宠物档案信息 -->
    <div class="pet-profile-card">
      <!-- 第一行：宠物头像居中 -->
      <div class="pet-avatar-section">
        <div class="pet-avatar">
          <img
            v-if="petInfo?.avatar_url"
            :src="petInfo.avatar_url"
            :alt="petInfo?.name || '宠物头像'"
            class="avatar-image"
            @error="handleAvatarError"
          />
          <div v-else class="avatar-placeholder">
            {{ getPetEmoji(petInfo?.type || petInfo?.species) }}
          </div>
        </div>
      </div>

      <!-- 第二行：宠物信息文本居中 -->
      <div class="pet-info-section">
        <div class="pet-info-text">
          {{ formatPetInfo(petInfo) }}
        </div>
      </div>

      <!-- 第三行：统计卡片 - 仅在花费分析时显示 -->
      <div v-if="analysisType === 'expense' && statistics" class="profile-stats">
        <div class="profile-stats-grid">
          <div class="profile-stat-card">
            <div class="stat-card-icon">💰</div>
            <div class="stat-card-label">总花费</div>
            <div class="stat-card-value">¥{{ statistics?.range?.total || 0 }}</div>
          </div>
          <div class="profile-stat-card">
            <div class="stat-card-icon">📊</div>
            <div class="stat-card-label">平均花费</div>
            <div class="stat-card-value">¥{{ statistics?.range?.avg || 0 }}</div>
          </div>
          <div class="profile-stat-card">
            <div class="stat-card-icon">📈</div>
            <div class="stat-card-label">最高花费</div>
            <div class="stat-card-value">¥{{ statistics?.range?.max || 0 }}</div>
          </div>
          <div class="profile-stat-card">
            <div class="stat-card-icon">🔢</div>
            <div class="stat-card-label">消费次数</div>
            <div class="stat-card-value">{{ statistics?.count || 0 }}</div>
          </div>
        </div>
      </div>
    </div>

    <!-- 分析内容 -->
    <section class="analysis-content">
      <header class="content-header">
        <!-- 操作按钮 -->
        <div class="header-actions">
          <!-- 流式生成指示器 -->
          <span v-if="isStreaming" class="streaming-indicator">
            <el-icon class="is-loading"><Loading /></el-icon>
            正在生成...
          </span>
          <!-- 查看Prompt按钮 -->
          <el-tooltip content="查看输入Prompt" placement="top">
            <el-button
              @click="viewPrompt"
              :icon="View"
              size="default"
              text
              class="copy-btn"
            />
          </el-tooltip>
          <!-- 复制按钮 -->
          <div v-if="!isStreaming && analysisText" class="copy-actions">
            <el-tooltip content="复制内容" placement="top">
              <el-button
                @click="copyText"
                :icon="DocumentCopy"
                size="default"
                text
                class="copy-btn"
              />
            </el-tooltip>
            <el-tooltip content="复制Markdown" placement="top">
              <el-button
                @click="copyMarkdown"
                :icon="Document"
                size="default"
                text
                class="copy-btn"
              />
            </el-tooltip>
          </div>
        </div>
      </header>

      <!-- 可滚动的内容区域 -->
      <div class="analysis-content-body">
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
          @complete="onAnalysisComplete"
        />
      </div>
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
          <span v-if="metadata.provider">AI引擎：{{ metadata.provider }}</span>
          <span v-if="metadata.model">使用模型：{{ metadata.model }}</span>
          <span v-if="metadata.tokenUsage">消耗Token：{{ metadata.tokenUsage }}</span>
          <span v-if="metadata.duration">生成耗时：{{ formatDuration(metadata.duration) }}</span>
        </div>
      </div>

      <!-- 操作按钮 -->
      <div class="footer-actions">
        <div class="action-row">
          <!-- 重新生成按钮 - 只在报告生成完成后显示 -->
          <el-button
            v-if="!isStreaming"
            type="warning"
            @click="handleRegenerate"
            size="large"
            class="action-btn"
          >
            <el-icon><Refresh /></el-icon>
            <span class="btn-text">重新生成</span>
          </el-button>

          <el-button
            type="danger"
            @click="$emit('close')"
            size="large"
            class="action-btn"
          >
            <el-icon><Close /></el-icon>
            <span class="btn-text">关闭</span>
          </el-button>
          <el-button
            type="success"
            @click="$emit('save')"
            :loading="savingReport"
            size="large"
            class="action-btn"
          >
            <el-icon><DocumentAdd /></el-icon>
            <span class="btn-text">保存报告</span>
          </el-button>
          <el-button
            type="primary"
            @click="$emit('export')"
            size="large"
            class="action-btn"
          >
            <el-icon><Download /></el-icon>
            <span class="btn-text">导出报告</span>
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
            <span class="btn-text">生成图片</span>
          </el-button>

          <!-- 查看图片按钮 -->
          <PhotoProvider
            v-if="previewImageUrl"
            :toolbarVisible="false"
            :counterVisible="false"
            :downloadVisible="false"
            :rotateVisible="false"
            :flipVisible="false"
            :zoomVisible="false"
          >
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
                <span class="btn-text">查看图片</span>
              </el-button>
            </PhotoConsumer>
          </PhotoProvider>
        </div>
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
      <!-- AI分析报告标题 -->
      <section class="export-section">
        <h2 class="export-analysis-title">{{ petInfo?.name || '宠物' }}的 {{ dynamicReportTitle }}</h2>
      </section>

      <!-- 宠物档案信息 -->
      <section class="export-section">
        <div class="export-profile-content">
          <!-- 第一行：宠物头像居中 -->
          <div class="export-pet-avatar-section">
            <div class="export-pet-avatar">
              <img
                v-if="petInfo?.avatar_url"
                :src="petInfo.avatar_url"
                :alt="petInfo?.name || '宠物头像'"
                class="export-avatar-image"
                @error="handleAvatarError"
              />
              <div v-else class="export-avatar-placeholder">
                {{ getPetEmoji(petInfo?.type || petInfo?.species) }}
              </div>
            </div>
          </div>

          <!-- 第二行：宠物信息文本居中 -->
          <div class="export-pet-info-section">
            <div class="export-pet-info-summary">
              {{ formatPetInfo(petInfo) }}
            </div>
          </div>

          <!-- 第三行：统计卡片 - 仅在花费分析时显示 -->
          <div v-if="analysisType === 'expense' && statistics" class="export-profile-stats">
            <div class="export-profile-stats-grid">
              <div class="export-profile-stat-card">
                <div class="export-stat-card-icon">💰</div>
                <div class="export-stat-card-label">总花费</div>
                <div class="export-stat-card-value">¥{{ statistics?.range?.total || 0 }}</div>
              </div>
              <div class="export-profile-stat-card">
                <div class="export-stat-card-icon">📊</div>
                <div class="export-stat-card-label">平均花费</div>
                <div class="export-stat-card-value">¥{{ statistics?.range?.avg || 0 }}</div>
              </div>
              <div class="export-profile-stat-card">
                <div class="export-stat-card-icon">📈</div>
                <div class="export-stat-card-label">最高花费</div>
                <div class="export-stat-card-value">¥{{ statistics?.range?.max || 0 }}</div>
              </div>
              <div class="export-profile-stat-card">
                <div class="export-stat-card-icon">🔢</div>
                <div class="export-stat-card-label">消费次数</div>
                <div class="export-stat-card-value">{{ statistics?.count || 0 }}</div>
              </div>
            </div>
          </div>
        </div>
      </section>

      <!-- AI分析内容 -->
      <section class="export-section">
        <!-- 图片导出时不包含思考过程，只显示最终分析结果 -->
        <!-- 使用StreamingMarkdown组件确保Emoji正确渲染 -->
        <StreamingMarkdown
          :initial-text="props.analysisText"
          :streaming="false"
          :show-controls="false"
          :typing-speed="0"
          class="export-markdown-content"
        />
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

    <!-- Prompt查看对话框 -->
    <el-dialog
      v-model="showPromptDialog"
      title="Prompt内容"
      width="600px"
      top="10vh"
      append-to-body
      modal
      :modal-class="'prompt-dialog-modal'"
      :z-index="5000"
      class="prompt-dialog"
    >
      <div v-if="promptData && (promptData.systemPrompt || promptData.userPrompt)" class="prompt-content">
        <el-input
          :model-value="getCombinedPrompt()"
          type="textarea"
          :rows="15"
          readonly
          resize="vertical"
          class="prompt-textarea"
          placeholder="暂无Prompt内容"
        />
      </div>
      <div v-else class="no-prompt">
        <el-empty description="暂无Prompt数据" />
      </div>

      <template #footer>
        <div class="dialog-footer">
          <el-button @click="showPromptDialog = false">关闭</el-button>
          <el-button type="primary" @click="copyPromptToClipboard">
            <el-icon><DocumentCopy /></el-icon>
            复制
          </el-button>
        </div>
      </template>
    </el-dialog>
  </div>
</template>

<script setup>
import { ref, computed, watch, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import {
  Wallet, Calendar, Platform, User, Document, Loading,
  TrendCharts, ScaleToOriginal, Warning, InfoFilled, Apple, Trophy,
  DocumentAdd, Download, DocumentCopy, Picture, View, Cpu, Check, Refresh, Close
} from '@element-plus/icons-vue';
import StreamingMarkdown from '@/components/common/StreamingMarkdown.vue';
import * as htmlToImage from 'html-to-image';
import { PhotoProvider, PhotoConsumer } from 'vue3-photo-preview';
import 'vue3-photo-preview/dist/index.css';
import confetti from 'canvas-confetti';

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
  },
  promptData: {
    type: Object,
    default: () => ({})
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

// Prompt查看相关状态
const showPromptDialog = ref(false);

// 计算属性
const reportDate = computed(() => new Date());
const reportId = computed(() => `RPT-${Date.now().toString(36).toUpperCase()}`);

// 动态标题和emoji
const titleEmoji = computed(() => {
  return props.analysisType === 'expense' ? '💰' : '📊';
});

const dynamicReportTitle = computed(() => {
  return props.analysisType === 'expense' ? 'AI花费分析报告' : 'AI体重分析报告';
});

// 监听statistics变化
watch(() => props.statistics, (newStats) => {
  // 统计数据更新处理
}, { immediate: true });

// 彩带动画状态管理
const hasTriggeredConfetti = ref(false);

// 监听分析文本变化，重新生成时重置彩带动画状态
watch(() => props.analysisText, (newText) => {
  // 如果重新生成（内容被清空），重置标志
  if (!newText) {
    hasTriggeredConfetti.value = false;
  }
});

// 注意：已移除processMarkdownTables函数，现在使用StreamingMarkdown组件的markdown-it渲染器

// 注意：已移除自定义Markdown渲染器，现在使用StreamingMarkdown组件确保Emoji正确渲染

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

// 获取性别简称（公/母）
const getGenderShort = (gender) => {
  const genderMap = {
    'male': '公',
    'female': '母',
    'unknown': '未知性别'
  };
  return genderMap[gender] || '未知性别';
};

// 计算月龄
const calculateAgeInMonths = (birthDate) => {
  if (!birthDate) return null;
  const birth = new Date(birthDate);
  const now = new Date();
  const diffTime = Math.abs(now - birth);
  const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));

  if (diffDays < 30) {
    return Math.max(1, Math.floor(diffDays / 7)); // 不足一个月按周计算，最少1周
  } else {
    return Math.floor(diffDays / 30);
  }
};

// 格式化宠物信息为一行显示
const formatPetInfo = (petInfo) => {
  if (!petInfo) return '宠物信息未知';

  const name = petInfo.name || '未知';
  const ageInMonths = calculateAgeInMonths(petInfo.birth_date);
  const gender = getGenderShort(petInfo.gender);
  const breed = petInfo.species || petInfo.breed || petInfo.type || '未知品种';

  // 构建年龄部分 - 统一显示为月数
  let agePart = '';
  if (ageInMonths !== null && ageInMonths >= 0) {
    if (ageInMonths < 1) {
      agePart = '幼体';
    } else {
      agePart = `${ageInMonths}个月的`;
    }
  } else {
    agePart = '年龄未知的';
  }

  // 构建性别部分
  const genderPart = gender !== '未知性别' ? gender : '';

  // 组合最终格式：名字：年龄+性别+品种+一只
  let result = name + '：';

  // 添加年龄
  result += agePart;

  // 添加性别（如果有）
  if (genderPart) {
    result += genderPart;
  }

  // 添加品种
  result += breed;

  // 添加"一只"
  result += '一只';

  return result;
};

// 获取宠物类型对应的emoji
const getPetEmoji = (type) => {
  const emojiMap = {
    '猫': '🐱',
    '狗': '🐶',
    '鸟': '🐦',
    '鹦鹉': '🦜',
    '玄凤': '🦜',
    '虎皮鹦鹉': '🦜',
    '文鸟': '🐦',
    '兔子': '🐰',
    '仓鼠': '🐹',
    '鱼': '🐠',
    '龟': '🐢',
    '蛇': '🐍',
    '蜥蜴': '🦎',
    '鸭': '🦆',
    '鹅': '🪿',
    '鸡': '🐔'
  };

  // 尝试匹配类型关键词
  for (const [key, emoji] of Object.entries(emojiMap)) {
    if (type && type.includes(key)) {
      return emoji;
    }
  }

  // 默认宠物emoji
  return '🐾';
};

// 处理头像加载错误
const handleAvatarError = (event) => {
  // 头像加载失败时隐藏img元素，让v-else显示默认emoji
  const img = event.target;
  const avatarContainer = img.closest('.pet-avatar, .export-pet-avatar');

  if (avatarContainer) {
    // 隐藏图片元素
    img.style.display = 'none';

    // 创建emoji占位符
    const placeholder = document.createElement('div');
    placeholder.className = img.closest('.export-pet-avatar') ? 'export-avatar-placeholder' : 'avatar-placeholder';
    placeholder.textContent = getPetEmoji(petInfo.value?.type || petInfo.value?.species);

    // 添加占位符
    avatarContainer.appendChild(placeholder);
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

// 查看Prompt
const viewPrompt = () => {
  if (!props.promptData || (!props.promptData.systemPrompt && !props.promptData.userPrompt)) {
    ElMessage.warning('暂无Prompt数据');
    return;
  }
  showPromptDialog.value = true;
};

// 获取合并的Prompt内容
const getCombinedPrompt = () => {
  if (!props.promptData) return '';

  const systemPrompt = props.promptData.systemPrompt || '';
  const userPrompt = props.promptData.userPrompt || '';

  let combined = '';
  if (systemPrompt) {
    combined += `=== 系统Prompt ===\n${systemPrompt}`;
  }
  if (userPrompt) {
    if (combined) combined += '\n\n';
    combined += `=== 用户Prompt ===\n${userPrompt}`;
  }

  return combined;
};

// 复制Prompt到剪贴板
const copyPromptToClipboard = async () => {
  try {
    const combinedPrompt = getCombinedPrompt();
    await navigator.clipboard.writeText(combinedPrompt);
    ElMessage.success('Prompt已复制到剪贴板');
    showPromptDialog.value = false;
  } catch (error) {
    ElMessage.error('复制失败，请手动复制');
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

// 彩带爆开动画
const triggerConfetti = () => {
  // 创建高层级的canvas用于彩带动画
  const createHighZIndexCanvas = () => {
    const canvas = document.createElement('canvas');
    canvas.style.position = 'fixed';
    canvas.style.top = '0';
    canvas.style.left = '0';
    canvas.style.width = '100%';
    canvas.style.height = '100%';
    canvas.style.pointerEvents = 'none';
    canvas.style.zIndex = '10000'; // 确保在对话框之上
    canvas.width = window.innerWidth;
    canvas.height = window.innerHeight;
    document.body.appendChild(canvas);

    // 5秒后移除canvas
    setTimeout(() => {
      if (canvas.parentNode) {
        canvas.parentNode.removeChild(canvas);
      }
    }, 5000);

    return canvas;
  };

  const canvas = createHighZIndexCanvas();
  const myConfetti = confetti.create(canvas, { resize: true });

  // 基础彩带效果
  const basicConfetti = () => {
    myConfetti({
      particleCount: 100,
      spread: 70,
      origin: { y: 0.6 }
    });
  };

  // 左右两侧爆开效果
  const sideConfetti = () => {
    myConfetti({
      particleCount: 50,
      angle: 60,
      spread: 55,
      origin: { x: 0, y: 0.8 }
    });
    myConfetti({
      particleCount: 50,
      angle: 120,
      spread: 55,
      origin: { x: 1, y: 0.8 }
    });
  };

  // 彩虹色彩带
  const rainbowConfetti = () => {
    const colors = ['#ff0000', '#ff8000', '#ffff00', '#80ff00', '#00ff00', '#00ff80', '#00ffff', '#0080ff', '#0000ff', '#8000ff', '#ff00ff', '#ff0080'];
    myConfetti({
      particleCount: 80,
      spread: 60,
      origin: { y: 0.7 },
      colors: colors
    });
  };

  // 执行动画序列
  basicConfetti();
  setTimeout(sideConfetti, 200);
  setTimeout(rainbowConfetti, 400);

  // 额外的小爆炸效果
  setTimeout(() => {
    myConfetti({
      particleCount: 30,
      spread: 40,
      origin: { x: 0.3, y: 0.5 }
    });
  }, 600);

  setTimeout(() => {
    myConfetti({
      particleCount: 30,
      spread: 40,
      origin: { x: 0.7, y: 0.5 }
    });
  }, 800);
};

// 处理分析完成事件（现在不自动触发彩带动画）
const onAnalysisComplete = (text) => {
  // 分析完成事件处理，不自动触发彩带动画
};

// 手动触发彩带动画的方法（供父组件调用）
const triggerConfettiManually = () => {
  if (!hasTriggeredConfetti.value) {
    triggerConfetti();
    hasTriggeredConfetti.value = true;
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

    // 等待DOM更新和Markdown渲染完成
    await nextTick();
    await new Promise(resolve => setTimeout(resolve, 500));

    // 确保Markdown内容已经渲染
    const markdownContent = exportElement.querySelector('.export-markdown-content .markdown-content');
    if (markdownContent && markdownContent.innerHTML.includes('##')) {
      // 如果还包含原始Markdown语法，再等待一下
      await new Promise(resolve => setTimeout(resolve, 300));
    }

    // 获取导出容器的实际内容
    const exportReportElement = exportElement.querySelector('.export-report');

    // 配置导出选项
    const options = {
      quality: 0.95,
      pixelRatio: 2,
      backgroundColor: '#ffffff',
      width: 800, // 固定宽度，确保一致性
      height: exportReportElement.scrollHeight + 40, // 优化高度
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
  exportAsImage,
  triggerConfetti: triggerConfettiManually
});
</script>

<style scoped>
.professional-report {
  max-width: 800px;
  margin: 0 auto;
  background: var(--el-bg-color);
  border-radius: 12px;
  box-shadow: 0 10px 40px rgba(0, 0, 0, 0.15);
  display: block;
  position: relative;
}

/* 报告头部 */
.report-header {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
  padding: 24px;
  display: flex;
  justify-content: center;
  align-items: center;
}

.report-title {
  text-align: center;
}

.report-title h1 {
  margin: 0;
  font-size: 24px;
  font-weight: 600;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
}

.title-icon {
  font-size: 24px;
}

.title-emoji {
  font-size: 24px;
  margin-right: 8px;
}

.clickable-icon {
  cursor: pointer;
  transition: all 0.3s ease;
  border-radius: 4px;
  padding: 4px;
}

.clickable-icon:hover {
  background: rgba(255, 255, 255, 0.2);
  transform: scale(1.1);
}

.report-subtitle {
  font-size: 14px;
  opacity: 0.9;
  margin-top: 4px;
  text-align: center;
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
  margin: 8px 20px 20px 20px; /* 减少顶部边距，保持左右下边距 */
  background: #ffffff;
  border-radius: 12px;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  overflow: hidden;
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
}

/* 第一行：宠物头像区域 */
.pet-avatar-section {
  display: flex;
  justify-content: center;
  align-items: center;
  padding: 20px 20px 12px 20px;
}

/* 宠物头像容器 */
.pet-avatar {
  width: 64px;
  height: 64px;
  border-radius: 50%;
  overflow: hidden;
  background: #ffffff;
  border: 3px solid #e9ecef;
  display: flex;
  align-items: center;
  justify-content: center;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}

/* 头像图片 */
.avatar-image {
  width: 100%;
  height: 100%;
  object-fit: cover;
  border-radius: 50%;
}

/* 头像占位符 */
.avatar-placeholder {
  font-size: 32px;
  line-height: 1;
}

/* 第二行：宠物信息区域 */
.pet-info-section {
  display: flex;
  justify-content: center;
  align-items: center;
  padding: 0 20px 16px 20px;
}

/* 宠物信息文本 */
.pet-info-text {
  font-size: 16px;
  font-weight: 500;
  color: #2c3e50;
  line-height: 1.4;
  letter-spacing: 0.5px;
  text-align: center;
  word-break: break-word;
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
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  background: #fff;
  max-height: 400px; /* 限制分析内容区域的高度 */
  display: flex;
  flex-direction: column;
  overflow: hidden; /* 防止外部滚动 */
}

/* 可滚动的内容主体 */
.analysis-content-body {
  flex: 1;
  overflow-y: auto; /* 添加垂直滚动 */
  overflow-x: hidden;
}

.content-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px 24px;
  background: var(--el-fill-color-extra-light);
  border-bottom: 1px solid var(--el-border-color-lighter);
  font-weight: 600;
  color: #303133;
  position: sticky;
  top: 0;
  z-index: 100;
  overflow: visible;
}

.header-left {
  display: flex;
  align-items: center;
  gap: 8px;
  flex: 1;
  min-width: 0;
  flex-direction: row;
}

.header-left .el-icon {
  font-size: 16px;
  color: #409eff;
  flex-shrink: 0;
}

.header-left span {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
}

.streaming-indicator {
  margin-right: 8px;
  color: #409eff;
  font-size: 14px;
  display: flex;
  align-items: center;
  gap: 4px;
  white-space: nowrap;
}

.copy-actions {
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
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  position: relative;
  overflow: hidden;
}

.action-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}

.action-btn:active {
  transform: translateY(0);
  transition: all 0.1s ease;
}

.action-btn:focus {
  outline: none;
}

/* 按钮类型特定的hover效果 */
.action-btn.el-button--warning:hover {
  box-shadow: 0 4px 12px rgba(230, 162, 60, 0.3);
}

.action-btn.el-button--danger:hover {
  box-shadow: 0 4px 12px rgba(245, 108, 108, 0.3);
}

.action-btn.el-button--success:hover {
  box-shadow: 0 4px 12px rgba(103, 194, 58, 0.3);
}

.action-btn.el-button--primary:hover {
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

.action-btn.el-button--info:hover {
  box-shadow: 0 4px 12px rgba(144, 147, 153, 0.3);
}

/* 按钮图标动画 */
.action-btn .el-icon {
  transition: transform 0.3s ease;
}

.action-btn:hover .el-icon {
  transform: scale(1.1);
}

/* 禁用状态优化 */
.action-btn:disabled {
  transform: none !important;
  box-shadow: none !important;
  opacity: 0.6;
  cursor: not-allowed;
}

.action-btn:disabled:hover {
  transform: none !important;
  box-shadow: none !important;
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

/* 确保分析面板中的标题颜色正确显示 - 最高优先级 */
.analysis-content .streaming-markdown .markdown-content :deep(h1),
.analysis-content .streaming-markdown .markdown-content :deep(h1) * {
  color: #e74c3c !important;
  text-shadow: 0 1px 2px rgba(231, 76, 60, 0.3) !important;
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #e74c3c !important;
  background-clip: unset !important;
}

.analysis-content .streaming-markdown .markdown-content :deep(h2),
.analysis-content .streaming-markdown .markdown-content :deep(h2) * {
  color: #3498db !important;
  text-shadow: 0 1px 2px rgba(52, 152, 219, 0.3) !important;
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #3498db !important;
  background-clip: unset !important;
}

.analysis-content .streaming-markdown .markdown-content :deep(h3),
.analysis-content .streaming-markdown .markdown-content :deep(h3) * {
  color: #27ae60 !important;
  text-shadow: 0 1px 2px rgba(39, 174, 96, 0.3) !important;
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #27ae60 !important;
  background-clip: unset !important;
}

.analysis-content .streaming-markdown .markdown-content :deep(h4),
.analysis-content .streaming-markdown .markdown-content :deep(h4) * {
  color: #9b59b6 !important;
  text-shadow: 0 1px 2px rgba(155, 89, 182, 0.3) !important;
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #9b59b6 !important;
  background-clip: unset !important;
}

.analysis-content .streaming-markdown .markdown-content :deep(h5),
.analysis-content .streaming-markdown .markdown-content :deep(h5) * {
  color: #f39c12 !important;
  text-shadow: 0 1px 2px rgba(243, 156, 18, 0.3) !important;
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #f39c12 !important;
  background-clip: unset !important;
}

.analysis-content .streaming-markdown .markdown-content :deep(h6),
.analysis-content .streaming-markdown .markdown-content :deep(h6) * {
  color: #e67e22 !important;
  text-shadow: 0 1px 2px rgba(230, 126, 34, 0.3) !important;
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #e67e22 !important;
  background-clip: unset !important;
}

.analysis-content .streaming-markdown .markdown-content :deep(strong) {
  color: #e74c3c !important;
  text-shadow: 0 1px 1px rgba(231, 76, 60, 0.2) !important;
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #e74c3c !important;
  background-clip: unset !important;
}

.analysis-content .streaming-markdown .markdown-content :deep(em) {
  color: #8e44ad !important;
  text-shadow: 0 1px 1px rgba(142, 68, 173, 0.2) !important;
  background: none !important;
  -webkit-background-clip: unset !important;
  -webkit-text-fill-color: #8e44ad !important;
  background-clip: unset !important;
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



/* 自定义字体定义 - 导出样式 */
@font-face {
  font-family: 'YouSheYuFeiTeJianKangTi';
  src: url('/YouSheYuFeiTeJianKangTi-2.ttf') format('truetype');
  font-weight: normal;
  font-style: normal;
  font-display: swap;
}

/* 导出容器样式 */
.export-container {
  position: absolute;
  left: -9999px;
  top: 0;
  width: 800px;
  background: white;
  font-family: 'YouSheYuFeiTeJianKangTi', -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Helvetica Neue", Helvetica, Arial, sans-serif;
}

/* 导出容器中的StreamingMarkdown样式 */
.export-container .export-markdown-content {
  font-family: inherit;
  font-size: inherit;
  line-height: inherit;
  color: inherit;
}

.export-container .export-markdown-content :deep(.markdown-content) {
  font-family: inherit;
  font-size: inherit;
  line-height: inherit;
  color: inherit;
}

/* 导出容器中的Markdown标题样式 - 彩色可爱风格 */
.export-container .export-markdown-content :deep(.markdown-content h1) {
  color: #e74c3c !important;
  font-size: 18px !important;
  font-weight: 600 !important;
  margin: 16px 0 8px 0 !important;
  padding-bottom: 4px !important;
  border-bottom: 2px solid #e74c3c !important;
}

.export-container .export-markdown-content :deep(.markdown-content h2) {
  color: #3498db !important;
  font-size: 16px !important;
  font-weight: 600 !important;
  margin: 12px 0 6px 0 !important;
  padding-left: 8px !important;
  border-left: 3px solid #3498db !important;
}

.export-container .export-markdown-content :deep(.markdown-content h3) {
  color: #27ae60 !important;
  font-size: 14px !important;
  font-weight: 600 !important;
  margin: 10px 0 4px 0 !important;
}

.export-container .export-markdown-content :deep(.markdown-content h4) {
  color: #9b59b6 !important;
  font-size: 13px !important;
  font-weight: 600 !important;
  margin: 8px 0 4px 0 !important;
}

.export-container .export-markdown-content :deep(.markdown-content h5) {
  color: #f39c12 !important;
  font-size: 12px !important;
  font-weight: 600 !important;
  margin: 6px 0 3px 0 !important;
}

.export-container .export-markdown-content :deep(.markdown-content h6) {
  color: #e67e22 !important;
  font-size: 11px !important;
  font-weight: 600 !important;
  margin: 6px 0 3px 0 !important;
}

/* 导出容器中的表格样式 */
.export-container .export-markdown-content :deep(.markdown-content table) {
  width: 100% !important;
  border-collapse: collapse !important;
  margin: 8px 0 !important;
  font-size: 12px !important;
}

.export-container .export-markdown-content :deep(.markdown-content th),
.export-container .export-markdown-content :deep(.markdown-content td) {
  border: 1px solid #ddd !important;
  padding: 6px 8px !important;
  text-align: left !important;
}

.export-container .export-markdown-content :deep(.markdown-content th) {
  background: #f8f9fa !important;
  font-weight: 600 !important;
  color: #2c3e50 !important;
}

/* 导出容器中的列表样式 */
.export-container .export-markdown-content :deep(.markdown-content ul),
.export-container .export-markdown-content :deep(.markdown-content ol) {
  margin: 6px 0 !important;
  padding-left: 16px !important;
}

.export-container .export-markdown-content :deep(.markdown-content li) {
  margin: 2px 0 !important;
  color: #2c3e50 !important;
}

/* 导出容器中的段落样式 */
.export-container .export-markdown-content :deep(.markdown-content p) {
  margin: 6px 0 !important;
  color: #2c3e50 !important;
  line-height: 1.4 !important;
}

/* 导出容器中的强调样式 */
.export-container .export-markdown-content :deep(.markdown-content strong) {
  color: #e74c3c !important;
  font-weight: 600 !important;
}

.export-container .export-markdown-content :deep(.markdown-content em) {
  color: #8e44ad !important;
  font-style: italic !important;
}

/* 导出容器中的新增格式支持 */
.export-container .export-markdown-content :deep(.markdown-content u) {
  color: #16a085 !important;
  text-decoration: underline !important;
  text-decoration-color: #16a085 !important;
  text-decoration-thickness: 1px !important;
  text-underline-offset: 1px !important;
}

.export-container .export-markdown-content :deep(.markdown-content del),
.export-container .export-markdown-content :deep(.markdown-content s) {
  color: #95a5a6 !important;
  text-decoration: line-through !important;
  text-decoration-color: #e74c3c !important;
  text-decoration-thickness: 1px !important;
}

.export-container .export-markdown-content :deep(.markdown-content mark) {
  background: #f1c40f !important;
  color: #2c3e50 !important;
  padding: 1px 2px !important;
  border-radius: 2px !important;
  font-weight: 500 !important;
}

.export-report {
  width: 800px !important;
  padding: 20px !important;
  background: white !important;
  color: #2c3e50 !important;
  line-height: 1.4 !important;
  font-size: 13px !important;
  font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Helvetica Neue", Helvetica, Arial, sans-serif !important;
}

.export-section {
  margin-bottom: 16px !important;
}

.export-section:first-child {
  margin-top: 0 !important;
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

/* 导出版本分析报告标题样式 */
.export-analysis-title::before {
  content: "💰 ";
  margin-right: 4px;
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
  padding: 12px;
  border-radius: 6px;
  border: 1px solid #dee2e6;
  box-shadow: 0 1px 2px rgba(0,0,0,0.05);
}

/* 导出版本第一行：宠物头像区域 */
.export-pet-avatar-section {
  display: flex;
  justify-content: center;
  align-items: center;
  margin-bottom: 8px;
}

/* 导出版本宠物头像 */
.export-pet-avatar {
  width: 48px;
  height: 48px;
  border-radius: 50%;
  overflow: hidden;
  background: #ffffff;
  border: 2px solid #e9ecef;
  display: flex;
  align-items: center;
  justify-content: center;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
}

/* 导出版本头像图片 */
.export-avatar-image {
  width: 100%;
  height: 100%;
  object-fit: cover;
  border-radius: 50%;
}

/* 导出版本头像占位符 */
.export-avatar-placeholder {
  font-size: 24px;
  line-height: 1;
}

/* 导出版本第二行：宠物信息区域 */
.export-pet-info-section {
  display: flex;
  justify-content: center;
  align-items: center;
  margin-bottom: 10px;
}

/* 导出版本的统一格式宠物信息显示 */
.export-pet-info-summary {
  font-size: 14px;
  font-weight: 500;
  color: #2c3e50;
  line-height: 1.3;
  letter-spacing: 0.3px;
  text-align: center;
  word-break: break-word;
}

/* 导出版本第三行：统计卡片区域 */
.export-profile-stats {
  margin-top: 0;
}

.export-profile-stats-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 6px;
}

.export-profile-stat-card {
  background: #ffffff;
  border: 1px solid #e9ecef;
  border-radius: 4px;
  padding: 6px 4px;
  text-align: center !important;
  box-shadow: 0 1px 3px rgba(0, 0, 0, 0.1);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
}

.export-stat-card-icon {
  font-size: 16px;
  margin-bottom: 2px;
  text-align: center;
}

.export-stat-card-label {
  font-size: 10px;
  color: #6c757d;
  margin-bottom: 2px;
  font-weight: 500;
  text-align: center;
  width: 100%;
}

.export-stat-card-value {
  font-size: 12px;
  font-weight: 600;
  color: #2c3e50;
  text-align: center;
  width: 100%;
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
  flex-direction: column;
  gap: 16px;
  padding: 20px;
  margin-top: 20px;
  border-top: 1px solid var(--el-border-color-lighter);
  background: var(--el-bg-color);
  position: relative;
  z-index: 10;
}

/* 按钮行布局 */
.action-row {
  display: flex;
  justify-content: center;
  gap: 8px;
  flex-wrap: wrap;
}

/* 操作按钮统一样式 */
.action-btn {
  min-width: 100px;
  flex: 1 1 auto;
  max-width: 140px;
  transition: all 0.3s ease;
}

/* 按钮文本样式 */
.btn-text {
  margin-left: 4px;
  transition: all 0.3s ease;
}

/* 中等屏幕适配 - 文本开始缩小 */
@media (max-width: 1024px) and (min-width: 769px) {
  .action-btn {
    min-width: 90px;
    max-width: 120px;
    font-size: 14px;
  }

  .btn-text {
    font-size: 13px;
  }

  .action-row {
    gap: 6px;
  }
}

/* 小屏幕适配 - 文本进一步缩小 */
@media (max-width: 768px) and (min-width: 481px) {
  .action-btn {
    min-width: 70px;
    max-width: 100px;
    font-size: 13px;
  }

  .btn-text {
    font-size: 12px;
  }

  .action-row {
    gap: 6px;
  }
}

/* 小屏幕适配 */
@media (max-width: 768px) and (min-width: 481px) {
  .footer-actions {
    padding: 16px 12px;
  }

  .secondary-action {
    min-width: 100px;
    width: 100px;
    flex: 0 0 100px;
    font-size: 13px;
    padding: 0 8px;
  }

  .secondary-row {
    gap: 6px;
  }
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

/* Prompt对话框样式 */
:deep(.prompt-dialog) {
  z-index: 5000 !important;
}

:deep(.prompt-dialog .el-dialog) {
  z-index: 5000 !important;
}

:deep(.prompt-dialog .el-dialog__wrapper) {
  z-index: 5000 !important;
}

:deep(.prompt-dialog .el-overlay) {
  z-index: 5000 !important;
}

/* 全局确保prompt对话框在最顶层 */
:global(.el-dialog__wrapper.prompt-dialog) {
  z-index: 5000 !important;
}

:global(.prompt-dialog-modal) {
  z-index: 4999 !important;
  background: rgba(0, 0, 0, 0.5) !important;
}

.prompt-dialog .el-dialog__body {
  padding: 20px;
}

/* Prompt内容容器样式已移除，使用默认样式 */

.prompt-textarea {
  font-family: 'Courier New', monospace;
  font-size: 13px;
  line-height: 1.5;
}

.prompt-textarea :deep(.el-textarea__inner) {
  background: #ffffff;
  border: 1px solid #dcdfe6;
  border-radius: 6px;
  padding: 16px;
  min-height: 450px;
  resize: vertical;
}

.no-prompt {
  text-align: center;
  padding: 40px 20px;
}

.dialog-footer {
  display: flex;
  justify-content: center;
  gap: 12px;
}

.header-actions {
  display: flex;
  align-items: center;
  gap: 4px;
  flex-shrink: 0;
  margin-left: auto;
  position: relative;
  z-index: 1000;
}

@media (max-width: 768px) {
  .professional-report {
    margin: 0; /* 移除外边距 */
    border-radius: 8px 8px 0 0; /* 只保留顶部圆角 */
  }

  .report-header {
    flex-direction: column;
    gap: 12px; /* 减少间距 */
    padding: 16px; /* 减少内边距 */
  }

  .pet-profile-card {
    margin: 4px 10px 10px 10px; /* 减少顶部边距，保持左右下边距 */
  }

  /* 移动端头像区域 */
  .pet-avatar-section {
    padding: 16px 16px 10px 16px;
  }

  /* 移动端头像 */
  .pet-avatar {
    width: 56px;
    height: 56px;
    border-width: 2px;
  }

  .avatar-placeholder {
    font-size: 28px;
  }

  /* 移动端宠物信息区域 */
  .pet-info-section {
    padding: 0 16px 12px 16px;
  }

  /* 移动端宠物信息文本 */
  .pet-info-text {
    font-size: 14px;
    line-height: 1.3;
  }

  /* 移动端统计卡片区域 */
  .profile-stats {
    padding: 0 16px 16px 16px;
  }

  /* 移动端导出版本样式 */
  .export-pet-avatar-section {
    margin-bottom: 6px;
  }

  .export-pet-avatar {
    width: 40px;
    height: 40px;
    border-width: 1px;
  }

  .export-avatar-placeholder {
    font-size: 20px;
  }

  .export-pet-info-section {
    margin-bottom: 8px;
  }

  .export-pet-info-summary {
    font-size: 12px;
    line-height: 1.3;
  }

  .export-profile-stats-grid {
    grid-template-columns: repeat(2, 1fr);
    gap: 4px;
  }

  .export-profile-stat-card {
    padding: 4px 2px;
  }

  .export-stat-card-icon {
    font-size: 14px;
  }

  .export-stat-card-label {
    font-size: 9px;
  }

  .export-stat-card-value {
    font-size: 11px;
  }

  /* 移动端宠物信息区域 */
  .pet-info-section {
    padding: 12px 16px;
    gap: 12px;
  }

  /* 移动端头像 */
  .pet-avatar {
    width: 48px;
    height: 48px;
  }

  .avatar-placeholder {
    font-size: 24px;
  }

  /* 移动端宠物信息文本 */
  .pet-info-text {
    font-size: 14px;
    line-height: 1.3;
  }

  .export-pet-info-summary {
    font-size: 12px;
    padding: 6px 10px;
    line-height: 1.3;
  }

  .analysis-content {
    margin: 10px; /* 减少边距 */
    max-height: 300px; /* 移动端稍微减少高度 */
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
    gap: 12px;
    padding: 16px;
  }

  /* 移动端按钮行布局 */
  .action-row {
    gap: 6px;
    flex-wrap: wrap;
  }

  /* 移动端按钮样式 - 文本继续缩小 */
  .action-btn {
    flex: 1;
    height: 40px;
    font-size: 12px;
    padding: 0 6px;
    min-width: 0;
    white-space: nowrap;
  }

  .btn-text {
    font-size: 11px;
  }

  /* 超小屏幕时 - 只显示图标 */
  @media (max-width: 480px) {
    .action-btn {
      font-size: 12px;
      padding: 0 4px;
      height: 38px;
      min-width: 38px;
      max-width: 38px;
      flex: 0 0 38px;
    }

    .btn-text {
      display: none; /* 隐藏文本，只显示图标 */
    }

    .action-row {
      gap: 4px;
      justify-content: center;
    }
  }

  /* 极小屏幕时 - 图标更紧凑 */
  @media (max-width: 360px) {
    .action-btn {
      height: 36px;
      min-width: 36px;
      max-width: 36px;
      flex: 0 0 36px;
      padding: 0 2px;
    }

    .action-row {
      gap: 3px;
    }
  }

  .stats-grid {
    grid-template-columns: 1fr 1fr !important;
  }

  .export-stats-grid {
    grid-template-columns: 1fr 1fr !important;
  }

  .profile-stats-grid {
    display: grid !important;
    grid-template-columns: repeat(4, 1fr);
    gap: 4px;
  }

  .profile-stat-card {
    padding: 6px 8px;
    min-height: 36px;
    gap: 4px;
  }

  /* 中等宽度：显示图标+数值 */
  .stat-card-label {
    display: none;
  }

  .export-profile-stats-grid {
    grid-template-columns: repeat(2, 1fr) !important;
    gap: 2px;
  }
}

/* 更小宽度：只显示图标 */
@media (max-width: 400px) {
  .profile-stat-card {
    padding: 4px;
    min-height: 32px;
    justify-content: center;
  }

  .stat-card-label,
  .stat-card-value {
    display: none;
  }

  .stat-card-icon {
    width: 20px;
    height: 20px;
    font-size: 14px;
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

.stat-card-label {
  font-size: 11px;
  color: #6c757d;
  font-weight: 500;
  flex-shrink: 0;
  margin-right: 4px;
}

.stat-card-value {
  font-size: 14px;
  font-weight: 600;
  color: #2c3e50;
  flex-shrink: 0;
}

/* 中等宽度响应式：显示图标+标题+数值 */
@media (max-width: 600px) and (min-width: 401px) {
  .pet-avatar-section {
    padding: 14px 16px 8px 16px;
  }

  .pet-avatar {
    width: 52px;
    height: 52px;
  }

  .avatar-placeholder {
    font-size: 26px;
  }

  .pet-info-section {
    padding: 0 16px 10px 16px;
  }

  .pet-info-text {
    font-size: 15px;
  }

  .profile-stats {
    padding: 0 16px 14px 16px;
  }

  .profile-stats-grid {
    gap: 6px;
  }

  .profile-stat-card {
    padding: 6px 8px;
    gap: 6px;
  }

  .stat-card-label {
    font-size: 10px;
  }

  .stat-card-value {
    font-size: 12px;
  }

  .stat-card-icon {
    width: 20px;
    height: 20px;
    font-size: 14px;
  }
}

/* 第三行：统计卡片区域 */
.profile-stats {
  padding: 0 20px 20px 20px;
}

.profile-stats-grid {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 8px;
}

.profile-stat-card {
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  border: 1px solid #dee2e6;
  border-radius: 8px;
  padding: 8px 12px;
  display: flex;
  align-items: center;
  gap: 8px;
  transition: all 0.3s ease;
  min-height: 44px;
  white-space: nowrap;
  overflow: hidden;
}

.profile-stat-card:hover {
  transform: translateY(-1px);
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
  border-color: #409EFF;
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

/* Prompt对话框样式 - 卡片风格 */
.prompt-dialog {
  :deep(.el-dialog) {
    border-radius: 12px;
    box-shadow: 0 8px 32px rgba(0, 0, 0, 0.12);
    border: 1px solid #e4e7ed;
  }

  :deep(.el-dialog__header) {
    padding: 16px 20px 12px;
    border-bottom: 1px solid #f0f0f0;

    .el-dialog__title {
      font-size: 16px;
      font-weight: 600;
      color: #303133;
    }
  }

  :deep(.el-dialog__body) {
    padding: 16px 20px;
  }

  :deep(.el-dialog__footer) {
    padding: 12px 20px 16px;
    border-top: 1px solid #f0f0f0;
  }

  .prompt-content {
    height: 350px;
  }

  .prompt-textarea {
    height: 100%;

    :deep(.el-textarea__inner) {
      height: 350px !important;
      min-height: 350px !important;
      max-height: 350px !important;
      padding: 12px;
      font-family: 'Courier New', monospace;
      font-size: 12px;
      line-height: 1.4;
      resize: none;
      border: 1px solid #e4e7ed;
      border-radius: 6px;
      background: #fafafa;
    }
  }

  .no-prompt {
    height: 150px;
    display: flex;
    align-items: center;
    justify-content: center;
  }

  .dialog-footer {
    display: flex;
    justify-content: flex-end;
    gap: 8px;

    .el-button {
      padding: 8px 16px;
      font-size: 14px;
    }
  }
}

/* vue3-photo-preview 完全隐藏工具栏样式 */
:deep(.PhotoSlider) {
  z-index: 9999 !important;
}

/* 隐藏所有工具栏相关元素 */
:deep(.PhotoSlider__toolbarLeft),
:deep(.PhotoSlider__toolbarRight),
:deep(.PhotoSlider__toolbar),
:deep(.PhotoSlider__toolbarItem),
:deep(.PhotoSlider__Counter),
:deep(.PhotoSlider__BannerWrap) {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
}

/* 隐藏所有工具栏按钮 */
:deep(.PhotoSlider__toolbarLeft *),
:deep(.PhotoSlider__toolbarRight *) {
  display: none !important;
  visibility: hidden !important;
}

/* 保留关闭按钮，但简化样式 */
:deep(.PhotoSlider__CloseButton) {
  z-index: 10000 !important;
  background: rgba(0, 0, 0, 0.6) !important;
  border-radius: 50% !important;
  width: 40px !important;
  height: 40px !important;
  display: flex !important;
  align-items: center !important;
  justify-content: center !important;
  top: 20px !important;
  right: 20px !important;
  transition: all 0.3s ease !important;
  visibility: visible !important;
  opacity: 1 !important;
}

:deep(.PhotoSlider__CloseButton:hover) {
  background: rgba(0, 0, 0, 0.8) !important;
  transform: scale(1.1) !important;
}

/* 确保图片居中显示 */
:deep(.PhotoSlider__PhotoBox) {
  display: flex !important;
  align-items: center !important;
  justify-content: center !important;
}

/* 强制隐藏所有可能的工具栏元素 */
:deep(.PhotoSlider [class*="toolbar"]),
:deep(.PhotoSlider [class*="Toolbar"]) {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
}

</style>

<!-- 全局样式，确保工具栏完全隐藏 -->
<style>
/* 全局隐藏vue3-photo-preview工具栏 */
.PhotoSlider__toolbarLeft,
.PhotoSlider__toolbarRight,
.PhotoSlider__toolbar,
.PhotoSlider__toolbarItem,
.PhotoSlider__Counter,
.PhotoSlider__BannerWrap {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
}

/* 隐藏所有工具栏按钮 */
.PhotoSlider__toolbarLeft *,
.PhotoSlider__toolbarRight * {
  display: none !important;
  visibility: hidden !important;
  pointer-events: none !important;
}

/* 保留关闭按钮 */
.PhotoSlider__CloseButton {
  display: flex !important;
  visibility: visible !important;
  opacity: 1 !important;
  pointer-events: auto !important;
}

/* 强制隐藏所有可能的工具栏元素 */
.PhotoSlider [class*="toolbar"],
.PhotoSlider [class*="Toolbar"] {
  display: none !important;
  visibility: hidden !important;
  opacity: 0 !important;
  pointer-events: none !important;
}
</style>
