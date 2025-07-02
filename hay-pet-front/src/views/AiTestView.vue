<template>
  <div class="ai-test-view">
    <PageHeaderBar
      title="AI功能测试"
      subtitle="测试ModelFusion集成和AI总结功能"
    />

    <div class="test-container">
      <el-row :gutter="24">
        <el-col :span="24">
          <!-- 配置状态 -->
          <el-card class="status-card" shadow="hover">
            <template #header>
              <h3>当前配置状态</h3>
            </template>
            
            <el-descriptions :column="2" border>
              <el-descriptions-item label="AI模式">
                {{ aiMode }}
              </el-descriptions-item>
              <el-descriptions-item label="云端提供商">
                {{ cloudProvider }}
              </el-descriptions-item>
              <el-descriptions-item label="配置状态">
                <el-tag :type="isConfigured ? 'success' : 'danger'">
                  {{ isConfigured ? '已配置' : '未配置' }}
                </el-tag>
              </el-descriptions-item>
              <el-descriptions-item label="ModelFusion支持">
                <el-tag :type="isModelFusionSupported ? 'success' : 'warning'">
                  {{ isModelFusionSupported ? '支持' : '不支持' }}
                </el-tag>
              </el-descriptions-item>
            </el-descriptions>
          </el-card>

          <!-- 测试区域 -->
          <el-card class="test-card" shadow="hover">
            <template #header>
              <h3>AI总结测试</h3>
            </template>
            
            <div class="test-content">
              <!-- 输入文本 -->
              <el-form :model="testForm" label-width="100px">
                <el-form-item label="测试文本">
                  <el-input
                    v-model="testForm.text"
                    type="textarea"
                    :rows="6"
                    placeholder="输入要总结的文本..."
                  />
                </el-form-item>
                
                <el-form-item label="总结模式">
                  <el-select v-model="testForm.mode" style="width: 200px">
                    <el-option label="默认总结" value="default" />
                    <el-option label="简要总结" value="brief" />
                    <el-option label="详细总结" value="detailed" />
                  </el-select>
                </el-form-item>
                
                <el-form-item>
                  <el-button 
                    type="primary" 
                    @click="testSummary"
                    :loading="testing"
                    :disabled="!testForm.text.trim()"
                  >
                    开始测试
                  </el-button>
                  
                  <el-button @click="testConfig">
                    测试配置
                  </el-button>
                  
                  <el-button @click="clearResults">
                    清空结果
                  </el-button>
                </el-form-item>
              </el-form>

              <!-- 结果显示 -->
              <div v-if="testResult" class="result-section">
                <h4>测试结果</h4>
                <el-alert
                  :title="testResult.success ? '测试成功' : '测试失败'"
                  :type="testResult.success ? 'success' : 'error'"
                  :description="testResult.message"
                  show-icon
                  :closable="false"
                />
                
                <div v-if="testResult.success && testResult.data" class="result-data">
                  <h5>总结内容：</h5>
                  <div class="summary-content">
                    {{ testResult.data }}
                  </div>
                  
                  <div class="result-meta">
                    <el-tag size="small">{{ testResult.provider }}</el-tag>
                    <span class="timestamp">{{ testResult.timestamp }}</span>
                  </div>
                </div>
              </div>

              <!-- 错误详情 -->
              <div v-if="testResult && !testResult.success && testResult.error" class="error-section">
                <h4>错误详情</h4>
                <el-alert
                  title="详细错误信息"
                  type="error"
                  :description="testResult.error"
                  show-icon
                  :closable="false"
                />
              </div>
            </div>
          </el-card>

          <!-- 支持的提供商 -->
          <el-card class="providers-card" shadow="hover">
            <template #header>
              <h3>支持的AI提供商</h3>
            </template>
            
            <div class="providers-list">
              <div 
                v-for="provider in supportedProviders" 
                :key="provider.id"
                class="provider-item"
              >
                <div class="provider-info">
                  <h4>{{ provider.name }}</h4>
                  <p>{{ provider.description }}</p>
                </div>
                <div class="provider-status">
                  <el-tag 
                    :type="provider.supported ? 'success' : 'warning'"
                    size="small"
                  >
                    {{ provider.service || (provider.supported ? '支持' : '不支持') }}
                  </el-tag>
                  <span v-if="!provider.supported" class="reason">
                    {{ provider.reason }}
                  </span>
                </div>
              </div>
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
import PageHeaderBar from '@/components/common/PageHeaderBar.vue';
import { globalSettings } from '@/utils/settings';
import dayjs from 'dayjs';

