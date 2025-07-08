// 测试重复数据检测修复
import { detectDuplicateRecords, parseJSONData } from './src/utils/expenseDataExport.js';

// 模拟导出的ZIP数据格式
const exportedData = {
  metadata: {
    exportDate: "2024-01-01T00:00:00Z",
    petName: "测试宠物",
    recordCount: 2
  },
  records: [
    {
      id: "record-1",
      date: "2024-01-01",
      category: "用品",
      amount: {
        value: 100.50,
        currency: "CNY"
      },
      description: "测试记录1"
    },
    {
      id: "record-2", 
      date: "2024-01-02",
      category: "医疗",
      amount: {
        value: 200.00,
        currency: "CNY"
      },
      description: "测试记录2"
    }
  ]
};

// 模拟现有数据库数据
const existingData = [
  {
    id: "record-1",
    date: "2024-01-01",
    category: "用品",
    amount: 100.50,
    description: "测试记录1"
  }
];

async function testDuplicateDetection() {
  console.log('=== 测试重复数据检测修复 ===');
  
  // 1. 测试JSON解析
  console.log('\n1. 测试JSON解析...');
  const jsonContent = JSON.stringify(exportedData);
  const parsedData = parseJSONData(jsonContent);
  console.log('解析后的数据:', parsedData);
  
  // 2. 测试重复检测
  console.log('\n2. 测试重复检测...');
  const duplicateResult = await detectDuplicateRecords(parsedData, existingData);
  console.log('重复检测结果:', duplicateResult);
  
  // 3. 验证结果
  console.log('\n3. 验证结果...');
  if (duplicateResult.duplicates.length > 0) {
    console.log('✅ 成功检测到重复数据');
    console.log('重复记录索引:', duplicateResult.duplicates);
    console.log('重复详情:', duplicateResult.duplicateDetails);
  } else {
    console.log('❌ 未检测到重复数据（可能存在问题）');
  }
  
  // 4. 测试第二次导入相同数据
  console.log('\n4. 测试第二次导入相同数据...');
  const secondImportResult = await detectDuplicateRecords(parsedData, [
    ...existingData,
    {
      id: "record-2",
      date: "2024-01-02", 
      category: "医疗",
      amount: 200.00,
      description: "测试记录2"
    }
  ]);
  
  console.log('第二次导入检测结果:', secondImportResult);
  if (secondImportResult.duplicates.length === 2) {
    console.log('✅ 成功检测到所有重复数据');
  } else {
    console.log('❌ 重复检测不完整');
  }
}

// 运行测试
testDuplicateDetection().catch(console.error);
