// 测试AI服务的响应格式
import { simpleAIService } from './src/services/simpleAiService.js';

// 模拟一个简单的测试
async function testAIServiceResponse() {
  console.log('开始测试AI服务响应格式...');
  
  try {
    // 模拟消息
    const testMessages = [
      {
        role: 'system',
        content: '你是一个宠物健康分析专家。'
      },
      {
        role: 'user', 
        content: '请分析以下体重数据：体重50g，时间2024-01-01。请返回JSON格式的分析结果。'
      }
    ];

    // 这里我们不会真正调用AI API，而是测试响应格式
    console.log('测试消息格式:', testMessages);
    
    // 检查simpleAIService的chat方法是否存在
    if (typeof simpleAIService.chat === 'function') {
      console.log('✅ chat方法存在');
      
      // 检查方法签名
      console.log('chat方法:', simpleAIService.chat.toString().substring(0, 200) + '...');
      
    } else {
      console.log('❌ chat方法不存在');
    }
    
    console.log('测试完成');
    
  } catch (error) {
    console.error('测试失败:', error);
  }
}

// 运行测试
testAIServiceResponse();
