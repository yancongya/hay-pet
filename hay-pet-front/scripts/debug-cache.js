// 调试缓存问题的脚本
// 在浏览器控制台中运行

console.log('🔍 开始调试缓存问题...');

// 检查localStorage中的缓存数据
function checkLocalStorageCache() {
  console.log('\n📦 检查localStorage缓存:');
  
  const cacheKeys = [];
  for (let i = 0; i < localStorage.length; i++) {
    const key = localStorage.key(i);
    if (key && key.startsWith('hay_pet_')) {
      cacheKeys.push(key);
    }
  }
  
  console.log(`找到 ${cacheKeys.length} 个缓存条目:`);
  
  cacheKeys.slice(0, 5).forEach(key => {
    try {
      const value = localStorage.getItem(key);
      const parsed = JSON.parse(value);
      console.log(`${key}:`, {
        type: typeof parsed.value,
        value: parsed.value,
        timestamp: new Date(parsed.timestamp).toLocaleString()
      });
    } catch (error) {
      console.log(`${key}: 解析失败`, error);
    }
  });
  
  if (cacheKeys.length > 5) {
    console.log(`... 还有 ${cacheKeys.length - 5} 个条目`);
  }
}

// 检查内存缓存
function checkMemoryCache() {
  console.log('\n🧠 检查内存缓存:');
  
  // 尝试访问全局的缓存管理器
  if (window.enhancedCacheManager) {
    const stats = window.enhancedCacheManager.getStats();
    console.log('缓存统计:', stats);
  } else {
    console.log('未找到全局缓存管理器');
  }
}

// 测试URL格式
function testUrlFormats() {
  console.log('\n🔗 测试URL格式:');
  
  // 检查当前页面的照片数据
  if (window.Vue && window.Vue.version) {
    console.log('Vue版本:', window.Vue.version);
    
    // 尝试获取Vue应用实例
    const app = document.querySelector('#app').__vue_app__;
    if (app) {
      console.log('找到Vue应用实例');
      
      // 这里可以添加更多的调试逻辑
    }
  }
}

// 清理缓存的函数
function clearAllCache() {
  console.log('\n🧹 清理所有缓存...');
  
  const cacheKeys = [];
  for (let i = 0; i < localStorage.length; i++) {
    const key = localStorage.key(i);
    if (key && key.startsWith('hay_pet_')) {
      cacheKeys.push(key);
    }
  }
  
  cacheKeys.forEach(key => {
    localStorage.removeItem(key);
  });
  
  console.log(`清理了 ${cacheKeys.length} 个缓存条目`);
  
  // 刷新页面
  console.log('建议刷新页面以重新加载数据');
}

// 运行所有检查
function runAllChecks() {
  checkLocalStorageCache();
  checkMemoryCache();
  testUrlFormats();
  
  console.log('\n💡 调试建议:');
  console.log('1. 如果缓存中的value是对象而不是字符串，说明存储时格式错误');
  console.log('2. 可以运行 clearAllCache() 清理缓存并刷新页面');
  console.log('3. 检查网络请求，看看实际返回的URL格式');
}

// 导出函数到全局
window.debugCache = {
  checkLocalStorageCache,
  checkMemoryCache,
  testUrlFormats,
  clearAllCache,
  runAllChecks
};

// 自动运行检查
runAllChecks();

console.log('\n🎯 调试函数已添加到 window.debugCache');
console.log('可以运行: debugCache.clearAllCache() 来清理缓存');