// 响应式数据
const testing = ref(false);
const testForm = ref({
  text: '人工智能（AI）是计算机科学的一个分支，它试图理解智能的实质，并生产出一种新的能以人类智能相似的方式做出反应的智能机器。该领域的研究包括机器人、语言识别、图像识别、自然语言处理和专家系统等。AI的发展历程可以追溯到20世纪50年代，经历了多次起伏。近年来，随着大数据、云计算和深度学习技术的发展，AI迎来了新的发展机遇。',
  mode: 'default'
});
const testResult = ref(null);
const supportedProviders = ref([]);

// 计算属性
const aiMode = computed(() => globalSettings.aiConfig?.mode || 'webllm');
const cloudProvider = computed(() => globalSettings.aiConfig?.cloud?.provider || 'openai');

const isConfigured = computed(() => {
  if (aiMode.value === 'webllm') {
    return true;
  } else {
    const cloudConfig = globalSettings.aiConfig?.cloud;
    const provider = cloudConfig?.provider;
    const config = cloudConfig?.[provider];
    return config && config.apiKey && config.apiKey.trim();
  }
});

const isModelFusionSupported = computed(() => {
  const supportedProviders = ['openai', 'claude'];
  return supportedProviders.includes(cloudProvider.value);
});

// 方法
const testSummary = async () => {
  if (!testForm.value.text.trim()) {
    ElMessage.warning('请输入测试文本');
    return;
  }

  testing.value = true;
  testResult.value = null;

  try {
    // 动态导入混合AI服务
    const { hybridAIService } = await import('@/services/hybridAiService');
    
    // 获取模板
    const templates = {
      default: '请总结以下内容：\n\n{text}',
      brief: '请用一句话总结：\n\n{text}',
      detailed: '请详细总结以下内容，包括要点和关键信息：\n\n{text}'
    };
    
    const template = templates[testForm.value.mode];
    
    // 执行总结
    const result = await hybridAIService.summarize(testForm.value.text, {
      template: template
    });
    
    const providerInfo = hybridAIService.getCurrentProviderInfo();
    
    testResult.value = {
      success: true,
      message: '总结完成',
      data: result,
      provider: `${providerInfo.service} (${providerInfo.provider})`,
      timestamp: dayjs().format('YYYY-MM-DD HH:mm:ss')
    };
    
    ElMessage.success('测试成功！');
  } catch (error) {
    console.error('测试失败:', error);
    testResult.value = {
      success: false,
      message: '测试失败',
      error: error.message,
      timestamp: dayjs().format('YYYY-MM-DD HH:mm:ss')
    };
    ElMessage.error(`测试失败: ${error.message}`);
  } finally {
    testing.value = false;
  }
};

const testConfig = async () => {
  try {
    const { hybridAIService } = await import('@/services/hybridAiService');
    const result = await hybridAIService.testCurrentConfig();
    
    if (result.success) {
      ElMessage.success(`配置测试成功！使用${result.provider.service}`);
    } else {
      ElMessage.error(`配置测试失败: ${result.error}`);
    }
  } catch (error) {
    ElMessage.error(`测试失败: ${error.message}`);
  }
};

const clearResults = () => {
  testResult.value = null;
  ElMessage.info('结果已清空');
};

const loadSupportedProviders = async () => {
  try {
    const { hybridAIService } = await import('@/services/hybridAiService');
    supportedProviders.value = hybridAIService.getSupportedProviders();
  } catch (error) {
    console.error('加载支持的提供商失败:', error);
  }
};

// 生命周期
onMounted(() => {
  loadSupportedProviders();
});
</script>

<style scoped>
.ai-test-view {
  padding: 0;
}

.test-container {
  padding: 24px;
}

.status-card,
.test-card,
.providers-card {
  margin-bottom: 24px;
}

.result-section {
  margin-top: 24px;
  padding-top: 24px;
  border-top: 1px solid #e4e7ed;
}

.result-data {
  margin-top: 16px;
}

.summary-content {
  background: #f8f9fa;
  padding: 16px;
  border-radius: 6px;
  margin: 12px 0;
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

.error-section {
  margin-top: 24px;
  padding-top: 24px;
  border-top: 1px solid #e4e7ed;
}

.providers-list {
  display: grid;
  gap: 16px;
}

.provider-item {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px;
  border: 1px solid #e4e7ed;
  border-radius: 8px;
  background: #fafafa;
}

.provider-info h4 {
  margin: 0 0 4px 0;
  font-size: 16px;
  color: #303133;
}

.provider-info p {
  margin: 0;
  font-size: 14px;
  color: #606266;
}

.provider-status {
  display: flex;
  flex-direction: column;
  align-items: flex-end;
  gap: 4px;
}

.reason {
  font-size: 12px;
  color: #909399;
}
</style>
