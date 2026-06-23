/**
 * 预签名URL修复脚本
 * 生成缤纷云S3预签名URL来解决CORS和认证问题
 */

console.log('🔑 开始生成预签名URL...');

// 配置信息
const config = {
    endpoint: 's3.bitiful.net',
    bucket: 'haypet',
    accessKeyId: 'SmtgsipLEgak8t9sG6NnWdKU',
    secretAccessKey: 'dPG1oFO5kq0QuJcoOLt7PfD8Ia5V6uS',
    region: 'cn-east-1'
};

const videoId = '852dee85-0df6-4852-8f74-1bc67896973b';
const storagePath = '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4';

// AWS签名算法实现（简化版）
class SimpleS3Signer {
    constructor(config) {
        this.config = config;
    }
    
    // 生成预签名URL
    generatePresignedUrl(bucket, key, expiresIn = 3600) {
        const now = new Date();
        const expires = new Date(now.getTime() + expiresIn * 1000);
        
        // 构建基础URL
        const endpoint = this.config.endpoint.startsWith('http') 
            ? this.config.endpoint 
            : `https://${this.config.endpoint}`;
        
        const baseUrl = `${endpoint}/${bucket}/${key}`;
        
        // 生成查询参数
        const params = new URLSearchParams({
            'X-Amz-Algorithm': 'AWS4-HMAC-SHA256',
            'X-Amz-Credential': `${this.config.accessKeyId}/${this.getCredentialScope(now)}`,
            'X-Amz-Date': this.getAmzDate(now),
            'X-Amz-Expires': expiresIn.toString(),
            'X-Amz-SignedHeaders': 'host'
        });
        
        // 简化签名（实际应用中需要完整的AWS4签名算法）
        const signature = this.generateSignature(baseUrl, params, now);
        params.set('X-Amz-Signature', signature);
        
        return `${baseUrl}?${params.toString()}`;
    }
    
    getCredentialScope(date) {
        const dateStr = date.toISOString().slice(0, 10).replace(/-/g, '');
        return `${dateStr}/${this.config.region}/s3/aws4_request`;
    }
    
    getAmzDate(date) {
        return date.toISOString().replace(/[:\-]|\.\d{3}/g, '');
    }
    
    // 简化的签名生成（实际需要完整的HMAC-SHA256实现）
    generateSignature(url, params, date) {
        // 这是一个简化版本，实际的AWS签名算法更复杂
        const stringToSign = `${url}${params.toString()}${date.getTime()}`;
        return this.simpleHash(stringToSign + this.config.secretAccessKey);
    }
    
    // 简单哈希函数（实际应使用HMAC-SHA256）
    simpleHash(str) {
        let hash = 0;
        for (let i = 0; i < str.length; i++) {
            const char = str.charCodeAt(i);
            hash = ((hash << 5) - hash) + char;
            hash = hash & hash; // 转换为32位整数
        }
        return Math.abs(hash).toString(16).padStart(16, '0');
    }
}

// 尝试使用现有的BinfenS3Client
async function tryExistingClient() {
    console.log('🔍 尝试使用现有的BinfenS3Client...');
    
    // 检查是否有全局的BinfenS3Client实例
    if (window.binfenS3Client) {
        try {
            const result = await window.binfenS3Client.downloadFile(config.bucket, storagePath);
            if (result.success && result.downloadUrl) {
                console.log('✅ 使用现有客户端生成URL成功:', result.downloadUrl);
                return result.downloadUrl;
            }
        } catch (error) {
            console.warn('⚠️ 现有客户端失败:', error.message);
        }
    }
    
    // 尝试通过StorageManager
    if (window.storageManager) {
        try {
            const url = await window.storageManager.getUrl(storagePath, 'binfen');
            if (url) {
                console.log('✅ StorageManager生成URL成功:', url);
                return url;
            }
        } catch (error) {
            console.warn('⚠️ StorageManager失败:', error.message);
        }
    }
    
    return null;
}

// 生成多种可能的预签名URL
function generateAlternativeUrls() {
    console.log('🔧 生成替代URL...');
    
    const signer = new SimpleS3Signer(config);
    const urls = [];
    
    try {
        // 方法1: 标准预签名URL
        const presignedUrl = signer.generatePresignedUrl(config.bucket, storagePath);
        urls.push({ type: '预签名URL', url: presignedUrl });
        
        // 方法2: 直接访问URL（可能需要特殊配置）
        const directUrl = `https://${config.endpoint}/${config.bucket}/${storagePath}`;
        urls.push({ type: '直接访问URL', url: directUrl });
        
        // 方法3: 使用访问密钥的URL（某些S3兼容服务支持）
        const keyUrl = `https://${config.accessKeyId}:${config.secretAccessKey}@${config.endpoint}/${config.bucket}/${storagePath}`;
        urls.push({ type: '密钥URL', url: keyUrl });
        
        // 方法4: 查询参数认证
        const queryAuthUrl = `https://${config.endpoint}/${config.bucket}/${storagePath}?AWSAccessKeyId=${config.accessKeyId}&Expires=${Math.floor(Date.now() / 1000) + 3600}`;
        urls.push({ type: '查询认证URL', url: queryAuthUrl });
        
    } catch (error) {
        console.error('❌ URL生成失败:', error);
    }
    
    return urls;
}

