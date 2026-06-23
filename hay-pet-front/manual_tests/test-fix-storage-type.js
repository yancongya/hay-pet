// 修复照片 storage_type 字段的测试脚本
// 在浏览器控制台中运行此脚本

console.log('开始修复照片 storage_type 字段...');

// 测试函数：修复 storage_type 字段
window.testFixStorageType = async function() {
  try {
    console.log('=== 开始修复照片 storage_type 字段 ===');
    
    // 获取 Supabase 实例
    const { supabase } = await import('./src/utils/supabase.js');
    
    if (!supabase || !supabase.from) {
      console.error('❌ Supabase 客户端未正确初始化');
      return;
    }
    
    console.log('✅ Supabase 客户端已连接');
    
    // 1. 查看当前照片的存储类型分布
    console.log('\n1. 查看当前照片存储类型分布:');
    const { data: storageStats, error: statsError } = await supabase
      .from('photos')
      .select('storage_type')
      .not('storage_type', 'is', null);
    
    if (statsError) {
      console.error('❌ 查询存储类型统计失败:', statsError);
      return;
    }
    
    const typeCount = {};
    storageStats.forEach(photo => {
      typeCount[photo.storage_type] = (typeCount[photo.storage_type] || 0) + 1;
    });
    
    console.log('存储类型分布:', typeCount);
    
    // 2. 查找需要修复的照片（URL包含缤纷云域名但storage_type为supabase的）
    console.log('\n2. 查找需要修复的照片:');
    const { data: photosToFix, error: queryError } = await supabase
      .from('photos')
      .select('id, storage_type, url, storage_path')
      .eq('storage_type', 'supabase')
      .like('url', '%s3.bitiful.net%');
    
    if (queryError) {
      console.error('❌ 查询需要修复的照片失败:', queryError);
      return;
    }
    
    console.log(`找到 ${photosToFix.length} 张需要修复的照片:`);
    photosToFix.forEach((photo, index) => {
      console.log(`  ${index + 1}. ID: ${photo.id}, URL: ${photo.url}`);
    });
    
    if (photosToFix.length === 0) {
      console.log('✅ 没有需要修复的照片');
      return;
    }
    
    // 3. 执行批量更新
    console.log('\n3. 执行批量更新:');
    const photoIds = photosToFix.map(photo => photo.id);
    
    const { data: updateResult, error: updateError } = await supabase
      .from('photos')
      .update({ storage_type: 'binfen' })
      .in('id', photoIds)
      .select('id, storage_type');
    
    if (updateError) {
      console.error('❌ 批量更新失败:', updateError);
      return;
    }
    
    console.log(`✅ 成功更新 ${updateResult.length} 张照片的 storage_type 为 'binfen'`);
    
    // 4. 验证修复结果
    console.log('\n4. 验证修复结果:');
    const { data: verifyResult, error: verifyError } = await supabase
      .from('photos')
      .select('storage_type')
      .not('storage_type', 'is', null);
    
    if (verifyError) {
      console.error('❌ 验证修复结果失败:', verifyError);
      return;
    }
    
    const newTypeCount = {};
    verifyResult.forEach(photo => {
      newTypeCount[photo.storage_type] = (newTypeCount[photo.storage_type] || 0) + 1;
    });
    
    console.log('修复后的存储类型分布:', newTypeCount);
    
    console.log('\n=== 修复完成 ===');
    console.log('请刷新页面查看效果');
    
  } catch (error) {
    console.error('❌ 修复过程中发生错误:', error);
  }
};

// 测试函数：仅查看当前状态
window.testViewStorageStatus = async function() {
  try {
    console.log('=== 查看照片存储状态 ===');
    
    // 获取 Supabase 实例
    const { supabase } = await import('./src/utils/supabase.js');
    
    if (!supabase || !supabase.from) {
      console.error('❌ Supabase 客户端未正确初始化');
      return;
    }
    
    // 查询所有照片的存储信息
    const { data: photos, error } = await supabase
      .from('photos')
      .select('id, storage_type, url, storage_path')
      .order('created_at', { ascending: false })
      .limit(10);
    
    if (error) {
      console.error('❌ 查询照片失败:', error);
      return;
    }
    
    console.log(`最近的 ${photos.length} 张照片:`);
    photos.forEach((photo, index) => {
      console.log(`${index + 1}. ID: ${photo.id}`);
      console.log(`   storage_type: ${photo.storage_type}`);
      console.log(`   URL: ${photo.url}`);
      console.log(`   storage_path: ${photo.storage_path}`);
      console.log('---');
    });
    
  } catch (error) {
    console.error('❌ 查看状态时发生错误:', error);
  }
};

console.log('\n可用的测试函数:');
console.log('- testViewStorageStatus(): 查看当前照片存储状态');
console.log('- testFixStorageType(): 修复照片 storage_type 字段');
console.log('\n使用方法: 在控制台输入函数名并执行，例如: testFixStorageType()');