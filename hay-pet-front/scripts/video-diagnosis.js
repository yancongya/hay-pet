/**
 * 视频诊断脚本
 * 深度诊断视频无法播放的问题
 */

console.log('🔬 开始视频深度诊断...');

const videoId = '852dee85-0df6-4852-8f74-1bc67896973b';
const storagePath = '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4';

// 1. 检查缓存中的URL
async function checkCachedUrl() {
    console.log('💾 检查缓存中的URL...');
    
    if (window.enhancedCacheManager) {
        const cacheKey = `video_${videoId}_binfen`;
        const cached = await window.enhancedCacheManager.get(cacheKey);
        console.log(`📦 缓存内容 (${cacheKey}):`, cached);
        return cached;
    }
    
    return null;
}

// 2. 测试不同的URL格式
async function testDifferentUrls() {
    console.log('🧪 测试不同的URL格式...');
    
    const config = window.globalSettings?.storage?.binfenS3;
    if (!config) {
        console.error('❌ 缤纷云配置不可用');
        return [];
    }
    
    const urls = [
        // 公共URL
        `https://${config.endpoint}/${config.bucket}/${storagePath}`,
        // 不同的endpoint格式
        `https://s3.bitiful.net/${config.bucket}/${storagePath}`,
        // URL编码版本
        `https://${config.endpoint}/${config.bucket}/${encodeURIComponent(storagePath)}`,
        // 分段编码
        `https://${config.endpoint}/${config.bucket}/${storagePath.split('/').map(encodeURIComponent).join('/')}`
    ];
    
    const results = [];
    
    for (let i = 0; i < urls.length; i++) {
        const url = urls[i];
        console.log(`🔗 测试URL ${i + 1}: ${url}`);
        
        try {
            // HEAD请求测试
            const headResponse = await fetch(url, { method: 'HEAD' });
            console.log(`📊 HEAD状态: ${headResponse.status} ${headResponse.statusText}`);
            
            const result = {
                url,
                headStatus: headResponse.status,
                headOk: headResponse.ok,
                headers: Object.fromEntries(headResponse.headers.entries()),
                canAccess: false,
                error: null
            };
            
            // 如果HEAD成功，尝试GET请求获取部分内容
            if (headResponse.ok) {
                try {
                    const getResponse = await fetch(url, {
                        method: 'GET',
                        headers: { 'Range': 'bytes=0-1023' } // 只获取前1KB
                    });
                    result.canAccess = getResponse.ok;
                    result.getStatus = getResponse.status;
                    console.log(`📊 GET状态: ${getResponse.status} ${getResponse.statusText}`);
                } catch (getError) {
                    result.error = getError.message;
                    console.warn(`⚠️ GET请求失败: ${getError.message}`);
                }
            }
            
            results.push(result);
            
        } catch (error) {
            console.error(`❌ URL ${i + 1} 测试失败: ${error.message}`);
            results.push({
                url,
                headStatus: 0,
                headOk: false,
                canAccess: false,
                error: error.message
            });
        }
    }
    
    return results;
}

// 3. 测试CompatibilityAdapter生成的URL
async function testCompatibilityAdapter() {
    console.log('🔄 测试CompatibilityAdapter...');
    
    const testMedia = {
        id: videoId,
        name: '10000钻-花书幻境_预览.mp4',
        url: storagePath,
        storage_path: storagePath,
        storage_type: 'binfen',
        media_type: 'video'
    };
    
    if (window.compatibilityAdapter) {
        try {
            const url = await window.compatibilityAdapter.getMediaUrl(testMedia);
            console.log('✅ CompatibilityAdapter生成URL:', url);
            
            if (url) {
                // 测试这个URL
                try {
                    const response = await fetch(url, { method: 'HEAD' });
                    console.log(`📊 CompatibilityAdapter URL状态: ${response.status} ${response.statusText}`);
                    return { url, status: response.status, ok: response.ok };
                } catch (fetchError) {
                    console.warn('⚠️ CompatibilityAdapter URL访问失败:', fetchError.message);
                    return { url, error: fetchError.message };
                }
            }
        } catch (error) {
            console.error('❌ CompatibilityAdapter失败:', error.message);
            return { error: error.message };
        }
    } else {
        console.warn('⚠️ CompatibilityAdapter不可用');
        return { error: 'CompatibilityAdapter不可用' };
    }
}

// 4. 测试预签名URL生成
async function testPresignedUrl() {
    console.log('🔑 测试预签名URL生成...');
    
    const config = window.globalSettings?.storage?.binfenS3;
    if (!config) {
        console.error('❌ 缤纷云配置不可用');
        return null;
    }
    
    try {
        // 尝试使用StorageManager生成预签名URL
        if (window.storageManager) {
            const presignedUrl = await window.storageManager.getUrl(storagePath, 'binfen');
            console.log('✅ 预签名URL:', presignedUrl);
            
            if (presignedUrl) {
                // 测试预签名URL
                try {
                    const response = await fetch(presignedUrl, { method: 'HEAD' });
                    console.log(`📊 预签名URL状态: ${response.status} ${response.statusText}`);
                    return { url: presignedUrl, status: response.status, ok: response.ok };
                } catch (fetchError) {
                    console.warn('⚠️ 预签名URL访问失败:', fetchError.message);
                    return { url: presignedUrl, error: fetchError.message };
                }
            }
        }
    } catch (error) {
        console.error('❌ 预签名URL生成失败:', error.message);
        return { error: error.message };
    }
    
    return null;
}

