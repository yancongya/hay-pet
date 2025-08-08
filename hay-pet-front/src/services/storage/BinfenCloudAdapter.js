/**
 * 缤纷云存储适配器
 * 实现与缤纷云API的集成，支持文件上传、下载、管理等功能
 */

export class BinfenCloudAdapter {
  constructor(config) {
    this.apiKey = config.apiKey
    this.baseUrl = config.baseUrl || 'https://api.binfen.cloud'
    this.timeout = config.timeout || 30000
    this.retryLimit = config.retryLimit || 3
  }

  /**
   * 上传文件到缤纷云
   * @param {File|Blob} file 文件对象
   * @param {string} remotePath 远程路径
   * @param {Object} options 上传选项
   * @returns {Promise<Object>} 上传结果
   */
  async uploadFile(file, remotePath, options = {}) {
    const {
      overwrite = false,
      onProgress = null,
      metadata = {}
    } = options

    try {
      // 准备上传参数
      const formData = new FormData()
      formData.append('file', file)
      formData.append('path', remotePath)
      formData.append('overwrite', overwrite.toString())
      
      // 添加元数据
      if (metadata.captureTime) {
        formData.append('capture_time', metadata.captureTime)
      }
      if (metadata.originalName) {
        formData.append('original_name', metadata.originalName)
      }

      // 创建上传请求
      const response = await this.makeRequest('/upload', {
        method: 'POST',
        body: formData,
        onProgress
      })

      if (!response.success) {
        throw new Error(response.message || '上传失败')
      }

      return {
        success: true,
        url: response.data.download_url,
        path: remotePath,
        fileId: response.data.file_id,
        size: response.data.size,
        hash: response.data.hash,
        uploadedAt: response.data.uploaded_at
      }

    } catch (error) {
      console.error('缤纷云上传失败:', error)
      throw new Error(`上传到缤纷云失败: ${error.message}`)
    }
  }

  /**
   * 批量上传文件
   * @param {Array} files 文件列表
   * @param {Function} onProgress 进度回调
   * @param {Function} onFileComplete 单文件完成回调
   * @returns {Promise<Array>} 上传结果列表
   */
  async batchUpload(files, onProgress = null, onFileComplete = null) {
    const results = []
    let completedCount = 0
    let successCount = 0
    let failedCount = 0

    for (const fileInfo of files) {
      try {
        const result = await this.uploadFile(
          fileInfo.file,
          fileInfo.remotePath,
          {
            overwrite: fileInfo.overwrite || false,
            metadata: fileInfo.metadata || {},
            onProgress: (progress) => {
              // 单文件进度不传递，只在文件完成时更新总体进度
            }
          }
        )

        results.push({
          ...result,
          originalFileInfo: fileInfo
        })
        successCount++

        if (onFileComplete) {
          onFileComplete({
            success: true,
            result,
            fileInfo,
            index: completedCount
          })
        }

      } catch (error) {
        const errorResult = {
          success: false,
          error: error.message,
          originalFileInfo: fileInfo
        }
        
        results.push(errorResult)
        failedCount++

        if (onFileComplete) {
          onFileComplete({
            success: false,
            error: error.message,
            fileInfo,
            index: completedCount
          })
        }
      }

      completedCount++
      
      // 更新总体进度
      if (onProgress) {
        onProgress({
          completed: completedCount,
          total: files.length,
          success: successCount,
          failed: failedCount,
          percentage: Math.round((completedCount / files.length) * 100)
        })
      }
    }

    return results
  }

  /**
   * 下载文件
   * @param {string} fileId 文件ID或路径
   * @returns {Promise<Blob>} 文件数据
   */
  async downloadFile(fileId) {
    try {
      const response = await this.makeRequest(`/download/${fileId}`, {
        method: 'GET',
        responseType: 'blob'
      })

      return response

    } catch (error) {
      console.error('缤纷云下载失败:', error)
      throw new Error(`从缤纷云下载失败: ${error.message}`)
    }
  }

  /**
   * 获取文件信息
   * @param {string} fileId 文件ID
   * @returns {Promise<Object>} 文件信息
   */
  async getFileInfo(fileId) {
    try {
      const response = await this.makeRequest(`/files/${fileId}`, {
        method: 'GET'
      })

      if (!response.success) {
        throw new Error(response.message || '获取文件信息失败')
      }

      return response.data

    } catch (error) {
      console.error('获取文件信息失败:', error)
      throw new Error(`获取文件信息失败: ${error.message}`)
    }
  }

  /**
   * 删除文件
   * @param {string} fileId 文件ID
   * @returns {Promise<boolean>} 删除结果
   */
  async deleteFile(fileId) {
    try {
      const response = await this.makeRequest(`/files/${fileId}`, {
        method: 'DELETE'
      })

      return response.success

    } catch (error) {
      console.error('删除文件失败:', error)
      throw new Error(`删除文件失败: ${error.message}`)
    }
  }