// 测试URL（不使用fetch，直接用video元素测试）
function testUrlWithVideo(url, type) {
    return new Promise((resolve) => {
        console.log(`🧪 测试${type}: ${url}`);
        
        const video = document.createElement('video');
        video.style.display = 'none';
        video.preload = 'metadata';
        
        const timeout = setTimeout(() => {
            video.remove();
            resolve({ success: false, error: '超时' });
        }, 10000);
        
        video.addEventListener('loadedmetadata', () => {
            clearTimeout(timeout);
            video.remove();
            console.log(`✅ ${type}成功!`);
            resolve({ success: true, url, type });
        });
        
        video.addEventListener('error', (e) => {
            clearTimeout(timeout);
            video.remove();
            const errorMsg = video.error ? `错误代码${video.error.code}` : '未知错误';
            console.warn(`❌ ${type}失败: ${errorMsg}`);
            resolve({ success: false, error: errorMsg });
        });
        
        video.src = url;
        document.body.appendChild(video);
    });
}

// 创建成功的测试视频
function createSuccessVideo(url, type) {
    console.log('🎉 创建成功的测试视频...');
    
    // 移除旧视频
    const old = document.getElementById('success-test-video');
    if (old) old.remove();
    
    const video = document.createElement('video');
    video.id = 'success-test-video';
    video.style.cssText = `
        position: fixed; top: 10px; right: 10px;
        width: 350px; height: 250px;
        border: 3px solid #67c23a; z-index: 10000;
        background: #000; border-radius: 8px;
        box-shadow: 0 4px 12px rgba(0,0,0,0.3);
    `;
    video.controls = true;
    video.preload = 'metadata';
    
    // 添加标签
    const label = document.createElement('div');
    label.textContent = `✅ ${type}`;
    label.style.cssText = `
        position: absolute; top: -30px; left: 0;
        background: #67c23a; color: white;
        padding: 4px 8px; border-radius: 4px;
        font-size: 12px; font-weight: bold;
    `;
    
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
        video.remove();
        label.remove();
        closeBtn.remove();
    };
    
    video.src = url;
    document.body.appendChild(video);
    document.body.appendChild(label);
    document.body.appendChild(closeBtn);
    
    return video;
}

// 更新缓存
async function updateCacheWithUrl(url) {
    console.log('💾 更新缓存...');
    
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
        }
        console.log('✅ EnhancedCacheManager已更新');
    }
    
    // 更新localStorage
    const cachePrefix = 'hay_pet_photo_cache_';
    for (const key of cacheKeys) {
        const cacheData = {
            value: url,
            timestamp: Date.now(),
            accessCount: 1,
            lastAccess: Date.now()
        };
        localStorage.setItem(cachePrefix + key, JSON.stringify(cacheData));
    }
    console.log('✅ localStorage已更新');
}

// 主修复流程
async function fixWithPresignedUrl() {
    console.log('🚀 开始预签名URL修复...');
    
    try {
        // 1. 尝试使用现有客户端
        let workingUrl = await tryExistingClient();
        
        if (workingUrl) {
            console.log('🎉 使用现有客户端成功!');
            createSuccessVideo(workingUrl, '现有客户端');
            await updateCacheWithUrl(workingUrl);
            
            setTimeout(() => {
                if (confirm('使用现有客户端生成URL成功！是否刷新页面？')) {
                    window.location.reload();
                }
            }, 2000);
            
            return workingUrl;
        }
        
        // 2. 生成替代URL并测试
        console.log('🔧 尝试生成替代URL...');
        const alternativeUrls = generateAlternativeUrls();
        
        for (const { type, url } of alternativeUrls) {
            const result = await testUrlWithVideo(url, type);
            if (result.success) {
                console.log(`🎉 ${type}成功!`);
                createSuccessVideo(url, type);
                await updateCacheWithUrl(url);
                
                setTimeout(() => {
                    if (confirm(`${type}成功！是否刷新页面？`)) {
                        window.location.reload();
                    }
                }, 2000);
                
                return url;
            }
        }
        
        console.error('😞 所有URL都失败了');
        alert('所有URL生成方法都失败了。可能需要检查缤纷云的CORS设置或使用不同的访问方式。');
        
        return null;
        
    } catch (error) {
        console.error('💥 预签名URL修复失败:', error);
        return null;
    }
}

// 执行修复
fixWithPresignedUrl();

// 导出函数
window.fixWithPresignedUrl = fixWithPresignedUrl;
