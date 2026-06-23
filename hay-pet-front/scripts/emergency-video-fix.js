/**
 * 紧急视频修复脚本
 * 处理配置不可用的情况
 */

console.log('🚨 紧急视频修复开始...');

// 视频记录信息
const videoRecord = {
    id: '852dee85-0df6-4852-8f74-1bc67896973b',
    name: '10000钻-花书幻境_预览.mp4',
    storage_path: '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4',
    storage_type: 'binfen',
    media_type: 'video'
};

// 检查配置的多种方式
function getBinfenConfig() {
    console.log('🔍 检查缤纷云配置...');
    
    // 方式1: 检查window.globalSettings
    if (window.globalSettings?.storage?.binfenS3) {
        console.log('✅ 从window.globalSettings获取配置');
        return window.globalSettings.storage.binfenS3;
    }
    
    // 方式2: 检查localStorage
    try {
        const settingsStr = localStorage.getItem('hay_pet_settings');
        if (settingsStr) {
            const settings = JSON.parse(settingsStr);
            if (settings.storage?.binfenS3) {
                console.log('✅ 从localStorage获取配置');
                return settings.storage.binfenS3;
            }
        }
    } catch (error) {
        console.warn('⚠️ localStorage配置解析失败:', error);
    }
    
    // 方式3: 手动输入配置（如果其他方式都失败）
    console.warn('⚠️ 无法自动获取配置，需要手动输入');
    return null;
}

// 手动配置输入
function getManualConfig() {
    console.log('📝 请手动输入缤纷云配置...');
    
    const endpoint = prompt('请输入缤纷云Endpoint (例如: s3.bitiful.net):');
    const bucket = prompt('请输入缤纷云Bucket名称 (例如: haypet):');
    const accessKeyId = prompt('请输入Access Key ID:');
    const secretAccessKey = prompt('请输入Secret Access Key:');
    
    if (endpoint && bucket && accessKeyId && secretAccessKey) {
        return {
            endpoint,
            bucket,
            accessKeyId,
            secretAccessKey,
            region: 'cn-east-1'
        };
    }
    
    return null;
}

// 生成视频URL
async function generateVideoUrl(config, storagePath) {
    console.log('🔗 生成视频URL...');
    
    try {
        // 方法1: 构建公共URL
        let endpoint = config.endpoint.replace(/\/$/, '');
        if (!endpoint.startsWith('http://') && !endpoint.startsWith('https://')) {
            endpoint = `https://${endpoint}`;
        }
        
        const publicUrl = `${endpoint}/${config.bucket}/${storagePath}`;
        console.log('🌐 构建的公共URL:', publicUrl);
        
        // 测试URL可访问性
        try {
            console.log('🧪 测试URL可访问性...');
            const response = await fetch(publicUrl, { method: 'HEAD' });
            console.log(`📊 URL状态: ${response.status} ${response.statusText}`);
            
            if (response.ok) {
                console.log('✅ 公共URL可访问');
                return publicUrl;
            } else {
                console.warn('⚠️ 公共URL不可访问，尝试其他方法');
            }
        } catch (fetchError) {
            console.warn('⚠️ URL访问测试失败:', fetchError.message);
        }
        
        // 方法2: 尝试使用预签名URL（如果有AWS SDK）
        if (window.AWS || window.awsSDK) {
            console.log('🔑 尝试生成预签名URL...');
            try {
                // 这里可以添加AWS SDK的预签名URL生成逻辑
                // 但由于复杂性，我们先使用公共URL
            } catch (awsError) {
                console.warn('⚠️ AWS SDK方法失败:', awsError.message);
            }
        }
        
        // 返回公共URL作为降级方案
        return publicUrl;
        
    } catch (error) {
        console.error('💥 URL生成失败:', error);
        return null;
    }
}