// 5. 检查CORS和安全策略
function checkCorsAndSecurity() {
    console.log('🛡️ 检查CORS和安全策略...');
    
    const issues = [];
    
    // 检查是否在HTTPS环境
    if (location.protocol !== 'https:') {
        issues.push('⚠️ 当前不在HTTPS环境，可能影响媒体加载');
    }
    
    // 检查Content Security Policy
    const metaTags = document.querySelectorAll('meta[http-equiv="Content-Security-Policy"]');
    if (metaTags.length > 0) {
        issues.push('⚠️ 检测到CSP策略，可能限制外部资源加载');
    }
    
    // 检查浏览器控制台错误
    console.log('📋 请检查浏览器控制台是否有CORS或安全相关错误');
    
    return issues;
}

// 6. 创建测试视频元素
function createTestVideoElement(url) {
    console.log('📹 创建测试视频元素...');
    
    // 移除之前的测试元素
    const existingTest = document.getElementById('video-test-element');
    if (existingTest) {
        existingTest.remove();
    }
    
    // 创建新的测试视频元素
    const video = document.createElement('video');
    video.id = 'video-test-element';
    video.style.cssText = `
        position: fixed;
        top: 10px;
        right: 10px;
        width: 200px;
        height: 150px;
        border: 2px solid #409EFF;
        z-index: 9999;
        background: black;
    `;
    video.controls = true;
    video.preload = 'metadata';
    
    // 添加事件监听器
    video.addEventListener('loadstart', () => console.log('📹 视频开始加载'));
    video.addEventListener('loadedmetadata', () => console.log('✅ 视频元数据加载成功'));
    video.addEventListener('loadeddata', () => console.log('✅ 视频数据加载成功'));
    video.addEventListener('canplay', () => console.log('✅ 视频可以播放'));
    video.addEventListener('error', (e) => {
        console.error('❌ 视频加载错误:', e);
        console.error('❌ 视频错误详情:', video.error);
    });
    
    video.src = url;
    document.body.appendChild(video);
    
    console.log('📹 测试视频元素已创建，位于页面右上角');
    return video;
}

// 主诊断流程
async function runDiagnosis() {
    console.log('🚀 开始完整诊断流程...');
    
    const results = {
        cachedUrl: null,
        urlTests: [],
        compatibilityAdapter: null,
        presignedUrl: null,
        securityIssues: [],
        bestUrl: null
    };
    
    try {
        // 1. 检查缓存
        results.cachedUrl = await checkCachedUrl();
        
        // 2. 测试不同URL格式
        results.urlTests = await testDifferentUrls();
        
        // 3. 测试CompatibilityAdapter
        results.compatibilityAdapter = await testCompatibilityAdapter();
        
        // 4. 测试预签名URL
        results.presignedUrl = await testPresignedUrl();
        
        // 5. 检查安全问题
        results.securityIssues = checkCorsAndSecurity();
        
        // 6. 找到最佳URL
        const workingUrls = results.urlTests.filter(test => test.canAccess);
        if (workingUrls.length > 0) {
            results.bestUrl = workingUrls[0].url;
            console.log('✅ 找到可用URL:', results.bestUrl);
            
            // 创建测试视频元素
            createTestVideoElement(results.bestUrl);
        } else if (results.compatibilityAdapter?.url && results.compatibilityAdapter.ok) {
            results.bestUrl = results.compatibilityAdapter.url;
            console.log('✅ 使用CompatibilityAdapter URL:', results.bestUrl);
            createTestVideoElement(results.bestUrl);
        } else if (results.presignedUrl?.url && results.presignedUrl.ok) {
            results.bestUrl = results.presignedUrl.url;
            console.log('✅ 使用预签名URL:', results.bestUrl);
            createTestVideoElement(results.bestUrl);
        } else {
            console.error('❌ 没有找到可用的URL');
        }
        
        // 输出诊断报告
        console.log('📋 诊断报告:', results);
        
        return results;
        
    } catch (error) {
        console.error('💥 诊断过程中发生错误:', error);
        return results;
    }
}

// 执行诊断
runDiagnosis().then(results => {
    console.log('🎉 诊断完成！');
    
    if (results.bestUrl) {
        console.log('💡 建议使用URL:', results.bestUrl);
        
        // 询问是否更新缓存
        if (confirm('找到可用的视频URL！是否更新缓存并刷新页面？')) {
            // 更新缓存
            if (window.enhancedCacheManager) {
                window.enhancedCacheManager.set(`video_${videoId}_binfen`, results.bestUrl);
            }
            
            // 更新localStorage缓存
            const cacheData = {
                value: results.bestUrl,
                timestamp: Date.now(),
                accessCount: 1,
                lastAccess: Date.now()
            };
            localStorage.setItem(`hay_pet_photo_cache_video_${videoId}_binfen`, JSON.stringify(cacheData));
            
            setTimeout(() => window.location.reload(), 1000);
        }
    } else {
        console.log('😞 没有找到可用的URL，请检查缤纷云配置和网络连接');
    }
});

// 导出函数供手动调用
window.runVideoDiagnosis = runDiagnosis;
window.createTestVideo = createTestVideoElement;
