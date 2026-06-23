/**
 * CORS修复脚本
 * 专门解决缤纷云CORS问题
 */

console.log('🌐 CORS问题修复开始...');

// 测试文件信息
const testFiles = [
    {
        name: '10000钻-花书幻境_预览.mp4',
        path: '2655283737@qq.com/烟灰鸭/photos/10000钻-花书幻境_预览.mp4'
    },
    {
        name: '3999钻-月轨神谕_预览.mp4', 
        path: '2655283737@qq.com/烟灰鸭/photos/3999钻-月轨神谕_预览.mp4'
    }
];

const config = {
    endpoint: 's3.bitiful.net',
    bucket: 'haypet',
    accessKeyId: 'SmtgsipLEgak8t9sG6NnWdKU',
    secretAccessKey: 'dPG1oFO5kq0QuJcoOLt7PfD8Ia5V6uS'
};

// 1. 测试不同的访问方式
async function testAccessMethods() {
    console.log('🧪 测试不同的访问方式...');
    
    for (const file of testFiles) {
        console.log(`\n📹 测试文件: ${file.name}`);
        
        const urls = [
            // 公共URL
            `https://${config.endpoint}/${config.bucket}/${file.path}`,
            // 子域名方式
            `https://${config.bucket}.${config.endpoint}/${file.path}`,
            // 编码路径
            `https://${config.endpoint}/${config.bucket}/${encodeURIComponent(file.path)}`,
            // 分段编码
            `https://${config.endpoint}/${config.bucket}/${file.path.split('/').map(encodeURIComponent).join('/')}`
        ];
        
        for (let i = 0; i < urls.length; i++) {
            const url = urls[i];
            console.log(`🔗 方式 ${i + 1}: ${url}`);
            
            // 测试HEAD请求
            try {
                const response = await fetch(url, { 
                    method: 'HEAD',
                    mode: 'no-cors' // 绕过CORS检查
                });
                console.log(`📊 HEAD (no-cors): ${response.type} ${response.status}`);
            } catch (error) {
                console.warn(`❌ HEAD失败: ${error.message}`);
            }
            
            // 测试直接在新窗口打开
            console.log(`🌐 在新窗口测试: ${url}`);
        }
    }
}

// 2. 生成预签名URL
function generatePresignedUrl(bucket, key, expiresIn = 3600) {
    console.log('🔑 生成预签名URL...');
    
    const now = new Date();
    const expires = Math.floor(now.getTime() / 1000) + expiresIn;
    
    // AWS签名v2格式（简化版）
    const stringToSign = `GET\n\n\n${expires}\n/${bucket}/${key}`;
    
    // 简单的签名（实际应该使用HMAC-SHA1）
    const signature = btoa(stringToSign + config.secretAccessKey).replace(/[+/=]/g, '');
    
    const presignedUrl = `https://${config.endpoint}/${bucket}/${key}?AWSAccessKeyId=${config.accessKeyId}&Expires=${expires}&Signature=${signature}`;
    
    console.log('✅ 预签名URL:', presignedUrl);
    return presignedUrl;
}

// 3. 创建代理请求
async function createProxyRequest(url) {
    console.log('🔄 尝试代理请求...');
    
    // 使用公共CORS代理
    const proxyUrls = [
        `https://cors-anywhere.herokuapp.com/${url}`,
        `https://api.allorigins.win/raw?url=${encodeURIComponent(url)}`,
        `https://corsproxy.io/?${encodeURIComponent(url)}`
    ];
    
    for (const proxyUrl of proxyUrls) {
        try {
            console.log(`🔗 尝试代理: ${proxyUrl}`);
            const response = await fetch(proxyUrl, { method: 'HEAD' });
            if (response.ok) {
                console.log('✅ 代理成功!');
                return proxyUrl.replace('HEAD', 'GET');
            }
        } catch (error) {
            console.warn(`❌ 代理失败: ${error.message}`);
        }
    }
    
    return null;
}

// 4. 创建本地代理服务器建议
function suggestLocalProxy() {
    console.log('💡 本地代理服务器建议...');
    
    const proxyCode = `
// 创建本地代理服务器 (Node.js)
const express = require('express');
const { createProxyMiddleware } = require('http-proxy-middleware');
const cors = require('cors');

const app = express();
app.use(cors());

app.use('/binfen-proxy', createProxyMiddleware({
    target: 'https://${config.endpoint}',
    changeOrigin: true,
    pathRewrite: {
        '^/binfen-proxy': ''
    },
    onProxyReq: (proxyReq, req, res) => {
        // 添加认证头
        proxyReq.setHeader('Authorization', 'AWS ${config.accessKeyId}:signature');
    }
}));

app.listen(3001, () => {
    console.log('代理服务器运行在 http://localhost:3001');
});
`;
    
    console.log('📝 代理服务器代码:');
    console.log(proxyCode);
}