  /**
   * 获取文件列表
   * @param {string} path 目录路径
   * @param {Object} options 查询选项
   * @returns {Promise<Array>} 文件列表
   */
  async listFiles(path = '', options = {}) {
    try {
      const params = new URLSearchParams({
        path,
        ...options
      })

      const response = await this.makeRequest(`/files?${params}`, {
        method: 'GET'
      })

      if (!response.success) {
        throw new Error(response.message || '获取文件列表失败')
      }

      return response.data.files || []

    } catch (error) {
      console.error('获取文件列表失败:', error)
      throw new Error(`获取文件列表失败: ${error.message}`)
    }
  }

  /**
   * 创建目录
   * @param {string} path 目录路径
   * @returns {Promise<boolean>} 创建结果
   */
  async createDirectory(path) {
    try {
      const response = await this.makeRequest('/directories', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({ path })
      })

      return response.success

    } catch (error) {
      console.error('创建目录失败:', error)
      throw new Error(`创建目录失败: ${error.message}`)
    }
  }

  /**
   * 获取存储统计信息
   * @returns {Promise<Object>} 统计信息
   */
  async getStorageStats() {
    try {
      const response = await this.makeRequest('/stats', {
        method: 'GET'
      })

      if (!response.success) {
        throw new Error(response.message || '获取统计信息失败')
      }

      return response.data

    } catch (error) {
      console.error('获取存储统计失败:', error)
      throw new Error(`获取存储统计失败: ${error.message}`)
    }
  }

  /**
   * 验证文件完整性
   * @param {string} fileId 文件ID
   * @param {string} expectedHash 期望的文件哈希
   * @returns {Promise<boolean>} 验证结果
   */
  async verifyFileIntegrity(fileId, expectedHash) {
    try {
      const fileInfo = await this.getFileInfo(fileId)
      return fileInfo.hash === expectedHash

    } catch (error) {
      console.error('验证文件完整性失败:', error)
      return false
    }
  }

  /**
   * 发起HTTP请求
   * @param {string} endpoint API端点
   * @param {Object} options 请求选项
   * @returns {Promise<Object>} 响应数据
   */
  async makeRequest(endpoint, options = {}) {
    const {
      method = 'GET',
      headers = {},
      body = null,
      responseType = 'json',
      onProgress = null
    } = options

    const url = `${this.baseUrl}${endpoint}`
    
    // 设置默认请求头
    const defaultHeaders = {
      'Authorization': `Bearer ${this.apiKey}`,
      'User-Agent': 'HayPet/1.0'
    }

    // 合并请求头（不覆盖Content-Type，让浏览器自动设置）
    const finalHeaders = {
      ...defaultHeaders,
      ...headers
    }

    let retryCount = 0
    
    while (retryCount < this.retryLimit) {
      try {
        const controller = new AbortController()
        const timeoutId = setTimeout(() => controller.abort(), this.timeout)

        const response = await fetch(url, {
          method,
          headers: finalHeaders,
          body,
          signal: controller.signal
        })

        clearTimeout(timeoutId)

        if (!response.ok) {
          const errorText = await response.text()
          throw new Error(`HTTP ${response.status}: ${errorText}`)
        }

        if (responseType === 'blob') {
          return await response.blob()
        } else {
          return await response.json()
        }

      } catch (error) {
        retryCount++
        
        if (retryCount >= this.retryLimit) {
          throw error
        }

        // 指数退避重试
        const delay = Math.pow(2, retryCount) * 1000
        await this.delay(delay)
        
        console.warn(`请求失败，正在重试 ${retryCount}/${this.retryLimit}:`, error.message)
      }
    }
  }

  /**
   * 延迟函数
   * @param {number} ms 延迟毫秒数
   */
  delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * 生成文件路径
   * @param {string} petId 宠物ID
   * @param {string} fileName 文件名
   * @param {string} captureTime 拍摄时间
   * @returns {string} 生成的路径
   */
  generateFilePath(petId, fileName, captureTime) {
    const date = new Date(captureTime)
    const year = date.getFullYear()
    const month = String(date.getMonth() + 1).padStart(2, '0')
    const day = String(date.getDate()).padStart(2, '0')
    
    return `pet-media/${petId}/${year}/${month}/${day}/${fileName}`
  }

  /**
   * 获取公共访问URL
   * @param {string} fileId 文件ID
   * @returns {string} 公共URL
   */
  getPublicUrl(fileId) {
    return `${this.baseUrl}/public/${fileId}`
  }

  /**
   * 检查API连接状态
   * @returns {Promise<boolean>} 连接状态
   */
  async checkConnection() {
    try {
      const response = await this.makeRequest('/health', {
        method: 'GET'
      })
      
      return response.success || response.status === 'ok'
      
    } catch (error) {
      console.error('缤纷云连接检查失败:', error)
      return false
    }
  }
}