<template>
  <div class="ai-summary-view">
    <!-- 页面标题栏 -->
    <PageHeaderBar
      title="AI智能总结"
      subtitle="使用AI技术快速总结文本内容"
    />

    <!-- 主要内容 -->
    <div class="summary-container">
      <el-row :gutter="24">
        <!-- 左侧：AI总结面板 -->
        <el-col :xs="24" :lg="16">
          <AiSummaryPanel />
        </el-col>
        
        <!-- 右侧：功能说明和状态 -->
        <el-col :xs="24" :lg="8">
          <!-- 功能介绍卡片 -->
          <el-card class="info-card" shadow="hover">
            <template #header>
              <div class="card-header">
                <el-icon><InfoFilled /></el-icon>
                <span>功能介绍</span>
              </div>
            </template>
            
            <div class="info-content">
              <div class="feature-item">
                <el-icon class="feature-icon"><MagicStick /></el-icon>
                <div class="feature-text">
                  <h4>智能总结</h4>
                  <p>支持多种总结模式，快速提取文本要点</p>
                </div>
              </div>
              
              <div class="feature-item">
                <el-icon class="feature-icon"><Connection /></el-icon>
                <div class="feature-text">
                  <h4>多API支持</h4>
                  <p>支持OpenAI、Claude、智谱AI等多种AI服务</p>
                </div>
              </div>
              
              <div class="feature-item">
                <el-icon class="feature-icon"><Lock /></el-icon>
                <div class="feature-text">
                  <h4>隐私保护</h4>
                  <p>支持本地WebLLM模式，数据不离开设备</p>
                </div>
              </div>
              
              <div class="feature-item">
                <el-icon class="feature-icon"><EditPen /></el-icon>
                <div class="feature-text">
                  <h4>自定义Prompt</h4>
                  <p>可自定义总结提示词，满足不同需求</p>
                </div>
              </div>
            </div>
          </el-card>

          <!-- 当前配置状态 -->
          <el-card class="status-card" shadow="hover">
            <template #header>
              <div class="card-header">
                <el-icon><Setting /></el-icon>
                <span>当前配置</span>
              </div>
            </template>
            
            <div class="status-content">
              <el-descriptions :column="1" size="small">
                <el-descriptions-item label="AI模式">
                  <el-tag :type="aiMode === 'webllm' ? 'success' : 'primary'">
                    {{ aiMode === 'webllm' ? '本地模式' : '云端模式' }}
                  </el-tag>
                </el-descriptions-item>
                
                <el-descriptions-item v-if="aiMode === 'cloud'" label="API提供商">
                  <el-tag type="info">{{ currentProvider }}</el-tag>
                </el-descriptions-item>
                
                <el-descriptions-item v-if="aiMode === 'webllm'" label="本地模型">
                  <el-tag type="success">{{ currentModel }}</el-tag>
                </el-descriptions-item>
                
                <el-descriptions-item label="配置状态">
                  <el-tag :type="isConfigured ? 'success' : 'warning'">
                    {{ isConfigured ? '已配置' : '未配置' }}
                  </el-tag>
                </el-descriptions-item>
              </el-descriptions>
              
              <div class="status-actions">
                <el-button 
                  size="small" 
                  type="primary" 
                  @click="$router.push('/settings')"
                  v-if="!isConfigured"
                >
                  前往配置
                </el-button>
                
                <el-button 
                  size="small" 
                  @click="refreshStatus"
                  :loading="refreshing"
                >
                  <el-icon><Refresh /></el-icon>
                  刷新状态
                </el-button>
              </div>
            </div>
          </el-card>

          <!-- 使用提示 -->
          <el-card class="tips-card" shadow="hover">
            <template #header>
              <div class="card-header">
                <el-icon><QuestionFilled /></el-icon>
                <span>使用提示</span>
              </div>
            </template>
            
            <div class="tips-content">
              <el-alert
                title="总结技巧"
                type="info"
                :closable="false"
                show-icon
              >
                <ul class="tips-list">
                  <li>文本长度建议在100-5000字之间</li>
                  <li>选择合适的总结模式以获得最佳效果</li>
                  <li>可以在设置中自定义总结提示词</li>
                  <li>支持复制和导出总结结果</li>
                </ul>
              </el-alert>
            </div>
          </el-card>
        </el-col>
      </el-row>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted } from 'vue';
import { ElMessage } from 'element-plus';
import { 
  InfoFilled, MagicStick, Connection, Lock, EditPen, 
  Setting, Refresh, QuestionFilled 
} from '@element-plus/icons-vue';
import PageHeaderBar from '@/components/common/PageHeaderBar.vue';
import AiSummaryPanel from '@/components/ai/AiSummaryPanel.vue';
import { globalSettings } from '@/utils/settings';

// 响应式数据
const refreshing = ref(false);

// 计算属性
const aiMode = computed(() => globalSettings.aiConfig?.mode || 'webllm');

const currentProvider = computed(() => {
  const provider = globalSettings.aiConfig?.cloud?.provider || 'openai';
  const providerNames = {
    openai: 'OpenAI',
    claude: 'Claude',
    zhipu: '智谱AI',
    tongyi: '通义千问',
    cohere: 'Cohere',
    mistral: 'Mistral AI',
    volcengine: '火山方舟',
    deepseek: 'DeepSeek'
  };
  return providerNames[provider] || provider;
});

const currentModel = computed(() => {
  return globalSettings.aiConfig?.webllm?.model || 'phi-3-mini';
});

const isConfigured = computed(() => {
  if (aiMode.value === 'webllm') {
    return true; // WebLLM模式默认认为已配置
  } else {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    const provider = cloudConfig?.provider;
    const config = cloudConfig?.[provider];
    return config && config.apiKey && config.apiKey.trim();
  }
});

// 方法
const refreshStatus = async () => {
  refreshing.value = true;

  try {
    // 重新初始化AI服务
    const { simpleAIService } = await import('@/services/simpleAiService');
    await simpleAIService.initialize();
    ElMessage.success('状态已刷新');
  } catch (error) {
    ElMessage.error('刷新失败');
  } finally {
    refreshing.value = false;
  }
};

// 生命周期
onMounted(() => {
  console.log('AI总结页面已加载');
});
</script>

<style scoped>
.ai-summary-view {
  padding: 0;
}

.summary-container {
  padding: 24px;
}

.info-card,
.status-card,
.tips-card {
  margin-bottom: 24px;
}

.card-header {
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 600;
  color: #303133;
}

.info-content {
  padding: 0;
}

.feature-item {
  display: flex;
  align-items: flex-start;
  gap: 12px;
  margin-bottom: 20px;
}

.feature-item:last-child {
  margin-bottom: 0;
}

.feature-icon {
  font-size: 20px;
  color: #409eff;
  margin-top: 2px;
  flex-shrink: 0;
}

.feature-text h4 {
  margin: 0 0 4px 0;
  font-size: 14px;
  font-weight: 600;
  color: #303133;
}

.feature-text p {
  margin: 0;
  font-size: 13px;
  color: #606266;
  line-height: 1.4;
}

.status-content {
  padding: 0;
}

.status-actions {
  margin-top: 16px;
  display: flex;
  gap: 8px;
}

.tips-content {
  padding: 0;
}

.tips-list {
  margin: 8px 0 0 0;
  padding-left: 16px;
}

.tips-list li {
  margin-bottom: 4px;
  font-size: 13px;
  color: #606266;
}

.tips-list li:last-child {
  margin-bottom: 0;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .summary-container {
    padding: 16px;
  }
  
  .info-card,
  .status-card,
  .tips-card {
    margin-bottom: 16px;
  }
}
</style>
