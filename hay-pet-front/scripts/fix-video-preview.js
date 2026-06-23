/**
 * 视频预览修复脚本
 * 立即修复视频预览和缩略图问题
 */

console.log('🎬 开始修复视频预览问题...');

// 测试视频记录
const videoRecord = {
    id: '852dee85-0df6-4852-8f74-1bc67896973b',
    name: '10000钻-花书幻境_预览.mp4',
    url: '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4',
    storage_path: '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4',
    storage_type: 'binfen',
    media_type: 'video'
};

async function generateBinfenUrl(storagePath) {
    try {
        const config = window.globalSettings?.storage?.binfenS3;
        if (!config) {
            throw new Error('缤纷云配置不可用');
        }

        console.log('☁️ 缤纷云配置:', {
            endpoint: config.endpoint,
            bucket: config.bucket,
            hasAccessKey: !!config.accessKeyId,
            hasSecretKey: !!config.secretAccessKey
        });

        // 方法1: 尝试使用StorageManager
        if (window.storageManager) {
            try {
                console.log('🗄️ 尝试使用StorageManager...');
                const url = await window.storageManager.getUrl(storagePath, 'binfen');
                if (url) {
                    console.log('✅ StorageManager生成URL成功:', url);
                    return url;
                }
            } catch (error) {
                console.warn('⚠️ StorageManager失败:', error.message);
            }
        }

        // 方法2: 手动构建公共URL
        console.log('🔧 尝试手动构建URL...');
        let endpoint = config.endpoint.replace(/\/$/, '');
        if (!endpoint.startsWith('http://') && !endpoint.startsWith('https://')) {
            endpoint = `https://${endpoint}`;
        }
        
        const publicUrl = `${endpoint}/${config.bucket}/${storagePath}`;
        console.log('🌐 手动构建的URL:', publicUrl);
        
        // 测试URL可访问性
        try {
            const response = await fetch(publicUrl, { method: 'HEAD' });
            console.log(`📊 URL状态: ${response.status} ${response.statusText}`);
            if (response.ok) {
                console.log('✅ 手动构建的URL可访问');
                return publicUrl;
            } else {
                console.warn('⚠️ 手动构建的URL不可访问');
            }
        } catch (fetchError) {
            console.warn('⚠️ URL访问测试失败:', fetchError.message);
        }

        // 方法3: 尝试直接使用BinfenS3Client生成预签名URL
        console.log('🔑 尝试生成预签名URL...');
        try {
            // 这里需要动态创建BinfenS3Client
            // 由于模块导入限制，我们使用全局变量或现有实例
            if (window.BinfenS3Client) {
                const client = new window.BinfenS3Client({
                    accessKeyId: config.accessKeyId,
                    secretAccessKey: config.secretAccessKey,
                    endpoint: config.endpoint,
                    region: config.region || 'cn-east-1'
                });
                
                const result = await client.downloadFile(config.bucket, storagePath);
                if (result.success) {
                    console.log('✅ 预签名URL生成成功:', result.downloadUrl);
                    return result.downloadUrl;
                } else {
                    console.error('❌ 预签名URL生成失败:', result.error);
                }
            }
        } catch (signedError) {
            console.warn('⚠️ 预签名URL生成失败:', signedError.message);
        }

        // 如果所有方法都失败，返回公共URL作为降级
        return publicUrl;

    } catch (error) {
        console.error('💥 URL生成失败:', error);
        return null;
    }
}

async function fixVideoPreview() {
    console.log('🔧 开始修复视频预览...');
    
    try {
        // 1. 清理相关缓存
        console.log('🧹 清理视频缓存...');
        if (window.enhancedCacheManager) {
            const cacheKeys = [
                `video_${videoRecord.id}_binfen`,
                `photo_${videoRecord.id}_binfen`,
                `image_${videoRecord.id}_binfen`
            ];
            
            for (const key of cacheKeys) {
                await window.enhancedCacheManager.set(key, null);
                console.log(`🗑️ 清理缓存: ${key}`);
            }
        }

        // 2. 生成新的URL
        console.log('🔗 生成新的视频URL...');
        const newUrl = await generateBinfenUrl(videoRecord.storage_path);
        
        if (newUrl) {
            console.log('✅ 新URL生成成功:', newUrl);
            
            // 3. 更新缓存
            if (window.enhancedCacheManager) {
                await window.enhancedCacheManager.set(`video_${videoRecord.id}_binfen`, newUrl, {
                    mediaId: videoRecord.id,
                    mediaType: 'video',
                    storageType: 'binfen'
                });
                console.log('💾 新URL已缓存');
            }
            
            // 4. 如果有CompatibilityAdapter，也更新它的缓存
            if (window.compatibilityAdapter) {
                try {
                    const testUrl = await window.compatibilityAdapter.getMediaUrl(videoRecord);
                    console.log('🔄 CompatibilityAdapter测试URL:', testUrl);
                } catch (error) {
                    console.warn('⚠️ CompatibilityAdapter测试失败:', error.message);
                }
            }
            
            return newUrl;
        } else {
            console.error('❌ 无法生成有效的URL');
            return null;
        }
        
    } catch (error) {
        console.error('💥 修复过程中发生错误:', error);
        return null;
    }
}

async function testCurrentUrl() {
    console.log('🧪 测试当前URL生成...');
    
    if (window.compatibilityAdapter) {
        try {
            const currentUrl = await window.compatibilityAdapter.getMediaUrl(videoRecord);
            console.log('📹 当前生成的URL:', currentUrl);
            
            if (currentUrl) {
                // 测试URL可访问性
                try {
                    const response = await fetch(currentUrl, { method: 'HEAD' });
                    console.log(`📊 当前URL状态: ${response.status} ${response.statusText}`);
                    return response.ok;
                } catch (fetchError) {
                    console.warn('⚠️ 当前URL访问失败:', fetchError.message);
                    return false;
                }
            }
        } catch (error) {
            console.error('❌ 当前URL生成失败:', error.message);
            return false;
        }
    }
    
    return false;
}

// 主修复流程
async function main() {
    console.log('🚀 开始视频预览修复流程...');
    
    // 1. 测试当前状态
    const currentWorks = await testCurrentUrl();
    console.log(`📊 当前URL状态: ${currentWorks ? '✅ 正常' : '❌ 异常'}`);
    
    if (!currentWorks) {
        // 2. 执行修复
        const newUrl = await fixVideoPreview();
        
        if (newUrl) {
            console.log('🎉 修复完成！新URL:', newUrl);
            
            // 3. 再次测试
            const fixedWorks = await testCurrentUrl();
            console.log(`📊 修复后状态: ${fixedWorks ? '✅ 正常' : '❌ 仍有问题'}`);
            
            if (fixedWorks) {
                console.log('🎊 视频预览修复成功！');
                if (confirm('视频预览修复成功！是否刷新页面查看效果？')) {
                    window.location.reload();
                }
            } else {
                console.warn('😞 修复后仍有问题，可能需要检查缤纷云配置');
            }
        } else {
            console.error('💔 修复失败，请检查缤纷云配置');
        }
    } else {
        console.log('✨ 当前URL正常，无需修复');
    }
}

// 执行修复
main().catch(error => {
    console.error('💥 修复流程失败:', error);
});

// 导出函数供手动调用
window.fixVideoPreview = fixVideoPreview;
window.testVideoUrl = testCurrentUrl;
window.generateBinfenUrl = generateBinfenUrl;
