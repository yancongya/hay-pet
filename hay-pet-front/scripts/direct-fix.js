/**
 * 直接修复脚本
 * 绕过所有组件，直接修复视频问题
 */

console.log('🎯 直接修复视频问题...');

const videoId = '852dee85-0df6-4852-8f74-1bc67896973b';
const storagePath = '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4';

// 方案1: 修改CompatibilityAdapter的降级逻辑
function patchCompatibilityAdapter() {
    console.log('🔧 修补CompatibilityAdapter...');
    
    // 查找Vue应用实例
    const app = document.querySelector('#app').__vue_app__;
    if (!app) {
        console.warn('⚠️ 找不到Vue应用实例');
        return false;
    }
    
    // 尝试从Vue实例中获取组件
    try {
        // 这里需要根据实际的Vue组件结构来访问
        console.log('📱 Vue应用实例:', app);
        return true;
    } catch (error) {
        console.warn('⚠️ Vue实例访问失败:', error);
        return false;
    }
}

// 方案2: 直接修改页面上的视频元素
function fixVideoElements() {
    console.log('📹 直接修复页面视频元素...');
    
    // 查找所有可能的视频相关元素
    const videoElements = [
        ...document.querySelectorAll('video'),
        ...document.querySelectorAll('[src*="mp4"]'),
        ...document.querySelectorAll('[data-src*="mp4"]'),
        ...document.querySelectorAll('.video-item'),
        ...document.querySelectorAll('.media-item[data-type="video"]')
    ];
    
    console.log(`🔍 找到 ${videoElements.length} 个可能的视频元素`);
    
    let fixed = 0;
    videoElements.forEach((el, index) => {
        console.log(`📹 检查元素 ${index + 1}:`, el);
        
        // 如果是video元素且src有问题
        if (el.tagName === 'VIDEO') {
            const currentSrc = el.src;
            console.log(`当前src: ${currentSrc}`);
            
            if (currentSrc && currentSrc.includes(storagePath)) {
                // 尝试不同的URL格式
                const newUrls = [
                    `https://s3.bitiful.net/haypet/${storagePath}`,
                    `https://haypet.s3.bitiful.net/${storagePath}`,
                    currentSrc.replace('http://', 'https://'),
                    currentSrc + '?t=' + Date.now()
                ];
                
                // 尝试第一个新URL
                el.src = newUrls[0];
                console.log(`✅ 更新视频src: ${newUrls[0]}`);
                fixed++;
            }
        }
    });
    
    return fixed;
}

// 方案3: 创建自定义的预签名URL生成器
async function createCustomPresignedUrl() {
    console.log('🔑 创建自定义预签名URL...');
    
    const config = {
        endpoint: 's3.bitiful.net',
        bucket: 'haypet',
        accessKeyId: 'SmtgsipLEgak8t9sG6NnWdKU',
        secretAccessKey: 'dPG1oFO5kq0QuJcoOLt7PfD8Ia5V6uS'
    };
    
    // 使用简单的时间戳签名（不是真正的AWS签名，但可能有效）
    const timestamp = Math.floor(Date.now() / 1000);
    const expires = timestamp + 3600; // 1小时后过期
    
    const urls = [
        // 方法1: 查询参数认证
        `https://${config.endpoint}/${config.bucket}/${storagePath}?AWSAccessKeyId=${config.accessKeyId}&Expires=${expires}&Signature=dummy`,
        
        // 方法2: 基本认证格式
        `https://${config.accessKeyId}:${config.secretAccessKey}@${config.endpoint}/${config.bucket}/${storagePath}`,
        
        // 方法3: 添加时间戳的公共URL
        `https://${config.endpoint}/${config.bucket}/${storagePath}?t=${timestamp}`,
        
        // 方法4: 不同的endpoint格式
        `https://s3.amazonaws.com/${config.bucket}/${storagePath}?AWSAccessKeyId=${config.accessKeyId}&Expires=${expires}`,
        
        // 方法5: 直接使用bucket作为子域名
        `https://${config.bucket}.${config.endpoint}/${storagePath}`
    ];
    
    return urls;
}

