/**
 * 立即缓存修复脚本
 * 在浏览器控制台中运行此脚本来立即清理问题缓存
 */

console.log('🚨 开始立即缓存修复...');

// 已删除的记录ID
const deletedRecordIds = [
    '11aac34a-04d1-4f00-9deb-547d5ce253bb',
    'aefea119-5489-4470-88b2-7a1b5754b583'
];

// 缓存前缀
const cachePrefix = 'hay_pet_photo_cache_';

console.log('🔍 检查localStorage中的缓存数据...');

// 1. 列出所有相关的缓存键
const allCacheKeys = [];
for (let i = 0; i < localStorage.length; i++) {
    const key = localStorage.key(i);
    if (key && key.startsWith(cachePrefix)) {
        allCacheKeys.push(key);
    }
}

console.log(`📊 找到 ${allCacheKeys.length} 个缓存键`);

// 2. 分析缓存内容
const cacheAnalysis = {
    total: 0,
    deleted: 0,
    valid: 0,
    corrupted: 0,
    deletedKeys: [],
    validKeys: [],
    corruptedKeys: []
};

allCacheKeys.forEach(key => {
    cacheAnalysis.total++;
    
    try {
        const data = JSON.parse(localStorage.getItem(key));
        const isDeleted = deletedRecordIds.some(id => key.includes(id));
        
        if (isDeleted) {
            cacheAnalysis.deleted++;
            cacheAnalysis.deletedKeys.push(key);
        } else {
            cacheAnalysis.valid++;
            cacheAnalysis.validKeys.push(key);
        }
    } catch (error) {
        cacheAnalysis.corrupted++;
        cacheAnalysis.corruptedKeys.push(key);
    }
});

console.log('📈 缓存分析结果:', cacheAnalysis);

// 3. 立即清理已删除记录的缓存
console.log('🧹 开始清理已删除记录的缓存...');

let clearedCount = 0;
const clearedKeys = [];

// 清理已删除记录的缓存
cacheAnalysis.deletedKeys.forEach(key => {
    localStorage.removeItem(key);
    clearedKeys.push(key);
    clearedCount++;
});

// 清理损坏的缓存
cacheAnalysis.corruptedKeys.forEach(key => {
    localStorage.removeItem(key);
    clearedKeys.push(key);
    clearedCount++;
});

console.log(`✅ 清理完成！删除了 ${clearedCount} 个问题缓存键`);
console.log('🗑️ 已清理的键:', clearedKeys);

// 4. 验证清理结果
const remainingKeys = [];
for (let i = 0; i < localStorage.length; i++) {
    const key = localStorage.key(i);
    if (key && key.startsWith(cachePrefix)) {
        remainingKeys.push(key);
    }
}

console.log(`📊 清理后剩余缓存键: ${remainingKeys.length} 个`);
console.log('📝 剩余键列表:', remainingKeys);

// 5. 检查是否还有已删除记录的缓存
const stillHasDeleted = remainingKeys.some(key => 
    deletedRecordIds.some(id => key.includes(id))
);

if (stillHasDeleted) {
    console.error('❌ 警告：仍然存在已删除记录的缓存！');
    const problematicKeys = remainingKeys.filter(key => 
        deletedRecordIds.some(id => key.includes(id))
    );
    console.error('🚨 问题键:', problematicKeys);
    
    // 强制删除
    problematicKeys.forEach(key => {
        localStorage.removeItem(key);
        console.log(`🔨 强制删除: ${key}`);
    });
} else {
    console.log('✅ 确认：已删除记录的缓存已完全清理');
}

// 6. 清理内存缓存（如果可以访问）
if (window.enhancedCacheManager) {
    console.log('🧠 清理内存缓存...');
    try {
        // 清理内存缓存中的已删除记录
        deletedRecordIds.forEach(id => {
            const prefixes = ['photo_', 'image_', 'video_', 'thumbnail_'];
            const storageTypes = ['binfen', 'supabase', '123pan'];
            
            prefixes.forEach(prefix => {
                storageTypes.forEach(storageType => {
                    const cacheKey = `${prefix}${id}_${storageType}`;
                    if (window.enhancedCacheManager.memoryCache.has(cacheKey)) {
                        window.enhancedCacheManager.memoryCache.delete(cacheKey);
                        console.log(`🗑️ 删除内存缓存: ${cacheKey}`);
                    }
                });
            });
        });
        console.log('✅ 内存缓存清理完成');
    } catch (error) {
        console.warn('⚠️ 内存缓存清理失败:', error);
    }
}

console.log('🎉 立即缓存修复完成！');
console.log('🔄 建议刷新页面以查看效果');

// 询问是否刷新页面
if (confirm('缓存修复完成！是否立即刷新页面？')) {
    window.location.reload();
}
