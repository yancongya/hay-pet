/**
 * OpenList API 服务
 * 用于与 CloudFlare Workers 版本的 OpenList API 交互
 */
export class OpenListService {
  constructor(baseUrl = '/api/openlist') {
    this.baseUrl = baseUrl.replace(/\/$/, '') // 移除末尾斜杠
    this.token = localStorage.getItem('openlist_token')
  }

  // 设置认证token
  setToken(token) {
    this.token = token
    if (token) {
      localStorage.setItem('openlist_token', token)
    } else {
      localStorage.removeItem('openlist_token')
    }
  }

  // 获取请求头
  getHeaders(additionalHeaders = {}) {
    const headers = {
      'Content-Type': 'application/json',
      ...additionalHeaders
    }

    if (this.token) {
      headers['Authorization'] = `Bearer ${this.token}`
    }

    return headers
  }

  // 处理API响应
  async handleResponse(response) {
    if (!response.ok) {
      const error = await response.text()
      throw new Error(`HTTP ${response.status}: ${error}`)
    }

    const contentType = response.headers.get('content-type')
    if (contentType && contentType.includes('application/json')) {
      const result = await response.json()
      if (result.code !== 200) {
        throw new Error(result.message || 'API Error')
      }
      return result
    }

    return response
  }

  // 认证相关
  async login(username, password) {
    const response = await fetch(`${this.baseUrl}/auth/login`, {
      method: 'POST',
      headers: this.getHeaders(),
      body: JSON.stringify({ username, password })
    })

    const result = await this.handleResponse(response)
    
    if (result.data && result.data.token) {
      this.setToken(result.data.token)
    }

    return result
  }

  async logout() {
    this.setToken(null)
  }

  async getCurrentUser() {
    const response = await fetch(`${this.baseUrl}/me`, {
      headers: this.getHeaders()
    })

    return await this.handleResponse(response)
  }

  // 文件系统操作
  async listFiles(path = '/') {
    const response = await fetch(`${this.baseUrl}/fs/list`, {
      method: 'POST',
      headers: this.getHeaders(),
      body: JSON.stringify({ path })
    })

    const result = await this.handleResponse(response)
    return result.data
  }

  async uploadFile(file, path = '/') {
    // 确保路径格式正确
    const filePath = this.normalizePath(path, file.name)

    const response = await fetch(`${this.baseUrl}/fs/put`, {
      method: 'PUT',
      headers: {
        'File-Path': filePath,
        ...(this.token && { 'Authorization': `Bearer ${this.token}` })
      },
      body: file
    })

    return await this.handleResponse(response)
  }

  async uploadMultipleFiles(files, path = '/') {
    const results = []
    
    for (const file of files) {
      try {
        const result = await this.uploadFile(file, path)
        results.push({ file: file.name, success: true, result })
      } catch (error) {
        results.push({ file: file.name, success: false, error: error.message })
      }
    }

    return results
  }

  async deleteFile(filePath) {
    const normalizedPath = this.normalizePath(filePath)
    const fileName = normalizedPath.split('/').pop()
    const dir = normalizedPath.substring(0, normalizedPath.lastIndexOf('/')) || '/'

    const response = await fetch(`${this.baseUrl}/fs/remove`, {
      method: 'POST',
      headers: this.getHeaders(),
      body: JSON.stringify({
        names: [fileName],
        dir: dir
      })
    })

    return await this.handleResponse(response)
  }

  async deleteMultipleFiles(filePaths) {
    const results = []
    
    for (const filePath of filePaths) {
      try {
        const result = await this.deleteFile(filePath)
        results.push({ file: filePath, success: true, result })
      } catch (error) {
        results.push({ file: filePath, success: false, error: error.message })
      }
    }

    return results
  }

  async getFileInfo(filePath) {
    const response = await fetch(`${this.baseUrl}/fs/get`, {
      method: 'POST',
      headers: this.getHeaders(),
      body: JSON.stringify({ path: filePath })
    })

    return await this.handleResponse(response)
  }

  getFileUrl(filePath) {
    const normalizedPath = this.normalizePath(filePath)
    return `${this.baseUrl}/fs/get?path=${encodeURIComponent(normalizedPath)}`
  }

  // 存储管理
  async getStorageList() {
    const response = await fetch(`${this.baseUrl}/admin/storage/list`, {
      headers: this.getHeaders()
    })

    const result = await this.handleResponse(response)
    return result.data
  }

  async createStorage(storageConfig) {
    const response = await fetch(`${this.baseUrl}/admin/storage/create`, {
      method: 'POST',
      headers: this.getHeaders(),
      body: JSON.stringify(storageConfig)
    })

    return await this.handleResponse(response)
  }

  async updateStorage(storageConfig) {
    const response = await fetch(`${this.baseUrl}/admin/storage/update`, {
      method: 'POST',
      headers: this.getHeaders(),
      body: JSON.stringify(storageConfig)
    })

    return await this.handleResponse(response)
  }

  async deleteStorage(storageId) {
    const response = await fetch(`${this.baseUrl}/admin/storage/delete?id=${storageId}`, {
      method: 'POST',
      headers: this.getHeaders()
    })

    return await this.handleResponse(response)
  }

  // 系统设置
  async getSettings() {
    const response = await fetch(`${this.baseUrl}/admin/setting/list`, {
      headers: this.getHeaders()
    })

    return await this.handleResponse(response)
  }

  async saveSettings(settings) {
    const response = await fetch(`${this.baseUrl}/admin/setting/save`, {
      method: 'POST',
      headers: this.getHeaders(),
      body: JSON.stringify(settings)
    })

    return await this.handleResponse(response)
  }

  // 健康检查
  async ping() {
    const response = await fetch(`${this.baseUrl}/ping`)
    return await this.handleResponse(response)
  }

  // 工具方法
  normalizePath(...parts) {
    // 合并路径部分并规范化
    let path = parts.filter(Boolean).join('/').replace(/\/+/g, '/')
    
    if (!path.startsWith('/')) {
      path = '/' + path
    }
    
    return path
  }

  formatFileSize(bytes) {
    if (bytes === 0) return '0 B'
    
    const k = 1024
    const sizes = ['B', 'KB', 'MB', 'GB', 'TB']
    const i = Math.floor(Math.log(bytes) / Math.log(k))
    
    return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
  }

  formatDate(dateString) {
    return new Date(dateString).toLocaleString('zh-CN')
  }

  // 批量操作
  async batchUpload(files, path = '/', onProgress = null) {
    const total = files.length
    let completed = 0
    const results = []

    for (const file of files) {
      try {
        const result = await this.uploadFile(file, path)
        results.push({ file: file.name, success: true, result })
      } catch (error) {
        results.push({ file: file.name, success: false, error: error.message })
      }

      completed++
      if (onProgress) {
        onProgress({ completed, total, current: file.name })
      }
    }

    return results
  }

  // 文件预览URL生成
  getPreviewUrl(filePath, options = {}) {
    const url = new URL(this.getFileUrl(filePath))
    
    if (options.thumbnail) {
      url.searchParams.set('thumbnail', 'true')
    }
    
    if (options.width) {
      url.searchParams.set('width', options.width)
    }
    
    if (options.height) {
      url.searchParams.set('height', options.height)
    }

    return url.toString()
  }
}
