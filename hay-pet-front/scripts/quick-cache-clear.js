/**
 * 快速缓存清理脚本
 * 在浏览器控制台中运行此脚本来清理过期的缓存数据
 */

(function() {
    console.log('🧹 开始清理相册缓存...');
    
    // 已删除的记录ID
    const deletedRecordIds = [
        '11aac34a-04d1-4f00-9deb-547d5ce253bb',
        'aefea119-5489-4470-88b2-7a1b5754b583'
    ];
    
    // 缓存前缀
    const cachePrefix = 'hay_pet_photo_cache_';
    const metadataPrefix = 'hay_pet_metadata_';
    
    let clearedCount = 0;
    const clearedKeys = [];
    
    // 清理localStorage中的过期缓存
    for (let i = localStorage.length - 1; i >= 0; i--) {
        const key = localStorage.key(i);
        if (key) {
            let shouldRemove = false;
            let reason = '';
            
            // 检查是否是已删除记录的缓存
            if (deletedRecordIds.some(id => key.includes(id))) {
                shouldRemove = true;
                reason = '已删除记录';
            }
            // 检查是否是相册缓存
            else if (key.startsWith(cachePrefix) || key.startsWith(metadataPrefix)) {
                try {
                    const data = JSON.parse(localStorage.getItem(key));
                    const age = Date.now() - data.timestamp;
                    const maxAge = 7 * 24 * 60 * 60 * 1000; // 7天
                    
                    if (age > maxAge) {
                        shouldRemove = true;
                        reason = '过期缓存';
                    }
                } catch (error) {
                    shouldRemove = true;
                    reason = '损坏数据';
                }
            }
            
            if (shouldRemove) {
                localStorage.removeItem(key);
                clearedKeys.push({ key, reason });
                clearedCount++;
            }
        }
    }
    
    console.log(`✅ 缓存清理完成！`);
    console.log(`📊 清理统计：`);
    console.log(`   - 总共清理: ${clearedCount} 个缓存条目`);
    
    if (clearedKeys.length > 0) {
        console.log(`📝 清理详情：`);
        const groupedByReason = clearedKeys.reduce((acc, item) => {
            if (!acc[item.reason]) acc[item.reason] = [];
            acc[item.reason].push(item.key);
            return acc;
        }, {});
        
        Object.entries(groupedByReason).forEach(([reason, keys]) => {
            console.log(`   ${reason}: ${keys.length} 个`);
            keys.forEach(key => console.log(`     - ${key}`));
        });
    }
    
    if (clearedCount > 0) {
        console.log(`🔄 建议刷新页面以重新加载最新数据`);
        
        // 询问是否自动刷新页面
        if (confirm('缓存清理完成！是否刷新页面以加载最新数据？')) {
            window.location.reload();
        }
    } else {
        console.log(`✨ 没有发现需要清理的缓存`);
    }
})();