// 更新缓存
async function updateCache(videoId, url) {
    console.log('💾 更新缓存...');
    
    const cacheKeys = [
        `video_${videoId}_binfen`,
        `photo_${videoId}_binfen`,
        `image_${videoId}_binfen`
    ];
    
    // 清理旧缓存
    if (window.enhancedCacheManager) {
        for (const key of cacheKeys) {
            await window.enhancedCacheManager.set(key, null);
            console.log(`🗑️ 清理缓存: ${key}`);
        }
        
        // 设置新缓存
        await window.enhancedCacheManager.set(`video_${videoId}_binfen`, url, {
            mediaId: videoId,
            mediaType: 'video',
            storageType: 'binfen'
        });
        console.log('✅ 新URL已缓存');
    }
    
    // 更新localStorage缓存
    const cachePrefix = 'hay_pet_photo_cache_';
    for (const key of cacheKeys) {
        const fullKey = cachePrefix + key;
        const cacheData = {
            value: url,
            timestamp: Date.now(),
            accessCount: 1,
            lastAccess: Date.now(),
            mediaId: videoId,
            mediaType: 'video',
            storageType: 'binfen'
        };
        localStorage.setItem(fullKey, JSON.stringify(cacheData));
        console.log(`💾 localStorage缓存已更新: ${fullKey}`);
    }
}

// 测试修复结果
async function testFix(url) {
    console.log('🧪 测试修复结果...');
    
    if (!url) {
        console.error('❌ 没有URL可测试');
        return false;
    }
    
    try {
        const response = await fetch(url, { method: 'HEAD' });
        console.log(`📊 修复后URL状态: ${response.status} ${response.statusText}`);
        return response.ok;
    } catch (error) {
        console.error('❌ 修复后URL测试失败:', error.message);
        return false;
    }
}

// 主修复流程
async function emergencyFix() {
    console.log('🚀 开始紧急修复流程...');
    
    try {
        // 1. 获取配置
        let config = getBinfenConfig();
        
        if (!config) {
            console.warn('⚠️ 自动获取配置失败，尝试手动输入');
            config = getManualConfig();
            
            if (!config) {
                console.error('❌ 无法获取缤纷云配置，修复失败');
                alert('无法获取缤纷云配置，请检查设置页面的配置是否正确');
                return false;
            }
        }
        
        console.log('✅ 配置获取成功:', {
            endpoint: config.endpoint,
            bucket: config.bucket,
            hasAccessKey: !!config.accessKeyId
        });
        
        // 2. 生成URL
        const newUrl = await generateVideoUrl(config, videoRecord.storage_path);
        
        if (!newUrl) {
            console.error('❌ URL生成失败');
            return false;
        }
        
        // 3. 更新缓存
        await updateCache(videoRecord.id, newUrl);
        
        // 4. 测试结果
        const success = await testFix(newUrl);
        
        if (success) {
            console.log('🎉 紧急修复成功！');
            console.log('🔗 新的视频URL:', newUrl);
            
            // 5. 尝试触发页面刷新
            if (confirm('视频修复成功！是否刷新页面查看效果？')) {
                window.location.reload();
            }
            
            return true;
        } else {
            console.warn('😞 修复完成但URL仍不可访问，可能需要检查缤纷云配置');
            return false;
        }
        
    } catch (error) {
        console.error('💥 紧急修复失败:', error);
        return false;
    }
}

// 快速修复（使用已知配置）
function quickFix() {
    console.log('⚡ 快速修复（使用默认配置）...');
    
    // 使用常见的缤纷云配置
    const defaultConfig = {
        endpoint: 's3.bitiful.net',
        bucket: 'haypet'
    };
    
    const quickUrl = `https://${defaultConfig.endpoint}/${defaultConfig.bucket}/${videoRecord.storage_path}`;
    console.log('🔗 快速生成的URL:', quickUrl);
    
    // 更新缓存
    updateCache(videoRecord.id, quickUrl);
    
    console.log('⚡ 快速修复完成！');
    if (confirm('快速修复完成！是否刷新页面查看效果？')) {
        window.location.reload();
    }
}

// 执行修复
console.log('🎯 选择修复方式:');
console.log('1. emergencyFix() - 完整修复流程');
console.log('2. quickFix() - 快速修复');

// 自动执行紧急修复
emergencyFix().then(success => {
    if (!success) {
        console.log('💡 完整修复失败，尝试快速修复...');
        quickFix();
    }
});

// 导出函数供手动调用
window.emergencyFix = emergencyFix;
window.quickFix = quickFix;
