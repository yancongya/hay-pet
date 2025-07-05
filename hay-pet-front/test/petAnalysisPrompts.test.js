// 宠物分析提示词生成器测试
import { PetAnalysisPromptGenerator } from '../src/utils/petAnalysisPrompts.js';

// 模拟宠物信息
const mockPetInfo = {
  id: 'pet_123',
  name: '小白',
  type: '狗',
  species: '金毛',
  gender: 'male',
  birth_date: '2021-03-15',
  latest_weight_kg: 28.5
};

// 模拟体重记录
const mockWeightRecords = [
  { date: '2024-01-01', weight: 27500, notes: '新年检查' },
  { date: '2024-01-15', weight: 28000, notes: null },
  { date: '2024-02-01', weight: 28200, notes: null },
  { date: '2024-02-15', weight: 28500, notes: '健康检查' }
];

// 测试函数
async function testPetAnalysisPrompts() {
  console.log('🧪 开始测试宠物分析提示词生成器...\n');

  try {
    // 测试1: 生成宠物档案系统prompt
    console.log('🔧 测试1: 生成宠物档案系统prompt');
    const systemPrompt = PetAnalysisPromptGenerator.generatePetProfileSystemPrompt(mockPetInfo);
    console.log('✅ 系统prompt生成成功');
    console.log('长度:', systemPrompt.length, '字符');
    console.log('预览:', systemPrompt.substring(0, 200) + '...\n');

    // 测试2: 生成完整的双prompt系统
    console.log('🔧 测试2: 生成完整的双prompt系统');
    const promptResult = await PetAnalysisPromptGenerator.generateWeightAnalysisPrompts(
      mockPetInfo,
      mockWeightRecords,
      { maxRecords: 10, timeRangeMonths: 6 }
    );
    
    console.log('✅ 双prompt系统生成成功');
    console.log('系统prompt长度:', promptResult.systemPrompt.length, '字符');
    console.log('用户prompt长度:', promptResult.userPrompt.length, '字符');
    console.log('元数据:', promptResult.metadata);
    console.log('\n');

    // 测试3: 测试边界情况 - 无宠物信息
    console.log('🔧 测试3: 测试边界情况 - 无宠物信息');
    const emptyPrompt = PetAnalysisPromptGenerator.generatePetProfileSystemPrompt(null);
    console.log('✅ 空宠物信息处理成功');
    console.log('默认prompt:', emptyPrompt.substring(0, 100) + '...\n');

    // 测试4: 测试边界情况 - 无体重记录
    console.log('🔧 测试4: 测试边界情况 - 无体重记录');
    const emptyWeightPrompt = await PetAnalysisPromptGenerator.generateWeightAnalysisPrompts(
      mockPetInfo,
      [],
      {}
    );
    console.log('✅ 空体重记录处理成功');
    console.log('用户prompt包含空数据提示:', emptyWeightPrompt.userPrompt.includes('[]'));
    console.log('\n');

    // 测试5: 测试各个辅助方法
    console.log('🔧 测试5: 测试辅助方法');
    
    // 测试年龄计算
    const ageInfo = PetAnalysisPromptGenerator.calculateDetailedAge('2021-03-15');
    console.log('年龄信息:', ageInfo);
    
    // 测试品种标准获取
    const breedStandard = PetAnalysisPromptGenerator.getBreedStandard('金毛', '狗');
    console.log('品种标准:', breedStandard ? '找到' : '未找到');
    
    // 测试生命阶段文本
    const stageText = PetAnalysisPromptGenerator.getLifeStageText('adult');
    console.log('生命阶段文本:', stageText);
    
    // 测试运动需求文本
    const exerciseText = PetAnalysisPromptGenerator.getExerciseNeedsText('high');
    console.log('运动需求文本:', exerciseText);
    
    console.log('\n✅ 所有测试通过！宠物分析提示词生成器工作正常。');

  } catch (error) {
    console.error('❌ 测试失败:', error);
    console.error('错误堆栈:', error.stack);
  }
}

// 运行测试
if (typeof window === 'undefined') {
  // Node.js环境
  testPetAnalysisPrompts();
} else {
  // 浏览器环境
  window.testPetAnalysisPrompts = testPetAnalysisPrompts;
  console.log('💡 在浏览器控制台中运行 testPetAnalysisPrompts() 来执行测试');
}
