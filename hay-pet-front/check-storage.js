// 检查localStorage中的存储数据
console.log('=== localStorage 数据检查 ===');

// 检查设置数据
const settings = localStorage.getItem('hay-pet-settings');
if (settings) {
    console.log('✅ 找到设置数据');
    try {
        const parsed = JSON.parse(settings);
        console.log('存储配置:', parsed.storage);
        if (parsed.storage?.cloudPan123) {
            console.log('Client ID:', parsed.storage.cloudPan123.clientId ? '已设置' : '未设置');
            console.log('Client Secret:', parsed.storage.cloudPan123.clientSecret ? '已设置' : '未设置');
            console.log('Base Path:', parsed.storage.cloudPan123.basePath || '未设置');
        }
    } catch (e) {
        console.error('❌ 解析设置数据失败:', e.message);
    }
} else {
    console.log('❌ 未找到设置数据');
}

// 检查凭证数据
const credential123 = localStorage.getItem('credential_123pan');
if (credential123) {
    console.log('✅ 找到123云盘凭证数据');
    try {
        const parsed = JSON.parse(credential123);
        console.log('Client ID:', parsed.clientId ? '已设置' : '未设置');
        console.log('Client Secret:', parsed.clientSecret ? '已设置' : '未设置');
        console.log('原始凭证数据:', parsed);
    } catch (e) {
        console.error('❌ 解析凭证数据失败:', e.message);
        console.log('原始数据:', credential123);
    }
} else {
    console.log('❌ 未找到123云盘凭证数据');
}

// 检查所有localStorage键
console.log('\n=== 所有localStorage键 ===');
for (let i = 0; i < localStorage.length; i++) {
    const key = localStorage.key(i);
    console.log(`${i + 1}. ${key}`);
}

// 模拟credentialManager的getCredentials方法
console.log('\n=== 模拟凭证管理器 ===');
function simulateGetCredentials() {
    const storageKey = 'credential_123pan';
    const stored = localStorage.getItem(storageKey);
    
    if (stored) {
        try {
            const parsed = JSON.parse(stored);
            console.log('✅ 模拟获取凭证成功:', parsed);
            console.log('类型:', typeof parsed);
            console.log('是否有clientId:', !!parsed.clientId);
            console.log('是否有clientSecret:', !!parsed.clientSecret);
            return parsed;
        } catch (e) {
            console.error('❌ JSON解析失败:', e.message);
            return null;
        }
    } else {
        console.log('❌ 未找到凭证数据');
        return null;
    }
}

const result = simulateGetCredentials();
console.log('最终结果:', result);