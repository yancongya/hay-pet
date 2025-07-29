/**
 * 直接测试123pan API
 */

async function testDirect() {
  console.log('=== 直接测试123pan API ===')
  
  const url = 'https://open-api.123pan.com/api/v1/access_token'
  const data = {
    clientID: 'test',
    clientSecret: 'test'
  }
  
  try {
    console.log('请求URL:', url)
    console.log('请求数据:', data)
    
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Platform': 'open_platform',
        'Content-Type': 'application/json',
        'User-Agent': 'HayPet/1.0.0'
      },
      body: JSON.stringify(data)
    })
    
    console.log('响应状态:', response.status, response.statusText)
    console.log('响应头:', Object.fromEntries(response.headers.entries()))
    
    const responseText = await response.text()
    console.log('响应内容:', responseText)
    
    try {
      const responseJson = JSON.parse(responseText)
      console.log('解析后的JSON:', responseJson)
    } catch (e) {
      console.log('无法解析为JSON')
    }
    
  } catch (error) {
    console.error('请求失败:', error.message)
  }
}

async function testProxy() {
  console.log('\n=== 通过代理测试123pan API ===')
  
  const url = 'http://localhost:3001/api/123pan/api/v1/access_token'
  const data = {
    clientID: 'test',
    clientSecret: 'test'
  }
  
  try {
    console.log('请求URL:', url)
    console.log('请求数据:', data)
    
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Platform': 'open_platform',
        'Content-Type': 'application/json',
        'User-Agent': 'HayPet/1.0.0'
      },
      body: JSON.stringify(data)
    })
    
    console.log('响应状态:', response.status, response.statusText)
    console.log('响应头:', Object.fromEntries(response.headers.entries()))
    
    const responseText = await response.text()
    console.log('响应内容:', responseText)
    
    try {
      const responseJson = JSON.parse(responseText)
      console.log('解析后的JSON:', responseJson)
    } catch (e) {
      console.log('无法解析为JSON')
    }
    
  } catch (error) {
    console.error('请求失败:', error.message)
  }
}

async function main() {
  await testDirect()
  await testProxy()
}

main()