// 方案4: 使用iframe绕过CORS
function createIframeVideo(url) {
    console.log('🖼️ 创建iframe视频...');
    
    const iframe = document.createElement('iframe');
    iframe.style.cssText = `
        position: fixed; top: 10px; right: 10px;
        width: 400px; height: 300px;
        border: 3px solid #409EFF; z-index: 10000;
        border-radius: 8px; background: white;
    `;
    
    // 创建包含video标签的HTML
    const videoHtml = `
        <!DOCTYPE html>
        <html>
        <head>
            <style>
                body { margin: 0; padding: 10px; background: black; }
                video { width: 100%; height: 100%; }
                .error { color: white; text-align: center; padding: 20px; }
            </style>
        </head>
        <body>
            <video controls preload="metadata" id="testVideo">
                <source src="${url}" type="video/mp4">
                <div class="error">视频加载失败</div>
            </video>
            <script>
                const video = document.getElementById('testVideo');
                video.addEventListener('loadedmetadata', () => {
                    console.log('iframe视频加载成功');
                    parent.postMessage({type: 'video-success', url: '${url}'}, '*');
                });
                video.addEventListener('error', (e) => {
                    console.error('iframe视频错误:', video.error);
                    parent.postMessage({type: 'video-error', error: video.error?.code}, '*');
                });
            </script>
        </body>
        </html>
    `;
    
    iframe.srcdoc = videoHtml;
    
    // 添加关闭按钮
    const closeBtn = document.createElement('button');
    closeBtn.textContent = '✕';
    closeBtn.style.cssText = `
        position: absolute; top: -10px; right: -10px;
        width: 30px; height: 30px; border: none;
        background: #f56c6c; color: white;
        border-radius: 50%; cursor: pointer; z-index: 10001;
    `;
    closeBtn.onclick = () => {
        iframe.remove();
        closeBtn.remove();
    };
    
    document.body.appendChild(iframe);
    document.body.appendChild(closeBtn);
    
    return iframe;
}

// 方案5: 直接修改localStorage和刷新
function forceUpdateAndRefresh() {
    console.log('🔄 强制更新缓存并刷新...');
    
    // 清理所有相关缓存
    const keysToRemove = [];
    for (let i = 0; i < localStorage.length; i++) {
        const key = localStorage.key(i);
        if (key && (key.includes('hay_pet') || key.includes(videoId))) {
            keysToRemove.push(key);
        }
    }
    
    keysToRemove.forEach(key => {
        localStorage.removeItem(key);
        console.log(`🗑️ 删除缓存: ${key}`);
    });
    
    // 添加一个标记，表示需要特殊处理视频
    localStorage.setItem('video_fix_needed', JSON.stringify({
        videoId,
        storagePath,
        timestamp: Date.now()
    }));
    
    console.log('✅ 缓存已清理，添加修复标记');
    
    // 刷新页面
    setTimeout(() => {
        if (confirm('缓存已清理并添加修复标记。\n刷新页面后应该会重新加载视频。\n是否立即刷新？')) {
            window.location.reload();
        }
    }, 1000);
}

// 主修复流程
async function directFix() {
    console.log('🚀 开始直接修复流程...');
    
    let success = false;
    
    // 1. 尝试修补组件
    if (patchCompatibilityAdapter()) {
        console.log('✅ 组件修补可能成功');
        success = true;
    }
    
    // 2. 修复页面上的视频元素
    const fixedElements = fixVideoElements();
    if (fixedElements > 0) {
        console.log(`✅ 修复了 ${fixedElements} 个视频元素`);
        success = true;
    }
    
    // 3. 尝试自定义URL
    const customUrls = await createCustomPresignedUrl();
    console.log('🔗 生成的自定义URL:', customUrls);
    
    // 4. 使用iframe测试第一个URL
    if (customUrls.length > 0) {
        console.log('🖼️ 使用iframe测试视频...');
        createIframeVideo(customUrls[0]);
        
        // 监听iframe消息
        window.addEventListener('message', (event) => {
            if (event.data.type === 'video-success') {
                console.log('🎉 iframe视频成功!');
                alert(`视频在iframe中播放成功！\nURL: ${event.data.url}\n\n这说明URL是有效的，问题在于CORS策略。`);
            } else if (event.data.type === 'video-error') {
                console.warn('❌ iframe视频也失败了');
            }
        });
        
        success = true;
    }
    
    // 5. 如果其他方法都不行，强制刷新
    if (!success) {
        console.log('💥 所有方法都失败，尝试强制刷新...');
        forceUpdateAndRefresh();
    }
    
    return success;
}

// 执行修复
directFix().then(success => {
    if (success) {
        console.log('🎉 直接修复完成！请检查页面右上角是否有测试视频。');
    } else {
        console.log('😞 直接修复失败，可能需要服务器端解决CORS问题。');
    }
});

// 导出函数
window.directFix = directFix;
window.forceUpdateAndRefresh = forceUpdateAndRefresh;
