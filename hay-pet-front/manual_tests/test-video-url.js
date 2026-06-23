/**
 * 视频URL生成测试脚本
 * 在浏览器控制台中运行此脚本来测试视频URL生成
 */

console.log('🎬 开始测试视频URL生成...');

// 测试视频记录
const testVideo = {
    id: '852dee85-0df6-4852-8f74-1bc67896973b',
    name: '10000钻-花书幻境_预览.mp4',
    url: '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4',
    storage_path: '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4',
    storage_type: 'binfen',
    media_type: 'video'
};

async function testVideoUrl() {
    console.log('📹 测试视频记录:', testVideo);
    
    try {
        // 1. 测试CompatibilityAdapter
        if (window.compatibilityAdapter) {
            console.log('🔗 测试CompatibilityAdapter...');
            const url = await window.compatibilityAdapter.getMediaUrl(testVideo);
            console.log('✅ CompatibilityAdapter URL:', url);
            
            if (url) {
                // 测试URL是否可访问
                console.log('🌐 测试URL可访问性...');
                try {
                    const response = await fetch(url, { method: 'HEAD' });
                    console.log(`📊 URL状态: ${response.status} ${response.statusText}`);
                    if (response.ok) {
                        console.log('✅ URL可访问');
                    } else {
                        console.warn('⚠️ URL不可访问');
                    }
                } catch (fetchError) {
                    console.warn('⚠️ URL访问测试失败:', fetchError.message);
                }
            }
        } else {
            console.warn('⚠️ CompatibilityAdapter不可用');
        }
        
        // 2. 测试StorageManager
        if (window.storageManager) {
            console.log('🗄️ 测试StorageManager...');
            try {
                const storageUrl = await window.storageManager.getUrl(testVideo.storage_path, 'binfen');
                console.log('✅ StorageManager URL:', storageUrl);
            } catch (storageError) {
                console.error('❌ StorageManager失败:', storageError.message);
            }
        } else {
            console.warn('⚠️ StorageManager不可用');
        }
        
        // 3. 测试BinfenS3Client直接生成
        if (window.globalSettings && window.globalSettings.storage && window.globalSettings.storage.binfenS3) {
            console.log('☁️ 测试BinfenS3Client直接生成...');
            try {
                // 动态导入BinfenS3Client
                const { BinfenS3Client } = await import('./src/services/storage/BinfenS3Client.js');
                
                const config = window.globalSettings.storage.binfenS3;
                const client = new BinfenS3Client({
                    accessKeyId: config.accessKeyId,
                    secretAccessKey: config.secretAccessKey,
                    endpoint: config.endpoint,
                    region: config.region || 'cn-east-1'
                });
                
                const result = await client.downloadFile(config.bucket, testVideo.storage_path);
                if (result.success) {
                    console.log('✅ BinfenS3Client URL:', result.downloadUrl);
                    
                    // 测试直接生成的URL
                    try {
                        const response = await fetch(result.downloadUrl, { method: 'HEAD' });
                        console.log(`📊 直接URL状态: ${response.status} ${response.statusText}`);
                    } catch (fetchError) {
                        console.warn('⚠️ 直接URL访问失败:', fetchError.message);
                    }
                } else {
                    console.error('❌ BinfenS3Client失败:', result.error);
                }
            } catch (importError) {
                console.error('❌ 导入BinfenS3Client失败:', importError.message);
            }
        } else {
            console.warn('⚠️ 缤纷云配置不可用');
        }
        
        // 4. 检查缓存状态
        console.log('💾 检查缓存状态...');
        if (window.enhancedCacheManager) {
            const cacheKey = `video_${testVideo.id}_${testVideo.storage_type}`;
            const cached = await window.enhancedCacheManager.get(cacheKey);
            console.log(`📦 缓存状态 (${cacheKey}):`, cached ? '已缓存' : '未缓存');
            if (cached) {
                console.log('📦 缓存内容:', cached);
            }
        }
        
    } catch (error) {
        console.error('💥 测试过程中发生错误:', error);
    }
}

// 修复函数
async function fixVideoUrl() {
    console.log('🔧 开始修复视频URL...');
    
    try {
        // 1. 清理相关缓存
        if (window.enhancedCacheManager) {
            const cacheKeys = [
                `video_${testVideo.id}_${testVideo.storage_type}`,
                `photo_${testVideo.id}_${testVideo.storage_type}`,
                `image_${testVideo.id}_${testVideo.storage_type}`
            ];
            
            for (const key of cacheKeys) {
                await window.enhancedCacheManager.set(key, null);
                console.log(`🗑️ 清理缓存: ${key}`);
            }
        }
        
        // 2. 强制重新生成URL
        if (window.compatibilityAdapter) {
            console.log('🔄 强制重新生成URL...');
            const newUrl = await window.compatibilityAdapter.getMediaUrl(testVideo);
            console.log('✅ 新生成的URL:', newUrl);
            
            if (newUrl && newUrl !== testVideo.url) {
                console.log('🎉 URL生成成功，与原URL不同');
                return newUrl;
            } else {
                console.warn('⚠️ URL生成失败或与原URL相同');
            }
        }
        
        return null;
    } catch (error) {
        console.error('💥 修复过程中发生错误:', error);
        return null;
    }
}

// 执行测试
testVideoUrl().then(() => {
    console.log('📋 测试完成');
    
    // 询问是否执行修复
    if (confirm('测试完成！是否尝试修复视频URL？')) {
        fixVideoUrl().then(newUrl => {
            if (newUrl) {
                console.log('🎊 修复成功！新URL:', newUrl);
                if (confirm('修复成功！是否刷新页面查看效果？')) {
                    window.location.reload();
                }
            } else {
                console.log('😞 修复失败，请检查配置');
            }
        });
    }
});

// 导出测试函数供手动调用
window.testVideoUrl = testVideoUrl;
window.fixVideoUrl = fixVideoUrl;
