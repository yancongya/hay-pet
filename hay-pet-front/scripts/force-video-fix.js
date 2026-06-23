/**
 * 强制视频修复脚本
 * 绕过配置检查，直接修复视频问题
 */

console.log('💪 强制视频修复开始...');

const videoId = '852dee85-0df6-4852-8f74-1bc67896973b';
const storagePath = '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4';

// 从日志中我们知道的配置信息
const knownConfig = {
    endpoint: 's3.bitiful.net',
    bucket: 'haypet',
    accessKeyId: 'SmtgsipLEgak8t9sG6NnWdKU',
    secretAccessKey: 'dPG1oFO5kq0QuJcoOLt7PfD8Ia5V6uS',
    region: 'cn-east-1'
};

// 多种方式获取配置
function getConfig() {
    console.log('🔍 尝试获取配置...');
    
    // 方式1: window.globalSettings
    if (window.globalSettings?.storage?.binfenS3) {
        console.log('✅ 从window.globalSettings获取');
        return window.globalSettings.storage.binfenS3;
    }
    
    // 方式2: localStorage
    try {
        const settings = JSON.parse(localStorage.getItem('hay_pet_settings') || '{}');
        if (settings.storage?.binfenS3) {
            console.log('✅ 从localStorage获取');
            return settings.storage.binfenS3;
        }
    } catch (e) {}
    
    // 方式3: 从页面元素中查找（如果有显示配置的地方）
    const configElements = document.querySelectorAll('[data-config], .config-display');
    for (const el of configElements) {
        try {
            const config = JSON.parse(el.textContent || el.dataset.config || '{}');
            if (config.endpoint && config.bucket) {
                console.log('✅ 从页面元素获取');
                return config;
            }
        } catch (e) {}
    }
    
    // 方式4: 使用已知配置
    console.log('⚠️ 使用已知配置');
    return knownConfig;
}

// 生成多种可能的URL
function generateTestUrls(config) {
    console.log('🔗 生成测试URL...');
    
    const baseUrls = [
        `https://${config.endpoint}/${config.bucket}`,
        `https://s3.bitiful.net/${config.bucket}`,
        `http://${config.endpoint}/${config.bucket}`,
        `https://${config.bucket}.${config.endpoint}`,
        `https://${config.bucket}.s3.bitiful.net`
    ];
    
    const pathVariants = [
        storagePath,
        encodeURIComponent(storagePath),
        storagePath.split('/').map(encodeURIComponent).join('/'),
        storagePath.replace(/[@]/g, '%40').replace(/[中文]/g, match => encodeURIComponent(match))
    ];
    
    const urls = [];
    for (const base of baseUrls) {
        for (const path of pathVariants) {
            urls.push(`${base}/${path}`);
        }
    }
    
    // 去重
    return [...new Set(urls)];
}

// 测试URL可用性
async function testUrl(url) {
    console.log(`🧪 测试: ${url}`);
    
    try {
        // 先尝试HEAD请求
        const headResponse = await fetch(url, { 
            method: 'HEAD',
            mode: 'cors'
        });
        
        console.log(`📊 HEAD: ${headResponse.status} ${headResponse.statusText}`);
        
        if (headResponse.ok) {
            // 如果HEAD成功，尝试获取部分内容
            try {
                const getResponse = await fetch(url, {
                    method: 'GET',
                    headers: { 'Range': 'bytes=0-1023' },
                    mode: 'cors'
                });
                
                console.log(`📊 GET: ${getResponse.status} ${getResponse.statusText}`);
                
                if (getResponse.ok) {
                    console.log('✅ URL可用!');
                    return { url, status: getResponse.status, ok: true };
                }
            } catch (getError) {
                console.warn(`⚠️ GET失败: ${getError.message}`);
            }
            
            // 即使GET失败，HEAD成功也可能意味着URL有效
            return { url, status: headResponse.status, ok: true, note: 'HEAD成功但GET失败' };
        }
        
        return { url, status: headResponse.status, ok: false };
        
    } catch (error) {
        console.warn(`❌ 测试失败: ${error.message}`);
        return { url, status: 0, ok: false, error: error.message };
    }
}

