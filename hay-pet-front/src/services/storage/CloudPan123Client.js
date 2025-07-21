/**
 * 123云盘API客户端
 * 提供文件上传、删除、列表等核心功能
 */

import CryptoJS from 'crypto-js'

export class CloudPan123Client {
  constructor(config) {
    // 确保config是一个对象
    const safeConfig = config || {}

    this.config = {
      clientId: safeConfig.clientId || safeConfig.apiKey || '',
      clientSecret: safeConfig.clientSecret || safeConfig.secretKey || '',
      baseUrl: safeConfig.baseUrl || 'https://open-api.123pan.com',
      timeout: safeConfig.timeout || 30000,
      ...safeConfig
    }

    // 存储access_token和过期时间
    this.accessToken = null
    this.tokenExpiredAt = null

    console.log('CloudPan123Client配置:', {
      clientId: this.config.clientId ? '***已设置***' : '未设置',
      clientSecret: this.config.clientSecret ? '***已设置***' : '未设置',
      baseUrl: this.config.baseUrl,
      timeout: this.config.timeout
    })

    // 验证必需的配置
    this.validateConfig()
  }

  /**
   * 验证配置
   */
  validateConfig() {
    console.log('验证配置...')
    if (!this.config.clientId) {
      console.error('Client ID未设置')
      throw new Error('Client ID is required')
    }
    if (!this.config.clientSecret) {
      console.error('Client Secret未设置')
      throw new Error('Client Secret is required')
    }
    console.log('配置验证通过')
  }

  /**
   * 获取access_token
   * 根据官方文档，使用client_id和client_secret直接获取access_token
   */
  async getAccessToken() {
    console.log('开始获取access_token...')

    const data = {
      clientID: this.config.clientId,
      clientSecret: this.config.clientSecret
    }

    const config = {
      method: 'post',
      maxBodyLength: Infinity,
      url: `${this.config.baseUrl}/api/v1/access_token`,
      headers: {
        'Platform': 'open_platform',
        'Content-Type': 'application/json'
      },
      data: data
    }

    console.log('请求配置:', {
      url: config.url,
      headers: config.headers,
      data: {
        clientID: data.clientID ? '***已设置***' : '未设置',
        clientSecret: data.clientSecret ? '***已设置***' : '未设置'
      }
    })

    try {
      // 使用代理系统发送请求
      const result = await this.requestWithProxy(config.url, {
        method: config.method.toUpperCase(),
        headers: config.headers,
        body: JSON.stringify(config.data),
        mode: 'cors'
      })

      console.log('获取access_token成功:', result)

      if (result.code === 0 && result.data && result.data.accessToken) {
        this.accessToken = result.data.accessToken
        this.tokenExpiredAt = new Date(result.data.expiredAt)

        console.log('access_token已保存，过期时间:', this.tokenExpiredAt)
        return {
          success: true,
          accessToken: this.accessToken,
          expiredAt: this.tokenExpiredAt
        }
      } else {
        throw new Error(result.message || '获取access_token失败')
      }
    } catch (error) {
      console.error('获取access_token失败:', error)
      throw error
    }
  }

  /**
   * 检查access_token是否有效
   */
  isTokenValid() {
    if (!this.accessToken || !this.tokenExpiredAt) {
      return false
    }

    // 提前5分钟刷新token，避免在请求过程中过期
    const now = new Date()
    const expiredAt = new Date(this.tokenExpiredAt.getTime() - 5 * 60 * 1000)

    return now < expiredAt
  }

  /**
   * 确保有有效的access_token
   */
  async ensureValidToken() {
    if (!this.isTokenValid()) {
      console.log('access_token无效或即将过期，重新获取...')
      await this.getAccessToken()
    }
    return this.accessToken
  }

