<template>
  <div class="test-page">
    <h1>图片导出功能测试</h1>
    
    <el-button type="primary" @click="showTestReport = true">
      显示测试报告
    </el-button>

    <el-button type="success" @click="simulateStreaming" :loading="isStreaming">
      模拟流式生成
    </el-button>

    <!-- 测试报告对话框 -->
    <el-dialog
      v-model="showTestReport"
      title="AI分析报告测试"
      width="900px"
      :close-on-click-modal="false"
    >
      <ProfessionalAnalysisReport
        :pet-info="testPetInfo"
        :analysis-text="isStreaming ? streamingText : testAnalysisText"
        :metadata="testMetadata"
        :is-streaming="isStreaming"
        :saving-report="false"
        @close="showTestReport = false"
        @save="handleSave"
        @export="handleExport"
      />
    </el-dialog>
  </div>
</template>

<script setup>
import { ref } from 'vue';
import { ElMessage } from 'element-plus';
import ProfessionalAnalysisReport from '@/components/ai/ProfessionalAnalysisReport.vue';

const showTestReport = ref(false);
const isStreaming = ref(false);
const streamingText = ref('');

// 测试数据
const testPetInfo = ref({
  name: '小白',
  species: '金毛犬',
  birth_date: '2022-01-15'
});

const testAnalysisText = ref(`# 🐾 AI智能健康分析报告

## 📊 体重趋势分析

根据最近的体重记录分析，**小白**的体重变化呈现以下特点：

### 主要发现
- **当前体重**: 5.2kg
- **体重趋势**: 稳定增长
- **健康评分**: 85/100

### 详细分析

#### 1. 体重变化趋势
小白的体重在过去3个月内保持稳定增长，这对于幼犬来说是**正常且健康**的表现。

#### 2. 营养状况评估
- ✅ **营养充足**: 体重增长曲线符合金毛犬幼犬标准
- ✅ **发育良好**: 无明显营养不良或过度肥胖迹象
- ⚠️ **注意事项**: 建议控制零食摄入量

#### 3. 健康建议

##### 饮食建议
1. **主食**: 继续使用高质量幼犬粮
2. **分量**: 每日3-4次，每次100-120g
3. **零食**: 控制在每日总热量的10%以内

##### 运动建议
- **每日散步**: 30-45分钟
- **游戏时间**: 15-20分钟互动游戏
- **避免**: 过度剧烈运动

### 📈 数据统计

| 指标 | 数值 | 状态 |
|------|------|------|
| 当前体重 | 5.2kg | 正常 |
| BMI指数 | 4.2 | 理想 |
| 增长率 | +0.3kg/月 | 健康 |

## ⚠️ 重要提醒

> **专业建议**: 本分析仅供参考，如有健康疑虑请及时咨询兽医。

## 📝 下次检查建议

建议在**4周后**进行下次体重检查，持续监控健康状况。`);

const testMetadata = ref({
  provider: 'OpenAI',
  model: 'gpt-4',
  timestamp: new Date().toISOString()
});

// 事件处理
const handleSave = () => {
  ElMessage.success('保存功能测试');
};

const handleExport = () => {
  ElMessage.success('导出功能测试');
};

// 模拟流式生成
const simulateStreaming = async () => {
  isStreaming.value = true;
  streamingText.value = '';
  showTestReport.value = true;

  const fullText = testAnalysisText.value;
  const chunks = fullText.split('');

  for (let i = 0; i < chunks.length; i++) {
    if (!isStreaming.value) break;

    streamingText.value += chunks[i];
    await new Promise(resolve => setTimeout(resolve, 20)); // 20ms延迟
  }

  isStreaming.value = false;
};
</script>

<style scoped>
.test-page {
  padding: 20px;
  text-align: center;
}

h1 {
  color: #2c3e50;
  margin-bottom: 30px;
}
</style>