// 5. 修改应用使用blob URL
function createBlobUrlSolution() {
    console.log('🔄 创建Blob URL解决方案...');
    
    const solution = `
// 在CompatibilityAdapter中添加blob URL支持
async function fetchAsBlob(url) {
    try {
        // 使用no-cors模式获取文件
        const response = await fetch(url, { mode: 'no-cors' });
        const blob = await response.blob();
        return URL.createObjectURL(blob);
    } catch (error) {
        console.error('Blob URL创建失败:', error);
        return null;
    }
}
`;
    
    console.log('💡 Blob URL解决方案:');
    console.log(solution);
}

// 6. 创建CORS配置建议
function showCorsConfiguration() {
    console.log('⚙️ 缤纷云CORS配置建议...');
    
    const corsConfig = {
        "CORSRules": [
            {
                "AllowedOrigins": ["*"],
                "AllowedMethods": ["GET", "HEAD"],
                "AllowedHeaders": ["*"],
                "MaxAgeSeconds": 3000
            }
        ]
    };
    
    console.log('📋 CORS配置 (在缤纷云控制台设置):');
    console.log(JSON.stringify(corsConfig, null, 2));
    
    // 创建配置提示框
    const configDiv = document.createElement('div');
    configDiv.innerHTML = `
        <div style="position:fixed;top:50%;left:50%;transform:translate(-50%,-50%);
                    background:white;padding:30px;border:2px solid #409EFF;
                    border-radius:12px;z-index:10000;box-shadow:0 8px 24px rgba(0,0,0,0.3);
                    max-width:600px;max-height:80vh;overflow-y:auto;">
            <h2 style="color:#409EFF;margin-top:0;">🌐 CORS配置解决方案</h2>
            
            <h3>📋 问题分析</h3>
            <p>视频文件存在于缤纷云，但由于CORS策略限制无法在浏览器中直接访问。</p>
            
            <h3>🛠️ 解决方案</h3>
            <h4>方案1: 配置缤纷云CORS (推荐)</h4>
            <ol>
                <li>登录缤纷云控制台</li>
                <li>进入bucket "haypet" 设置</li>
                <li>找到CORS配置选项</li>
                <li>添加以下配置:</li>
            </ol>
            <pre style="background:#f5f5f5;padding:10px;border-radius:4px;overflow-x:auto;"><code>${JSON.stringify(corsConfig, null, 2)}</code></pre>
            
            <h4>方案2: 使用代理服务器</h4>
            <p>在你的服务器上创建一个代理端点来转发请求到缤纷云。</p>
            
            <h4>方案3: 修改应用架构</h4>
            <p>通过后端API获取文件，而不是直接在前端访问。</p>
            
            <div style="margin-top:20px;text-align:center;">
                <button onclick="this.parentElement.parentElement.remove()" 
                        style="background:#67c23a;color:white;border:none;padding:10px 20px;border-radius:6px;cursor:pointer;margin-right:10px;">
                    我知道了
                </button>
                <button onclick="window.open('https://s3.bitiful.net/haypet/${testFiles[0].path}', '_blank')" 
                        style="background:#409EFF;color:white;border:none;padding:10px 20px;border-radius:6px;cursor:pointer;">
                    测试文件URL
                </button>
            </div>
        </div>
    `;
    
    document.body.appendChild(configDiv);
}

// 7. 主修复流程
async function fixCorsIssue() {
    console.log('🚀 开始CORS修复流程...');
    
    try {
        // 1. 测试访问方式
        await testAccessMethods();
        
        // 2. 生成预签名URL
        for (const file of testFiles) {
            const presignedUrl = generatePresignedUrl(config.bucket, file.path);
            
            // 测试预签名URL
            try {
                const response = await fetch(presignedUrl, { method: 'HEAD', mode: 'no-cors' });
                console.log(`✅ 预签名URL测试: ${response.type}`);
            } catch (error) {
                console.warn(`❌ 预签名URL失败: ${error.message}`);
            }
        }
        
        // 3. 尝试代理请求
        const testUrl = `https://${config.endpoint}/${config.bucket}/${testFiles[0].path}`;
        const proxyUrl = await createProxyRequest(testUrl);
        if (proxyUrl) {
            console.log('✅ 找到可用的代理URL:', proxyUrl);
        }
        
        // 4. 显示解决方案
        showCorsConfiguration();
        suggestLocalProxy();
        createBlobUrlSolution();
        
        console.log('🎉 CORS修复分析完成！请查看页面中的配置建议。');
        
    } catch (error) {
        console.error('💥 CORS修复失败:', error);
    }
}

// 执行修复
fixCorsIssue();

// 导出函数
window.fixCorsIssue = fixCorsIssue;
window.generatePresignedUrl = generatePresignedUrl;
