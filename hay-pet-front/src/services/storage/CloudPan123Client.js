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
    // 检查是否有有效的缓存token
    if (this.accessToken && this.tokenExpiredAt && new Date() < this.tokenExpiredAt) {
      console.log('使用缓存的access_token')
      return {
        success: true,
        accessToken: this.accessToken,
        expiredAt: this.tokenExpiredAt
      }
    }

    console.log('开始获取新的access_token...')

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
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
        // 不设置Content-Type，让浏览器自动处理URLSearchParams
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
      // 直接调用官方API，不使用代理
      const controller = new AbortController()
      const timeoutId = setTimeout(() => controller.abort(), this.config.timeout)

      // 将数据转换为表单格式
      const formData = new URLSearchParams()
      Object.keys(config.data).forEach(key => {
        formData.append(key, config.data[key])
      })

      const response = await fetch(config.url, {
        method: config.method.toUpperCase(),
        headers: config.headers,
        body: formData,
        mode: 'cors',
        credentials: 'omit',
        signal: controller.signal
      })

      clearTimeout(timeoutId)

      if (!response.ok) {
        throw new Error(`HTTP ${response.status}: ${response.statusText}`)
      }

      const result = await response.json()
      console.log('获取access_token响应:', result)

      // 检查API响应码
      if (result.code === 0 && result.data && result.data.accessToken) {
        // 成功情况
        this.accessToken = result.data.accessToken
        this.tokenExpiredAt = new Date(result.data.expiredAt)

        console.log('access_token已保存，过期时间:', this.tokenExpiredAt)
        return {
          success: true,
          accessToken: this.accessToken,
          expiredAt: this.tokenExpiredAt
        }
      } else {
        // 错误情况 - 正确处理API返回的错误信息
        const errorMessage = result.message || '获取access_token失败'
        console.error('API返回错误:', {
          code: result.code,
          message: errorMessage,
          data: result.data
        })
        throw new Error(errorMessage)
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
   * 延迟函数，避免API限流
   * @param {number} ms 延迟毫秒数
   * @returns {Promise<void>}
   */
  async delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms))
  }

  /**
   * 发送HTTP请求 - 直接调用123云盘官方API
   * @param {string} method HTTP方法
   * @param {string} path 请求路径
   * @param {Object} data 请求数据
   * @param {Object} options 请求选项
   */
  async request(method, path, data = null, options = {}) {
    // 构建完整的API URL
    let url = `${this.config.baseUrl}${path}`

    // 构建请求头 - POST请求也需要传递数据用于签名
    const headers = await this.buildHeaders(method, path, data || {})

    const requestOptions = {
      method: method.toUpperCase(),
      headers,
      mode: 'cors',
      credentials: 'omit', // 不发送cookies
      ...options
    }

    // 处理请求体
    if (data && method !== 'GET') {
      if (data instanceof FormData) {
        // FormData不需要设置Content-Type，浏览器会自动设置
        delete requestOptions.headers['Content-Type']
        requestOptions.body = data
        console.log('发送FormData请求体')
      } else {
        const jsonBody = JSON.stringify(data)
        requestOptions.body = jsonBody
        console.log('发送JSON请求体:', jsonBody)
      }
    }

    // 处理GET请求的查询参数
    if (data && method === 'GET') {
      const params = new URLSearchParams()
      Object.keys(data).forEach(key => {
        if (data[key] !== null && data[key] !== undefined) {
          params.append(key, data[key])
        }
      })
      if (params.toString()) {
        const separator = url.includes('?') ? '&' : '?'
        url += separator + params.toString()
      }
    }

    console.log('API请求URL:', url)
    console.log('请求头:', headers)
    if (data && method !== 'GET') {
      console.log('POST请求体数据:', data)
    }

    try {
      // 设置请求超时
      const controller = new AbortController()
      const timeoutId = setTimeout(() => controller.abort(), this.config.timeout)

      requestOptions.signal = controller.signal

      // 直接调用官方API
      const response = await fetch(url, requestOptions)
      clearTimeout(timeoutId)

      console.log('API响应状态:', response.status, response.statusText)

      if (!response.ok) {
        await this.handleErrorResponse(response)
      }

      const result = await response.json()
      console.log('API响应数据:', result)

      return result
    } catch (error) {
      console.error('API请求失败:', error)

      if (error.name === 'AbortError') {
        throw new Error('请求超时')
      }

      throw new Error(`API请求失败: ${error.message}`)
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
   * 上传文件 - 修复版本，基于官方SDK的分步骤上传流程
   * @param {File} file 文件对象
   * @param {string} path 上传路径
   * @param {Object} options 上传选项
   */
  async uploadFile(file, path, options = {}) {
    console.log('开始上传文件:', {
      fileName: file.name,
      fileSize: file.size,
      fileType: file.type,
      path: path,
      parentFileID: options.parentFileID || 0
    })

    try {
      // 计算文件MD5
      console.log('计算文件MD5...')
      const md5 = await this.calculateFileMD5(file)
      console.log('文件MD5计算完成:', md5)

      // 检查是否已存在相同文件（基于MD5去重）
      const existingFile = await this.checkFileExists(md5, options.parentFileID || 0)
      if (existingFile) {
        console.log('发现重复文件，返回已存在的文件信息:', existingFile)
        return {
          success: true,
          filePath: path,
          downloadUrl: existingFile.downloadUrl,
          fileId: existingFile.fileID,
          size: file.size,
          type: file.type,
          reused: true,
          duplicate: true // 标记为重复文件
        }
      }

      // 1. 创建文件
      console.log('创建文件，参数:', {
        filename: file.name,
        md5: md5,
        size: file.size,
        parentFileID: options.parentFileID || 0
      })
      const createResult = await this.createFile(file.name, md5, file.size, options.parentFileID || 0)
      console.log('创建文件API响应:', createResult)

      // 检查是否秒传
      if (createResult.reuse && createResult.fileID) {
        console.log('文件秒传成功，fileID:', createResult.fileID)
        return {
          success: true,
          filePath: path,
          downloadUrl: createResult.downloadUrl,
          fileId: createResult.fileID,
          size: file.size,
          type: file.type,
          reused: true
        }
      }

      // 2. 分片上传
      if (createResult.preuploadID) {
        console.log('开始分片上传，preuploadID:', createResult.preuploadID, 'sliceSize:', createResult.sliceSize)
        const uploadSuccess = await this.uploadFileChunks(file, createResult.sliceSize, createResult.preuploadID)

        if (uploadSuccess) {
          // 3. 完成上传
          console.log('分片上传完成，调用完成上传API...')
          const finishResult = await this.finishUpload(createResult.preuploadID)
          console.log('完成上传API响应:', finishResult)

          return {
            success: true,
            filePath: path,
            downloadUrl: finishResult.downloadUrl,
            fileId: finishResult.fileID,
            size: file.size,
            type: file.type,
            preuploadID: createResult.preuploadID
          }
        } else {
          throw new Error('分片上传失败')
        }
      } else {
        throw new Error('创建文件失败：未获得preuploadID')
      }

    } catch (error) {
      console.error('上传文件失败，详细错误:', {
        message: error.message,
        stack: error.stack,
        fileName: file.name,
        fileSize: file.size,
        parentFileID: options.parentFileID || 0
      })
      throw new Error(`上传失败: ${error.message}`)
    }
  }

  /**
   * 删除文件
   * @param {string|number} fileIdOrPath 文件ID或路径
   */
  async deleteFile(fileIdOrPath) {
    try {
      // 如果是数字，认为是文件ID
      if (typeof fileIdOrPath === 'number' || /^\d+$/.test(fileIdOrPath)) {
        console.log('删除文件，参数:', { fileId: parseInt(fileIdOrPath) })

        // 尝试不同的API路径和参数格式
        let result

        // 方法1: 使用 /api/v1/file/trash (删除到回收站)
        try {
          result = await this.request('POST', '/api/v1/file/trash', {
            FileIDs: [parseInt(fileIdOrPath)]  // 修正参数名为 FileIDs
          })
          console.log('删除到回收站结果:', result)
        } catch (error) {
          console.log('删除到回收站失败，尝试彻底删除:', error.message)

          // 方法2: 使用 /api/v1/file/delete (彻底删除)
          result = await this.request('POST', '/api/v1/file/delete', {
            FileIDs: [parseInt(fileIdOrPath)]  // 修正参数名为 FileIDs
          })
          console.log('彻底删除结果:', result)
        }

        if (result && result.code === 0) {
          return { success: true, data: result }
        } else {
          throw new Error(result?.message || '删除文件失败')
        }
      } else {
        // 否则认为是路径
        const result = await this.request('DELETE', '/files', { path: fileIdOrPath })
        return { success: true, data: result }
      }
    } catch (error) {
      console.error('删除文件失败:', error)
      return { success: false, message: error.message }
    }
  }

  /**
   * 移动文件
   * @param {number} fileId 文件ID
   * @param {number} targetParentId 目标父目录ID
   */
  async moveFile(fileId, targetParentId) {
    try {
      const result = await this.request('POST', '/file/move', {
        fileIdList: [parseInt(fileId)],
        parentFileID: parseInt(targetParentId)
      })
      return { success: true, data: result }
    } catch (error) {
      console.error('移动文件失败:', error)
      throw new Error(`移动文件失败: ${error.message}`)
    }
  }

  /**
   * 获取文件列表 - 增强版本，支持更多查询参数
   * @param {string} path 目录路径
   * @param {Object} options 查询选项
   */
  async listFiles(path = '/', options = {}) {
    const maxRetries = 3
    const baseDelay = 2000 // 2秒基础延迟

    for (let attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        // 根据123云盘官方API文档，使用完整的参数格式
        const params = {
          parentFileID: options.parentFileID || 0, // 父目录ID
          page: Math.floor((options.offset || 0) / (options.limit || 100)) + 1, // 页码
          limit: options.limit || 100, // 每页数量
          orderBy: options.orderBy || 'fileName', // 排序字段：fileName, fileSize, createTime, updateTime
          orderDirection: options.orderDirection || 'asc', // 排序方向：asc, desc
          // 新增的查询参数
          fileType: options.fileType || null, // 文件类型：0-文件，1-文件夹
          fileName: options.fileName || null, // 文件名模糊搜索
          fileSizeMin: options.fileSizeMin || null, // 最小文件大小
          fileSizeMax: options.fileSizeMax || null, // 最大文件大小
          createTimeStart: options.createTimeStart || null, // 创建时间开始
          createTimeEnd: options.createTimeEnd || null, // 创建时间结束
          updateTimeStart: options.updateTimeStart || null, // 修改时间开始
          updateTimeEnd: options.updateTimeEnd || null // 修改时间结束
        }

        // 移除空值参数
        Object.keys(params).forEach(key => {
          if (params[key] === null || params[key] === undefined || params[key] === '') {
            delete params[key]
          }
        })

        console.log(`listFiles API调用参数 (尝试 ${attempt}/${maxRetries}):`, params)

        // 使用官方API路径：/api/v1/file/list
        const result = await this.request('GET', '/api/v1/file/list', params)
        console.log('listFiles API响应:', result)

        // 检查API响应格式
        if (result && result.code === 0) {
          const fileList = result.data?.fileList || []
          const total = result.data?.total || 0
          
          // 增强文件信息处理
          const enhancedFileList = fileList.map(file => ({
            ...file,
            // 标准化字段名
            id: file.fileID,
            name: file.fileName || file.filename || file.name,
            size: file.fileSize || file.size,
            type: file.type, // 0-文件，1-文件夹
            isFolder: file.type === 1,
            isFile: file.type === 0,
            // 格式化时间
            createTime: file.createTime ? new Date(file.createTime).toLocaleString() : null,
            updateTime: file.updateTime ? new Date(file.updateTime).toLocaleString() : null,
            // 文件类型信息
            mimeType: file.mimeType || file.contentType,
            extension: this.getFileExtension(file.fileName || file.filename || file.name),
            // 下载信息
            downloadUrl: file.downloadUrl,
            // 权限信息
            canDownload: file.canDownload !== false,
            canEdit: file.canEdit !== false,
            canDelete: file.canDelete !== false
          }))

          return {
            success: true,
            data: {
              fileList: enhancedFileList,
              total: total,
              page: params.page,
              limit: params.limit,
              hasMore: (params.page * params.limit) < total
            }
          }
        } else if (result && result.code === 429) {
          // 频率限制错误，需要重试
          const delay = baseDelay * attempt // 递增延迟
          console.log(`API频率限制，等待 ${delay}ms 后重试...`)
          if (attempt < maxRetries) {
            await new Promise(resolve => setTimeout(resolve, delay))
            continue
          } else {
            throw new Error(result?.message || '操作频繁，请稍后再试')
          }
        } else {
          throw new Error(result?.message || '获取文件列表失败')
        }
      } catch (error) {
        console.error(`获取文件列表失败 (尝试 ${attempt}/${maxRetries}):`, error)

        // 如果是频率限制错误且还有重试机会，继续重试
        if (error.message.includes('操作频繁') && attempt < maxRetries) {
          const delay = baseDelay * attempt
          console.log(`等待 ${delay}ms 后重试...`)
          await new Promise(resolve => setTimeout(resolve, delay))
          continue
        }

        // 最后一次尝试失败，返回错误结果
        if (attempt === maxRetries) {
          return {
            success: false,
            data: {
              fileList: [],
              total: 0
            },
            message: error.message
          }
        }
      }
    }
  }

  /**
   * 获取文件详情 - 增强版本
   * @param {number} fileId 文件ID
   * @param {Object} options 查询选项
   */
  async getFileDetails(fileId, options = {}) {
    try {
      console.log('🔍 获取文件详情:', fileId)

      // 方法1: 直接通过文件ID获取详情
      try {
        const result = await this.request('GET', '/api/v1/file/detail', {
          fileID: parseInt(fileId)
        })

        if (result && result.code === 0) {
          const file = result.data
          return {
            success: true,
            data: this.enhanceFileInfo(file)
          }
        }
      } catch (error) {
        console.log('直接获取文件详情失败，尝试递归查找:', error.message)
      }

      // 方法2: 递归查找文件（原有方法）
      const targetFileId = parseInt(fileId)
      console.log('开始递归查找文件ID:', targetFileId)

      const findFileRecursively = async (parentId = 0, depth = 0) => {
        if (depth > 10) { // 防止无限递归
          console.warn('递归深度超过限制，停止查找')
          return null
        }

        console.log(`在目录 ${parentId} 中查找文件 (深度: ${depth})`)

        const result = await this.request('GET', '/api/v1/file/list', {
          parentFileID: parentId,
          page: 1,
          limit: 1000,
          orderBy: 'fileName',
          orderDirection: 'asc'
        })

        if (result && result.code === 0) {
          const fileList = result.data?.fileList || []

          // 先在当前目录查找目标文件
          const targetFile = fileList.find(file => file.fileID === targetFileId)
          if (targetFile) {
            console.log('找到目标文件:', targetFile)
            return targetFile
          }

          // 如果没找到，递归查找子目录
          for (const file of fileList) {
            if (file.type === 1) { // type=1 表示文件夹
              const foundFile = await findFileRecursively(file.fileID, depth + 1)
              if (foundFile) {
                return foundFile
              }
            }
          }
        }

        return null
      }

      const targetFile = await findFileRecursively()

      if (targetFile) {
        return {
          success: true,
          data: this.enhanceFileInfo(targetFile)
        }
      } else {
        throw new Error('文件不存在或已被删除')
      }
    } catch (error) {
      console.error('获取文件详情失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 增强文件信息
   * @param {Object} file 原始文件信息
   * @returns {Object} 增强后的文件信息
   */
  enhanceFileInfo(file) {
    return {
      ...file,
      // 标准化字段名
      id: file.fileID,
      name: file.fileName || file.filename || file.name,
      size: file.fileSize || file.size,
      type: file.type, // 0-文件，1-文件夹
      isFolder: file.type === 1,
      isFile: file.type === 0,
      
      // 格式化时间
      createTime: file.createTime ? new Date(file.createTime).toLocaleString() : null,
      updateTime: file.updateTime ? new Date(file.updateTime).toLocaleString() : null,
      accessTime: file.accessTime ? new Date(file.accessTime).toLocaleString() : null,
      
      // 文件类型信息
      mimeType: file.mimeType || file.contentType,
      extension: this.getFileExtension(file.fileName || file.filename || file.name),
      
      // 下载信息
      downloadUrl: file.downloadUrl,
      directLinkUrl: file.directLinkUrl,
      
      // 权限信息
      canDownload: file.canDownload !== false,
      canEdit: file.canEdit !== false,
      canDelete: file.canDelete !== false,
      canShare: file.canShare !== false,
      
      // 文件属性
      isHidden: file.isHidden || false,
      isReadOnly: file.isReadOnly || false,
      isSystem: file.isSystem || false,
      
      // 存储信息
      storageType: file.storageType || 'cloud', // cloud, local, etc.
      encryptionType: file.encryptionType || 'none',
      
      // 标签信息
      tags: file.tags || [],
      
      // 分享信息
      shareInfo: file.shareInfo || null,
      
      // 版本信息
      version: file.version || '1.0',
      versionCount: file.versionCount || 1
    }
  }

  /**
   * 获取文件扩展名
   * @param {string} fileName 文件名
   * @returns {string} 文件扩展名
   */
  getFileExtension(fileName) {
    if (!fileName) return ''
    const lastDotIndex = fileName.lastIndexOf('.')
    return lastDotIndex > 0 ? fileName.substring(lastDotIndex + 1).toLowerCase() : ''
  }

  /**
   * 搜索文件 - 根据文件名搜索
   * @param {string} keyword 搜索关键词
   * @param {Object} options 搜索选项
   */
  async searchFiles(keyword, options = {}) {
    try {
      console.log('🔍 搜索文件:', keyword)

      const searchOptions = {
        ...options,
        fileName: keyword // 文件名模糊搜索
      }

      return await this.listFiles('/', searchOptions)
    } catch (error) {
      console.error('搜索文件失败:', error)
      return {
        success: false,
        data: {
          fileList: [],
          total: 0
        },
        message: error.message
      }
    }
  }

  /**
   * 获取文件夹统计信息
   * @param {number} folderId 文件夹ID
   */
  async getFolderStats(folderId) {
    try {
      console.log('📊 获取文件夹统计信息:', folderId)

      const result = await this.listFiles('/', {
        parentFileID: folderId,
        limit: 1000
      })

      if (result.success) {
        const fileList = result.data.fileList
        const stats = {
          totalFiles: 0,
          totalFolders: 0,
          totalSize: 0,
          fileTypes: {},
          recentFiles: [],
          oldestFiles: []
        }

        fileList.forEach(file => {
          if (file.isFolder) {
            stats.totalFolders++
          } else {
            stats.totalFiles++
            stats.totalSize += file.size || 0
            
            const ext = file.extension
            if (ext) {
              stats.fileTypes[ext] = (stats.fileTypes[ext] || 0) + 1
            }
          }
        })

        // 按修改时间排序
        const sortedFiles = fileList
          .filter(file => file.isFile)
          .sort((a, b) => new Date(b.updateTime) - new Date(a.updateTime))

        stats.recentFiles = sortedFiles.slice(0, 5)
        stats.oldestFiles = sortedFiles.slice(-5).reverse()

        return {
          success: true,
          data: stats
        }
      } else {
        throw new Error(result.message)
      }
    } catch (error) {
      console.error('获取文件夹统计信息失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 获取文件下载链接
   * @param {number} fileId 文件ID
   */
  async getFileDownloadUrl(fileId) {
    try {
      // 使用官方API路径获取下载信息
      const result = await this.request('GET', '/api/v1/file/download_info', {
        fileID: parseInt(fileId)
      })

      if (result && result.code === 0) {
        return result.data?.downloadUrl
      } else {
        throw new Error(result?.message || '获取下载链接失败')
      }
    } catch (error) {
      console.error('获取下载链接失败:', error)
      throw new Error(`获取下载链接失败: ${error.message}`)
    }
  }

  /**
   * 获取文件下载URL（通过文件ID）
   * @param {number} fileId 文件ID
   */
  async getDownloadUrl(fileId) {
    try {
      const result = await this.request('GET', '/api/v1/file/download_info', {
        fileID: parseInt(fileId)
      })

      if (result && result.code === 0) {
        // 返回完整的响应数据，包含文件名等信息
        return {
          downloadUrl: result.data?.downloadUrl,
          fileName: result.data?.fileName || result.data?.filename || result.data?.name,
          fileSize: result.data?.fileSize || result.data?.size,
          fileType: result.data?.fileType || result.data?.type,
          ...result.data // 包含所有原始数据
        }
      } else {
        throw new Error(result?.message || '获取下载URL失败')
      }
    } catch (error) {
      console.error('获取下载URL失败:', error)
      throw new Error(`获取下载URL失败: ${error.message}`)
    }
  }

  /**
   * 获取文件信息 - 递归查找文件
   * @param {number} fileId 文件ID
   */
  async getFileInfo(fileId) {
    try {
      const targetFileId = parseInt(fileId)
      console.log('开始查找文件ID:', targetFileId)

      // 递归查找文件的函数
      const findFileRecursively = async (parentId = 0, depth = 0) => {
        if (depth > 10) { // 防止无限递归
          console.warn('递归深度超过限制，停止查找')
          return null
        }

        console.log(`在目录 ${parentId} 中查找文件 (深度: ${depth})`)

        // 修复：添加必需的 orderBy 和 orderDirection 参数
        const result = await this.request('GET', '/api/v1/file/list', {
          parentFileID: parentId,
          page: 1,
          limit: 1000,
          orderBy: 'fileName',
          orderDirection: 'asc'
        })

        if (result && result.code === 0) {
          const fileList = result.data?.fileList || []

          // 先在当前目录查找目标文件
          const targetFile = fileList.find(file => file.fileID === targetFileId)
          if (targetFile) {
            console.log('找到目标文件:', targetFile)
            return targetFile
          }

          // 如果没找到，递归查找子目录
          for (const file of fileList) {
            if (file.type === 1) { // type=1 表示文件夹
              const foundFile = await findFileRecursively(file.fileID, depth + 1)
              if (foundFile) {
                return foundFile
              }
            }
          }
        }

        return null
      }

      const targetFile = await findFileRecursively()

      if (targetFile) {
        return {
          success: true,
          data: targetFile
        }
      } else {
        throw new Error('文件不存在或已被删除')
      }
    } catch (error) {
      console.error('获取文件信息失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 更新文件 - 新的实现：先上传新文件，再删除旧文件
   * @param {number} oldFileId 旧文件ID
   * @param {File} newFile 新文件
   * @param {string} newFileName 新文件名（可选，默认使用原文件名）
   * @returns {Promise<Object>} 更新结果
   */
  async updateFile(oldFileId, newFile, newFileName = null) {
    try {
      console.log('🔄 开始更新文件，使用新策略：先上传新文件，再删除旧文件')
      console.log('旧文件ID:', oldFileId, '新文件:', newFile.name)

      // 步骤1: 获取旧文件信息
      console.log('步骤1: 获取旧文件信息...')
      const oldFileInfo = await this.getFileInfo(oldFileId)
      
      if (!oldFileInfo.success || !oldFileInfo.data) {
        throw new Error(`无法获取旧文件信息: ${oldFileInfo.message || '文件不存在'}`)
      }

      const oldFile = oldFileInfo.data
      const parentFolderId = oldFile.parentFileID || oldFile.parentID || 0
      const targetFileName = newFileName || oldFile.fileName || oldFile.filename || oldFile.name || newFile.name

      console.log('旧文件信息:', {
        文件名: oldFile.fileName || oldFile.filename || oldFile.name,
        父目录ID: parentFolderId,
        文件ID: oldFileId,
        目标文件名: targetFileName
      })

      // 步骤2: 上传新文件到相同位置
      console.log('步骤2: 上传新文件...')
      const uploadResult = await this.uploadFile(newFile, targetFileName, {
        parentFileID: parentFolderId
      })

      if (!uploadResult.success) {
        throw new Error(`上传新文件失败: ${uploadResult.message}`)
      }

      const newFileId = uploadResult.data?.fileID || uploadResult.fileId
      console.log('新文件上传成功，ID:', newFileId)

      // 步骤3: 删除旧文件
      console.log('步骤3: 删除旧文件...')
      const deleteResult = await this.deleteFile(oldFileId)

      if (!deleteResult.success) {
        console.warn(`删除旧文件失败: ${deleteResult.message}，但新文件已上传成功`)
        // 即使删除失败，也返回成功，因为新文件已经上传
      } else {
        console.log('旧文件删除成功')
      }

      return {
        success: true,
        data: {
          oldFile: {
            id: oldFileId,
            name: oldFile.fileName || oldFile.filename || oldFile.name,
            deleted: deleteResult.success
          },
          newFile: {
            id: newFileId,
            name: targetFileName,
            uploaded: true
          },
          strategy: '先上传新文件，再删除旧文件'
        },
        message: '文件更新成功'
      }

    } catch (error) {
      console.error('更新文件失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 创建文件夹 - 完全重新实现，严格按照官方API文档
   * API: POST /upload/v1/file/mkdir
   * 参数: { name: string, parentID: number }
   * 请求头: Authorization: Bearer {token}, Platform: open_platform, Content-Type: application/json
   *
   * @param {string} folderName 文件夹名称
   * @param {number} parentID 父文件夹ID（必须是有效的目录ID，不能是0）
   * @returns {Promise<Object>} 创建结果
   */
  async createFolder(folderName, parentID = null) {
    console.log('🚀 开始创建文件夹 - 使用官方API规范')

    try {
      // 1. 参数验证
      if (!folderName || typeof folderName !== 'string' || folderName.trim() === '') {
        throw new Error('文件夹名称不能为空且必须是字符串')
      }

      // 2. 确定父目录ID - 必须使用配置的basePath目录ID，不允许使用0
      let validParentID = null

      if (parentID !== null && parentID !== undefined) {
        validParentID = parseInt(parentID)
      } else if (this.config.basePath) {
        validParentID = parseInt(this.config.basePath)
      }

      // 检查配置状态
      console.log('🔍 配置检查:', {
        传入的parentID: parentID,
        配置的basePath: this.config.basePath,
        解析后的validParentID: validParentID,
        basePath类型: typeof this.config.basePath,
        basePath是否为空: !this.config.basePath
      })

      // 首先检查是否配置了basePath
      if (!this.config.basePath || this.config.basePath.trim() === '') {
        throw new Error('请在云盘设置中配置basePath目录ID，不能使用根目录。当前basePath为空或未配置。')
      }

      // 验证parentID必须是有效的正整数
      if (isNaN(validParentID) || validParentID <= 0) {
        throw new Error(`parentID必须是有效的目录ID（大于0）。当前配置的basePath: "${this.config.basePath}"，解析后的ID: ${validParentID}。请确保basePath是一个有效的数字ID。`)
      }

      console.log('📋 创建文件夹参数验证通过:', {
        文件夹名称: folderName.trim(),
        父目录ID: validParentID,
        配置的basePath: this.config.basePath,
        API端点: '/upload/v1/file/mkdir'
      })

      // 3. 确保有访问令牌
      if (!this.accessToken) {
        console.log('🔑 访问令牌不存在，重新获取...')
        const tokenResult = await this.getAccessToken()
        if (!tokenResult.success) {
          throw new Error('无法获取访问令牌: ' + tokenResult.error)
        }
      }

      // 4. 准备API请求数据 - 严格按照官方文档格式
      const requestData = {
        name: folderName.trim(),    // string, 必填 - 目录名（注：不能重名）
        parentID: validParentID     // number, 必填 - 父目录id，上传到根目录时填写 0
      }

      console.log('📤 API请求数据:', requestData)
      console.log('📤 请求头将包含:', {
        'Authorization': 'Bearer ' + (this.accessToken ? this.accessToken.substring(0, 20) + '...' : '无'),
        'Platform': 'open_platform',
        'Content-Type': 'application/json'
      })

      // 5. 添加延迟避免API限流
      await this.delay(500)

      // 6. 发送API请求
      console.log('🌐 发送创建文件夹请求...')
      const result = await this.request('POST', '/upload/v1/file/mkdir', requestData)

      console.log('📥 API响应:', {
        code: result?.code,
        message: result?.message,
        data: result?.data
      })

      // 7. 处理API响应
      if (result && result.code === 0) {
        const createdDirID = result.data?.dirID || result.data

        console.log('✅ 文件夹创建成功!', {
          创建的目录ID: createdDirID,
          文件夹名称: folderName.trim(),
          父目录ID: validParentID
        })

        return {
          success: true,
          data: {
            dirID: createdDirID,
            fileID: createdDirID, // 兼容性字段
            fileName: folderName.trim(),
            parentID: validParentID,
            type: 1 // 1表示文件夹
          },
          message: '文件夹创建成功'
        }
      } else {
        // 8. 处理错误响应
        const errorMessage = this.handleCreateFolderError(result)
        throw new Error(errorMessage)
      }

    } catch (error) {
      console.error('❌ 创建文件夹失败:', {
        错误信息: error.message,
        文件夹名称: folderName,
        父目录ID: parentID,
        错误详情: error
      })

      // 返回失败结果而不是抛出错误
      return {
        success: false,
        message: error.message,
        error: error
      }
    }
  }

  /**
   * 处理创建文件夹的错误响应
   * @param {Object} result API响应结果
   * @returns {string} 错误信息
   */
  handleCreateFolderError(result) {
    if (!result) {
      return '服务器无响应'
    }

    switch (result.code) {
      case 401:
        return '认证失败，请检查API密钥或重新获取访问令牌'
      case 403:
        return '权限不足，请检查账户权限'
      case 429:
        return 'API调用过于频繁，请稍后再试'
      case 40004:
        return '文件夹已存在，请使用不同的名称'
      case 40001:
        return '参数错误，请检查文件夹名称和父目录ID'
      default:
        return result.message || `未知错误 (错误码: ${result.code})`
    }
  }

  /**
   * 检查文件夹是否存在
   * @param {string} folderName 文件夹名称
   * @param {number} parentFileID 父文件夹ID
   * @returns {Promise<Object|null>} 文件夹信息或null
   */
  async checkFolderExists(folderName, parentFileID = null) {
    try {
      // 确定父目录ID，优先使用传入的参数，否则使用配置的basePath
      let validParentFileID = null
      if (parentFileID !== null && parentFileID !== undefined) {
        validParentFileID = parseInt(parentFileID)
      } else if (this.config.basePath) {
        validParentFileID = parseInt(this.config.basePath)
      } else {
        validParentFileID = 0 // 最后才使用根目录
      }

      console.log('🔍 检查文件夹是否存在:', {
        文件夹名: folderName,
        父目录ID: validParentFileID,
        配置的basePath: this.config.basePath
      })

      const fileList = await this.listFiles('/', {
        parentFileID: validParentFileID,
        limit: 1000
      })

      if (fileList?.success && fileList.data?.fileList) {
        const folder = fileList.data.fileList.find(item =>
          item.type === 1 && // type=1表示文件夹
          (item.fileName === folderName || item.filename === folderName || item.name === folderName)
        )

        if (folder) {
          return {
            fileID: folder.fileID,
            fileName: folder.fileName || folder.filename || folder.name,
            parentFileID: parentFileID
          }
        }
      }

      return null
    } catch (error) {
      console.error('检查文件夹是否存在失败:', error)
      return null
    }
  }

  /**
   * 创建或获取文件夹
   * @param {string} folderName 文件夹名称
   * @param {number} parentFileID 父文件夹ID
   * @returns {Promise<Object>} 文件夹信息
   */
  async ensureFolder(folderName, parentFileID = null) {
    // 先检查文件夹是否存在
    const existingFolder = await this.checkFolderExists(folderName, parentFileID)

    if (existingFolder) {
      console.log(`文件夹 "${folderName}" 已存在:`, existingFolder)
      return {
        success: true,
        data: existingFolder,
        existed: true
      }
    }

    // 文件夹不存在，创建新文件夹
    console.log(`创建新文件夹 "${folderName}" 在父目录 ${parentFileID}`)
    const createResult = await this.createFolder(folderName, parentFileID)

    if (createResult.success) {
      return {
        success: true,
        data: createResult.data,
        existed: false
      }
    } else {
      throw new Error(`创建文件夹失败: ${createResult.message}`)
    }
  }

  /**
   * 计算文件MD5
   * @param {File} file 文件对象
   * @returns {Promise<string>} MD5哈希值
   */
  async calculateFileMD5(file) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader()
      reader.onload = function(e) {
        const arrayBuffer = e.target.result
        const wordArray = CryptoJS.lib.WordArray.create(arrayBuffer)
        const md5Hash = CryptoJS.MD5(wordArray).toString()
        resolve(md5Hash)
      }
      reader.onerror = function(e) {
        reject(new Error('计算文件MD5失败'))
      }
      reader.readAsArrayBuffer(file)
    })
  }

  /**
   * 检查文件是否已存在（基于MD5）
   * @param {string} md5 文件MD5值
   * @param {number} parentFileID 父目录ID
   * @returns {Promise<Object|null>} 存在的文件信息或null
   */
  async checkFileExists(md5, parentFileID = 0) {
    try {
      // 获取指定目录下的文件列表
      const fileList = await this.listFiles('/', { parentFileID, limit: 1000 })

      if (fileList && fileList.data && fileList.data.fileList) {
        // 查找具有相同MD5的文件
        const existingFile = fileList.data.fileList.find(file =>
          file.etag === md5 && file.type === 0 // type=0表示文件，type=1表示文件夹
        )

        if (existingFile) {
          console.log('找到重复文件:', existingFile)
          return {
            fileID: existingFile.fileID,
            downloadUrl: existingFile.downloadUrl,
            fileName: existingFile.fileName,
            size: existingFile.size
          }
        }
      }

      return null
    } catch (error) {
      console.warn('检查文件是否存在时出错:', error)
      // 如果检查失败，继续正常上传流程
      return null
    }
  }

  /**
   * 创建文件（上传第一步）
   * @param {string} filename 文件名
   * @param {string} md5 文件MD5
   * @param {number} size 文件大小
   * @param {number} parentFileID 父目录ID
   * @returns {Promise<Object>} 创建结果
   */
  async createFile(filename, md5, size, parentFileID = 0) {
    const data = {
      parentFileID,
      filename,
      etag: md5,
      size,
      containDir: false
    }

    const result = await this.request('POST', '/upload/v1/file/create', data)
    return result.data || {}
  }

  /**
   * 获取上传URL
   * @param {string} preuploadID 预上传ID
   * @param {number} sliceNo 分片序号
   * @returns {Promise<string>} 上传URL
   */
  async getUploadUrl(preuploadID, sliceNo = 1) {
    const data = {
      preuploadID,
      sliceNo
    }

    const result = await this.request('POST', '/upload/v1/file/get_upload_url', data)
    return result.data?.presignedURL
  }

  /**
   * 上传文件分片
   * @param {File} file 文件对象
   * @param {number} chunkSize 分片大小
   * @param {string} preuploadID 预上传ID
   * @returns {Promise<boolean>} 上传结果
   */
  async uploadFileChunks(file, chunkSize, preuploadID) {
    let chunkIndex = 0
    let start = 0

    while (start < file.size) {
      const end = Math.min(start + chunkSize, file.size)
      const chunk = file.slice(start, end)

      // 获取上传URL
      const uploadUrl = await this.getUploadUrl(preuploadID, chunkIndex + 1)
      if (!uploadUrl) {
        throw new Error(`获取分片${chunkIndex + 1}上传URL失败`)
      }

      // 上传分片
      const uploadSuccess = await this.uploadChunk(uploadUrl, chunk)
      if (!uploadSuccess) {
        throw new Error(`上传分片${chunkIndex + 1}失败`)
      }

      chunkIndex++
      start = end
    }

    return true
  }

  /**
   * 上传单个分片
   * @param {string} url 上传URL
   * @param {Blob} chunk 分片数据
   * @returns {Promise<boolean>} 上传结果
   */
  async uploadChunk(url, chunk) {
    try {
      const response = await fetch(url, {
        method: 'PUT',
        body: chunk
      })

      return response.ok
    } catch (error) {
      console.error('上传分片失败:', error)
      return false
    }
  }

  /**
   * 完成上传
   * @param {string} preuploadID 预上传ID
   * @returns {Promise<Object>} 完成结果
   */
  async finishUpload(preuploadID) {
    const data = {
      preuploadID
    }

    const result = await this.request('POST', '/upload/v1/file/upload_complete', data)
    return result.data || {}
  }

  // ==================== 直链功能API ====================

  /**
   * 启用直链空间
   * @param {number} fileID 文件夹ID
   * @returns {Promise<Object>} 启用结果
   */
  async enableDirectLink(fileID) {
    console.log('启用直链空间API调用，fileID:', fileID)

    const data = {
      fileID: parseInt(fileID)
    }

    try {
      const result = await this.request('POST', '/api/v1/direct-link/enable', data)
      console.log('启用直链空间API响应:', result)
      return result
    } catch (error) {
      console.error('启用直链空间API失败:', error)
      throw error
    }
  }

  /**
   * 禁用直链空间
   * @param {number} fileID 文件夹ID
   * @returns {Promise<Object>} 禁用结果
   */
  async disableDirectLink(fileID) {
    console.log('禁用直链空间API调用，fileID:', fileID)

    const data = {
      fileID: parseInt(fileID)
    }

    try {
      const result = await this.request('POST', '/api/v1/direct-link/disable', data)
      console.log('禁用直链空间API响应:', result)
      return result
    } catch (error) {
      console.error('禁用直链空间API失败:', error)
      throw error
    }
  }

  /**
   * 获取直链URL
   * @param {number} fileID 文件ID
   * @returns {Promise<Object>} 直链URL结果
   */
  async getDirectLinkUrl(fileID) {
    console.log('获取直链URL API调用，fileID:', fileID)

    const params = {
      fileID: parseInt(fileID)
    }

    try {
      const result = await this.request('GET', '/api/v1/direct-link/url', params)
      console.log('获取直链URL API响应:', result)
      return result
    } catch (error) {
      console.error('获取直链URL API失败:', error)
      throw error
    }
  }

  /**
   * 检查直链空间状态
   * @param {number} fileID 文件夹ID
   * @returns {Promise<Object>} 状态结果
   */
  async checkDirectLinkStatus(fileID) {
    console.log('检查直链空间状态API调用，fileID:', fileID)

    const params = {
      fileID: parseInt(fileID)
    }

    try {
      const result = await this.request('GET', '/api/v1/direct-link/status', params)
      console.log('检查直链空间状态API响应:', result)
      return result
    } catch (error) {
      console.error('检查直链空间状态API失败:', error)
      throw error
    }
  }

  /**
   * 上传文件 - v2版本API（简化实现，使用v1版本作为备选）
   * @param {File} file 文件对象
   * @param {string} path 文件路径
   * @param {Object} options 上传选项
   * @returns {Promise<Object>} 上传结果
   */
  async uploadFileV2(file, path, options = {}) {
    try {
      console.log('🚀 开始使用v2版本API上传文件:', file.name)
      
      // 由于v2版本API可能不可用，我们使用v1版本API作为备选
      console.log('⚠️ v2版本API暂不可用，使用v1版本API作为备选')
      
      const result = await this.uploadFile(file, path, options)
      
      return {
        success: result.success,
        data: result.data,
        message: 'v2版本API（使用v1版本备选）上传成功',
        fallback: true
      }

    } catch (error) {
      console.error('v2版本API上传失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }

  /**
   * 图片上传API（简化实现，使用v1版本作为备选）
   * @param {File} file 图片文件
   * @param {Object} options 上传选项
   * @returns {Promise<Object>} 上传结果
   */
  async uploadImage(file, options = {}) {
    try {
      console.log('🖼️ 开始使用图片上传API:', file.name)
      
      // 检查文件类型
      if (!file.type.startsWith('image/')) {
        throw new Error('只能上传图片文件')
      }

      // 由于图片专用API可能不可用，我们使用v1版本API作为备选
      console.log('⚠️ 图片专用API暂不可用，使用v1版本API作为备选')
      
      const result = await this.uploadFile(file, file.name, options)
      
      return {
        success: result.success,
        data: result.data,
        message: '图片上传API（使用v1版本备选）上传成功',
        fallback: true
      }

    } catch (error) {
      console.error('图片上传失败:', error)
      return {
        success: false,
        message: error.message
      }
    }
  }
}

export default CloudPan123Client