  /**
   * 构建请求头
   * @param {string} method HTTP方法
   * @param {string} path 请求路径
   * @param {Object} params 请求参数
   */
  async buildHeaders(method, path, params = {}) {
    // 确保有有效的access_token
    await this.ensureValidToken()

    console.log('构建请求头，方法:', method, '路径:', path, '参数:', params)

    return {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${this.accessToken}`,
      'Platform': 'open_platform',
      'User-Agent': 'HayPet/1.0.0'
    }
  }

  /**
   * 使用CORS代理发送请求
   * @param {string} url 请求URL
   * @param {Object} requestOptions 请求选项
   * @param {number} proxyIndex 代理索引
   */
  async requestWithProxy(url, requestOptions, proxyIndex = 0) {
    const corsProxies = [
      // 优先使用本地代理服务器
      'http://localhost:3001/api/123pan',
      'https://api.allorigins.win/raw?url=',
      'https://cors-anywhere.herokuapp.com/',
      'https://thingproxy.freeboard.io/fetch/'
    ]

    if (proxyIndex >= corsProxies.length) {
      throw new Error('所有CORS代理都失败了')
    }

    const corsProxy = corsProxies[proxyIndex]
    let proxyUrl

    // 本地代理服务器的特殊处理
    if (corsProxy.includes('localhost:3001')) {
      // 本地代理：替换baseUrl
      proxyUrl = url.replace('https://api.123pan.com', corsProxy)
    } else {
      // 外部代理：URL编码
      proxyUrl = corsProxy + encodeURIComponent(url)
    }

    console.log(`尝试代理 ${proxyIndex + 1}/${corsProxies.length}:`, corsProxy)
    console.log('代理URL:', proxyUrl)

    try {
      const controller = new AbortController()
      const timeoutId = setTimeout(() => controller.abort(), this.config.timeout)

      requestOptions.signal = controller.signal

      const response = await fetch(proxyUrl, requestOptions)
      clearTimeout(timeoutId)

      if (!response.ok) {
        throw new Error(`HTTP ${response.status}: ${response.statusText}`)
      }

      return await response.json()
    } catch (error) {
      console.error(`代理 ${proxyIndex + 1} 失败:`, error.message)

      if (error.name === 'AbortError') {
        throw new Error('Request timeout')
      }

      // 如果当前代理失败，尝试下一个
      if (proxyIndex < corsProxies.length - 1) {
        console.log('尝试下一个代理...')
        return await this.requestWithProxy(url, requestOptions, proxyIndex + 1)
      }

      throw error
    }
  }

  /**
   * 发送HTTP请求
   * @param {string} method HTTP方法
   * @param {string} path 请求路径
   * @param {Object} data 请求数据
   * @param {Object} options 请求选项
   */
  async request(method, path, data = null, options = {}) {
    // 使用let而不是const，因为我们可能需要修改url
    let url = `${this.config.baseUrl}${path}`
    const headers = await this.buildHeaders(method, path, method === 'GET' ? data : {})

    const requestOptions = {
      method: method.toUpperCase(),
      headers,
      mode: 'cors',
      ...options
    }

    // 处理请求体
    if (data && method !== 'GET') {
      if (data instanceof FormData) {
        // FormData不需要设置Content-Type，浏览器会自动设置
        delete requestOptions.headers['Content-Type']
        requestOptions.body = data
      } else {
        requestOptions.body = JSON.stringify(data)
      }
    }

    // 处理GET请求的查询参数
    if (data && method === 'GET') {
      const params = new URLSearchParams(data)
      const separator = url.includes('?') ? '&' : '?'
      url += separator + params.toString()
    }

    console.log('原始URL:', url)
    console.log('请求选项:', requestOptions)

    try {
      // 使用代理系统发送请求
      const result = await this.requestWithProxy(url, requestOptions)
      return result
    } catch (error) {
      // 如果所有代理都失败，尝试直接请求（可能在某些环境下有效）
      console.log('所有代理失败，尝试直接请求...')
      try {
        const controller = new AbortController()
        const timeoutId = setTimeout(() => controller.abort(), this.config.timeout)

        requestOptions.signal = controller.signal

        const response = await fetch(url, requestOptions)
        clearTimeout(timeoutId)

        if (!response.ok) {
          await this.handleErrorResponse(response)
        }

        return await response.json()
      } catch (directError) {
        console.error('直接请求也失败:', directError.message)
        throw error // 抛出原始的代理错误
      }
    }
  }

  /**
   * 处理错误响应
   * @param {Response} response 响应对象
   */
  async handleErrorResponse(response) {
    let errorMessage = `HTTP ${response.status}: ${response.statusText}`
    
    try {
      const errorData = await response.json()
      if (errorData.message) {
        errorMessage = errorData.message
      } else if (errorData.error) {
        errorMessage = errorData.error
      }
    } catch (e) {
      // 如果无法解析错误响应，使用默认错误消息
    }

    // 根据状态码提供更友好的错误消息
    switch (response.status) {
      case 401:
        throw new Error('认证失败，请检查API密钥')
      case 403:
        throw new Error('权限不足，请检查账户权限')
      case 413:
        throw new Error('文件过大，请压缩后重试')
      case 429:
        throw new Error('请求过于频繁，请稍后重试')
      case 500:
        throw new Error('服务器错误，请稍后重试')
      default:
        throw new Error(errorMessage)
    }
  }

  /**
   * 测试API连接
   */
  async testConnection() {
    try {
      console.log('开始测试123云盘连接')
      console.log('配置信息:', {
        clientId: this.config.clientId ? '***已设置***' : '未设置',
        clientSecret: this.config.clientSecret ? '***已设置***' : '未设置',
        baseUrl: this.config.baseUrl
      })

      // 首先尝试获取access_token
      const tokenResult = await this.getAccessToken()
      console.log('获取access_token成功:', {
        success: tokenResult.success,
        expiredAt: tokenResult.expiredAt
      })

      // 然后尝试调用一个简单的API来验证token是否有效
      // 这里可以调用获取用户信息或其他简单的API
      console.log('测试连接成功')
      return {
        success: true,
        message: '连接成功，access_token已获取',
        data: {
          accessToken: tokenResult.accessToken ? '***已获取***' : '未获取',
          expiredAt: tokenResult.expiredAt
        }
      }
    } catch (error) {
      console.error('测试连接失败:', error)
      return { success: false, error: error.message }
    }
  }

  /**
   * 上传文件
   * @param {File} file 文件对象
   * @param {string} path 上传路径
   * @param {Object} options 上传选项
   */
  async uploadFile(file, path, options = {}) {
    const formData = new FormData()
    formData.append('file', file)
    formData.append('path', path)
    
    // 添加额外的上传参数
    if (options.overwrite !== undefined) {
      formData.append('overwrite', options.overwrite)
    }
    
    const result = await this.request('POST', '/files/upload', formData)
    
    return {
      success: true,
      filePath: result.path || path,
      downloadUrl: result.downloadUrl || result.url,
      fileId: result.fileId || result.id,
      size: file.size,
      type: file.type
    }
  }

  /**
   * 删除文件
   * @param {string} path 文件路径
   */
  async deleteFile(path) {
    const result = await this.request('DELETE', '/files', { path })
    return { success: true, data: result }
  }

  /**
   * 获取文件列表
   * @param {string} path 目录路径
   * @param {Object} options 查询选项
   */
  async listFiles(path = '/', options = {}) {
    const params = {
      path,
      limit: options.limit || 100,
      offset: options.offset || 0,
      ...options
    }
    
    const result = await this.request('GET', '/files', params)
    return result
  }

  /**
   * 获取文件下载URL
   * @param {string} path 文件路径
   */
  async getDownloadUrl(path) {
    const result = await this.request('GET', '/files/download-url', { path })
    return result.downloadUrl || result.url
  }

  /**
   * 获取文件信息
   * @param {string} path 文件路径
   */
  async getFileInfo(path) {
    const result = await this.request('GET', '/files/info', { path })
    return result
  }

  /**
   * 创建目录
   * @param {string} path 目录路径
   */
  async createDirectory(path) {
    const result = await this.request('POST', '/files/mkdir', { path })
    return { success: true, data: result }
  }
}

export default CloudPan123Client
