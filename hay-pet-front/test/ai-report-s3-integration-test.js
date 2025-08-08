/**
 * AI分析报告缤纷云S3存储集成测试
 * 用于验证报告保存、读取、删除功能
 */

import { AnalysisReportService } from '../src/services/analysisReportService.js';

// 测试数据
const testReportData = {
  petId: 'test-pet-id-123',
  petName: '测试宠物',
  analysisContent: `# AI分析报告测试

## 健康评估
这是一个测试报告，用于验证缤纷云S3存储集成功能。

### 主要发现
- 测试项目1：正常
- 测试项目2：良好
- 测试项目3：优秀

### 建议
1. 继续保持良好的测试习惯
2. 定期验证系统功能
3. 确保数据安全

---
*本报告由AI智能分析生成，仅供测试使用。*`,
  metadata: {
    provider: 'test',
    model: 'test-model',
    recordCount: 10,
    petSpecies: '测试物种',
    petBirthDate: '2023-01-01',
    analysisDate: new Date().toISOString()
  }
};

/**
 * 测试报告保存功能
 */
async function testSaveReport() {
  console.log('🧪 测试报告保存功能...');
  
  try {
    const result = await AnalysisReportService.saveReport(testReportData);
    
    if (result.success) {
      console.log('✅ 报告保存成功');
      console.log('📊 保存结果:', {
        id: result.data.id,
        storageType: result.storageType,
        storagePath: result.storagePath
      });
      return result.data.id;
    } else {
      console.error('❌ 报告保存失败:', result.error);
      return null;
    }
  } catch (error) {
    console.error('❌ 报告保存异常:', error);
    return null;
  }
}

/**
 * 测试报告读取功能
 */
async function testGetReport(reportId) {
  console.log('🧪 测试报告读取功能...');
  
  try {
    const result = await AnalysisReportService.getReport(reportId);
    
    if (result.success) {
      console.log('✅ 报告读取成功');
      console.log('📊 报告信息:', {
        id: result.data.id,
        petName: result.data.pet_name,
        storageType: result.data.storage_type,
        storagePath: result.data.storage_path,
        hasContent: !!result.data.analysis_content,
        contentLength: result.data.analysis_content?.length || 0
      });
      return true;
    } else {
      console.error('❌ 报告读取失败:', result.error);
      return false;
    }
  } catch (error) {
    console.error('❌ 报告读取异常:', error);
    return false;
  }
}

/**
 * 测试报告列表功能
 */
async function testGetReports() {
  console.log('🧪 测试报告列表功能...');
  
  try {
    const result = await AnalysisReportService.getReports({ limit: 5 });
    
    if (result.success) {
      console.log('✅ 报告列表获取成功');
      console.log('📊 报告数量:', result.data.length);
      
      result.data.forEach((report, index) => {
        console.log(`📄 报告 ${index + 1}:`, {
          id: report.id,
          petName: report.pet_name,
          storageType: report.storage_type || 'database',
          reportDate: report.report_date
        });
      });
      
      return true;
    } else {
      console.error('❌ 报告列表获取失败:', result.error);
      return false;
    }
  } catch (error) {
    console.error('❌ 报告列表获取异常:', error);
    return false;
  }
}

/**
 * 测试报告删除功能
 */
async function testDeleteReport(reportId) {
  console.log('🧪 测试报告删除功能...');
  
  try {
    const result = await AnalysisReportService.deleteReport(reportId);
    
    if (result.success) {
      console.log('✅ 报告删除成功');
      return true;
    } else {
      console.error('❌ 报告删除失败:', result.error);
      return false;
    }
  } catch (error) {
    console.error('❌ 报告删除异常:', error);
    return false;
  }
}

/**
 * 运行完整测试套件
 */
async function runFullTest() {
  console.log('🚀 开始AI分析报告S3存储集成测试');
  console.log('=' .repeat(50));
  
  // 1. 测试保存
  const reportId = await testSaveReport();
  if (!reportId) {
    console.log('❌ 测试失败：无法保存报告');
    return;
  }
  
  console.log('');
  
  // 2. 测试读取
  const readSuccess = await testGetReport(reportId);
  if (!readSuccess) {
    console.log('❌ 测试失败：无法读取报告');
    return;
  }
  
  console.log('');
  
  // 3. 测试列表
  const listSuccess = await testGetReports();
  if (!listSuccess) {
    console.log('❌ 测试失败：无法获取报告列表');
    return;
  }
  
  console.log('');
  
  // 4. 测试删除
  const deleteSuccess = await testDeleteReport(reportId);
  if (!deleteSuccess) {
    console.log('❌ 测试失败：无法删除报告');
    return;
  }
  
  console.log('');
  console.log('🎉 所有测试通过！');
  console.log('=' .repeat(50));
}

// 导出测试函数
export {
  testSaveReport,
  testGetReport,
  testGetReports,
  testDeleteReport,
  runFullTest
};

// 如果直接运行此文件，执行完整测试
if (import.meta.url === `file://${process.argv[1]}`) {
  runFullTest().catch(console.error);
}
