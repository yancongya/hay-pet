/**
 * 终极缓存修复脚本
 * 彻底解决所有缓存问题
 */

console.log('🚀 开始终极缓存修复...');

// 1. 清理localStorage中的所有相关缓存
function clearLocalStorageCache() {
    console.log('🧹 清理localStorage缓存...');
    
    const prefixes = [
        'hay_pet_photo_cache_',
        'hay_pet_metadata_',
        'hay_pet_'
    ];
    
    let clearedCount = 0;
    const clearedKeys = [];
    
    for (let i = localStorage.length - 1; i >= 0; i--) {
        const key = localStorage.key(i);
        if (key && prefixes.some(prefix => key.startsWith(prefix))) {
            localStorage.removeItem(key);
            clearedKeys.push(key);
            clearedCount++;
        }
    }
    
    console.log(`✅ localStorage清理完成: 删除了 ${clearedCount} 个缓存条目`);
    return { clearedCount, clearedKeys };
}

// 2. 清理内存缓存
function clearMemoryCache() {
    console.log('🧠 清理内存缓存...');
    
    let clearedCount = 0;
    
    // 清理EnhancedCacheManager
    if (window.enhancedCacheManager) {
        try {
            const beforeSize = window.enhancedCacheManager.memoryCache.size;
            window.enhancedCacheManager.memoryCache.clear();
            clearedCount += beforeSize;
            console.log(`✅ EnhancedCacheManager内存缓存已清理: ${beforeSize} 个条目`);
        } catch (error) {
            console.warn('⚠️ EnhancedCacheManager清理失败:', error);
        }
    }
    
    // 清理PhotoMetadataManager
    if (window.photoMetadataManager) {
        try {
            const beforeSize = window.photoMetadataManager.metadataCache.size;
            window.photoMetadataManager.metadataCache.clear();
            clearedCount += beforeSize;
            console.log(`✅ PhotoMetadataManager内存缓存已清理: ${beforeSize} 个条目`);
        } catch (error) {
            console.warn('⚠️ PhotoMetadataManager清理失败:', error);
        }
    }
    
    return clearedCount;
}

// 3. 强制刷新页面数据
async function forceRefreshData() {
    console.log('🔄 强制刷新页面数据...');
    
    try {
        // 如果有Vue应用实例，尝试触发强制刷新
        if (window.__VUE_APP__) {
            // 这里可以添加特定的刷新逻辑
            console.log('📱 检测到Vue应用，准备刷新数据');
        }
        
        // 清理浏览器缓存
        if ('caches' in window) {
            const cacheNames = await caches.keys();
            for (const cacheName of cacheNames) {
                if (cacheName.includes('hay') || cacheName.includes('pet')) {
                    await caches.delete(cacheName);
                    console.log(`🗑️ 删除浏览器缓存: ${cacheName}`);
                }
            }
        }
        
        return true;
    } catch (error) {
        console.warn('⚠️ 强制刷新失败:', error);
        return false;
    }
}

// 4. 验证修复结果
function verifyFix() {
    console.log('🔍 验证修复结果...');
    
    const prefixes = [
        'hay_pet_photo_cache_',
        'hay_pet_metadata_'
    ];
    
    let remainingCache = 0;
    const remainingKeys = [];
    
    for (let i = 0; i < localStorage.length; i++) {
        const key = localStorage.key(i);
        if (key && prefixes.some(prefix => key.startsWith(prefix))) {
            remainingCache++;
            remainingKeys.push(key);
        }
    }
    
    const memoryCache = {
        enhanced: window.enhancedCacheManager ? window.enhancedCacheManager.memoryCache.size : 0,
        metadata: window.photoMetadataManager ? window.photoMetadataManager.metadataCache.size : 0
    };
    
    console.log('📊 修复结果验证:');
    console.log(`   - 剩余localStorage缓存: ${remainingCache} 个`);
    console.log(`   - EnhancedCacheManager内存缓存: ${memoryCache.enhanced} 个`);
    console.log(`   - PhotoMetadataManager内存缓存: ${memoryCache.metadata} 个`);
    
    if (remainingKeys.length > 0) {
        console.warn('⚠️ 仍有剩余缓存键:', remainingKeys);
    }
    
    return {
        localStorage: remainingCache,
        memoryCache,
        isClean: remainingCache === 0 && memoryCache.enhanced === 0 && memoryCache.metadata === 0
    };
}

// 5. 主修复流程
async function ultimateFix() {
    console.log('🎯 开始终极修复流程...');
    
    const results = {
        localStorage: null,
        memoryCache: 0,
        browserCache: false,
        verification: null
    };
    
    try {
        // 步骤1: 清理localStorage
        results.localStorage = clearLocalStorageCache();
        
        // 步骤2: 清理内存缓存
        results.memoryCache = clearMemoryCache();
        
        // 步骤3: 清理浏览器缓存
        results.browserCache = await forceRefreshData();
        
        // 步骤4: 验证结果
        results.verification = verifyFix();
        
        // 输出总结
        console.log('🎉 终极修复完成！');
        console.log('📈 修复统计:');
        console.log(`   - localStorage清理: ${results.localStorage.clearedCount} 个`);
        console.log(`   - 内存缓存清理: ${results.memoryCache} 个`);
        console.log(`   - 浏览器缓存清理: ${results.browserCache ? '成功' : '失败'}`);
        console.log(`   - 修复状态: ${results.verification.isClean ? '✅ 完全清理' : '⚠️ 仍有残留'}`);
        
        // 询问是否刷新页面
        if (results.verification.isClean) {
            console.log('🎊 缓存已完全清理！建议刷新页面查看效果。');
            if (confirm('缓存修复完成！是否立即刷新页面查看效果？')) {
                window.location.reload();
            }
        } else {
            console.warn('⚠️ 仍有缓存残留，可能需要手动处理或重启浏览器。');
        }
        
        return results;
        
    } catch (error) {
        console.error('❌ 终极修复失败:', error);
        throw error;
    }
}

// 立即执行修复
ultimateFix().catch(error => {
    console.error('💥 修复过程中发生错误:', error);
    alert('修复过程中发生错误，请查看控制台了解详情。');
});
