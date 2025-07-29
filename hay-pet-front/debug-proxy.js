/**
 * 调试代理URL构建逻辑
 */

// 模拟URL构建过程
const originalUrl = 'https://api.123pan.com/api/v1/access_token'
const corsProxy = 'http://localhost:3001/api/123pan'

console.log('原始URL:', originalUrl)
console.log('代理服务器:', corsProxy)

// 当前的替换逻辑
const proxyUrl = originalUrl.replace('https://api.123pan.com', corsProxy)
console.log('替换后URL:', proxyUrl)

// 测试本地代理服务器
async function testLocalProxy() {
  console.log('\n=== 测试本地代理服务器 ===')
  
  try {
    // 先测试健康检查
    console.log('1. 测试健康检查...')
    const healthResponse = await fetch('http://localhost:3001/health')
    const healthData = await healthResponse.json()
    console.log('健康检查结果:', healthData)
    
    // 测试代理请求
    console.log('\n2. 测试代理请求...')
    console.log('请求URL:', proxyUrl)
    
    const response = await fetch(proxyUrl, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'User-Agent': 'HayPet/1.0.0'
      },
      body: JSON.stringify({
        clientID: 'test',
        clientSecret: 'test'
      })
    })
    
    console.log('响应状态:', response.status, response.statusText)
    console.log('响应头:', Object.fromEntries(response.headers.entries()))
    
    if (response.ok) {
      const data = await response.json()
      console.log('响应数据:', data)
    } else {
      const text = await response.text()
      console.log('错误响应:', text)
    }
    
  } catch (error) {
    console.error('请求失败:', error.message)
  }
}

testLocalProxy()
