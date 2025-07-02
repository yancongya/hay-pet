// ModelFusion导入测试
console.log('开始测试ModelFusion导入...');

try {
  // 测试基本导入
  import('modelfusion').then(modelfusion => {
    console.log('ModelFusion导入成功:', Object.keys(modelfusion));
    
    // 检查可用的导出
    const { generateText, openai } = modelfusion;
    console.log('generateText:', typeof generateText);
    console.log('openai:', typeof openai);
    
    if (openai) {
      console.log('openai对象:', Object.keys(openai));
    }
  }).catch(error => {
    console.error('ModelFusion导入失败:', error);
  });
} catch (error) {
  console.error('ModelFusion测试失败:', error);
}

export const testModelFusion = async () => {
  try {
    const modelfusion = await import('modelfusion');
    console.log('可用的导出:', Object.keys(modelfusion));
    return modelfusion;
  } catch (error) {
    console.error('测试失败:', error);
    throw error;
  }
};
