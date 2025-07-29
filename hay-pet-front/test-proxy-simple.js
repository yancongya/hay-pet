/**
 * 简单测试代理服务器
 */

async function testProxy() {
  try {
    console.log('测试健康检查...')
    const response = await fetch('http://localhost:3001/health')
    const data = await response.json()
    console.log('健康检查结果:', data)
  } catch (error) {
    console.error('健康检查失败:', error.message)
  }
}

testProxy()