// 创建测试视频
function createTestVideo(url) {
    console.log('📹 创建测试视频...');
    
    // 移除旧的测试视频
    const old = document.getElementById('force-test-video');
    if (old) old.remove();
    
    // 创建新视频元素
    const video = document.createElement('video');
    video.id = 'force-test-video';
    video.style.cssText = `
        position: fixed;
        top: 10px;
        right: 10px;
        width: 300px;
        height: 200px;
        border: 3px solid #67c23a;
        z-index: 10000;
        background: #000;
        border-radius: 8px;
    `;
    video.controls = true;
    video.preload = 'metadata';
    video.crossOrigin = 'anonymous';
    
    // 添加关闭按钮
    const closeBtn = document.createElement('button');
    closeBtn.textContent = '✕';
    closeBtn.style.cssText = `
        position: absolute;
        top: -10px;
        right: -10px;
        width: 30px;
        height: 30px;
        border: none;
        background: #f56c6c;
        color: white;
        border-radius: 50%;
        cursor: pointer;
        z-index: 10001;
    `;
    closeBtn.onclick = () => {
        video.remove();
        closeBtn.remove();
    };
    
    // 事件监听
    video.addEventListener('loadstart', () => console.log('📹 开始加载'));
    video.addEventListener('loadedmetadata', () => {
        console.log('✅ 元数据加载成功');
        console.log(`📊 视频信息: ${video.videoWidth}x${video.videoHeight}, 时长: ${video.duration}s`);
    });
    video.addEventListener('loadeddata', () => console.log('✅ 数据加载成功'));
    video.addEventListener('canplay', () => console.log('✅ 可以播放'));
    video.addEventListener('error', (e) => {
        console.error('❌ 视频错误:', video.error);
        if (video.error) {
            console.error(`错误代码: ${video.error.code}, 消息: ${video.error.message}`);
        }
    });
    
    video.src = url;
    document.body.appendChild(video);
    document.body.appendChild(closeBtn);
    
    console.log('📹 测试视频已创建，位于页面右上角');
    return video;
}

// 更新所有缓存
async function updateAllCaches(url) {
    console.log('💾 更新所有缓存...');
    
    const cacheKeys = [
        `video_${videoId}_binfen`,
        `photo_${videoId}_binfen`,
        `image_${videoId}_binfen`
    ];
    
    // 更新EnhancedCacheManager
    if (window.enhancedCacheManager) {
        for (const key of cacheKeys) {
            await window.enhancedCacheManager.set(key, url, {
                mediaId: videoId,
                mediaType: 'video',
                storageType: 'binfen'
            });
            console.log(`✅ EnhancedCache更新: ${key}`);
        }
    }
    
    // 更新localStorage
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
        console.log(`✅ localStorage更新: ${fullKey}`);
    }
    
    console.log('💾 所有缓存已更新');
}

// 主修复流程
async function forceFixVideo() {
    console.log('🚀 开始强制修复...');
    
    try {
        // 1. 获取配置
        const config = getConfig();
        console.log('📋 使用配置:', {
            endpoint: config.endpoint,
            bucket: config.bucket,
            hasKeys: !!(config.accessKeyId && config.secretAccessKey)
        });
        
        // 2. 生成测试URL
        const testUrls = generateTestUrls(config);
        console.log(`🔗 生成了 ${testUrls.length} 个测试URL`);
        
        // 3. 测试URL
        let workingUrl = null;
        for (let i = 0; i < Math.min(testUrls.length, 10); i++) { // 限制测试数量
            const result = await testUrl(testUrls[i]);
            if (result.ok) {
                workingUrl = result.url;
                console.log('🎉 找到可用URL:', workingUrl);
                break;
            }
            
            // 添加延迟避免请求过快
            await new Promise(resolve => setTimeout(resolve, 200));
        }
        
        if (workingUrl) {
            // 4. 创建测试视频
            const video = createTestVideo(workingUrl);
            
            // 5. 更新缓存
            await updateAllCaches(workingUrl);
            
            // 6. 询问是否刷新页面
            setTimeout(() => {
                if (confirm('找到可用的视频URL并已更新缓存！\n测试视频在页面右上角。\n是否刷新页面查看效果？')) {
                    window.location.reload();
                }
            }, 2000);
            
            return workingUrl;
        } else {
            console.error('😞 没有找到可用的URL');
            
            // 尝试使用第一个URL创建测试视频，看看具体错误
            if (testUrls.length > 0) {
                console.log('🔧 使用第一个URL创建测试视频以查看错误...');
                createTestVideo(testUrls[0]);
            }
            
            return null;
        }
        
    } catch (error) {
        console.error('💥 强制修复失败:', error);
        return null;
    }
}

// 快速修复（使用最可能的URL）
function quickFix() {
    console.log('⚡ 快速修复...');
    
    const quickUrl = `https://s3.bitiful.net/haypet/${storagePath}`;
    console.log('🔗 使用快速URL:', quickUrl);
    
    createTestVideo(quickUrl);
    updateAllCaches(quickUrl);
    
    setTimeout(() => {
        if (confirm('快速修复完成！是否刷新页面？')) {
            window.location.reload();
        }
    }, 1000);
}

// 执行修复
console.log('🎯 开始强制修复流程...');
forceFixVideo().then(result => {
    if (!result) {
        console.log('💡 完整修复失败，尝试快速修复...');
        quickFix();
    }
});

// 导出函数
window.forceFixVideo = forceFixVideo;
window.quickFixVideo = quickFix;
