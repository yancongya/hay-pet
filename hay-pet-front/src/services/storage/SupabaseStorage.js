/**
 * Supabase存储策略实现
 * 兼容现有的Supabase存储逻辑
 */

import StorageStrategy from './StorageStrategy.js'

export class SupabaseStorage extends StorageStrategy {
  constructor(supabaseClient, config = {}) {
    super(config)
    this.name = 'supabase'
    this.supabase = supabaseClient
    
    // 默认配置
    this.defaultConfig = {
      bucket: 'pet-media',
      maxFileSize: 50 * 1024 * 1024, // 50MB
      allowedTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp'],
      cacheControl: '3600',
      ...config
    }
  }

  /**
   * 验证配置
   */
  validateConfig() {
    if (!this.supabase) {
      console.error('Supabase客户端未初始化')
      return false
    }
    return true
  }

  /**
   * 测试连接
   */
  async testConnection() {
    try {
      // 测试Supabase连接
      const { data: { user } } = await this.supabase.auth.getUser()
      
      if (!user) {
        return {
          success: false,
          message: '用户未登录',
          provider: 'Supabase Storage'
        }
      }

      // 测试存储桶访问
      const { data, error } = await this.supabase.storage
        .from(this.defaultConfig.bucket)
        .list('', { limit: 1 })

      if (error) {
        return {
          success: false,
          message: `存储桶访问失败: ${error.message}`,
          provider: 'Supabase Storage'
        }
      }

      return {
        success: true,
        message: '连接成功',
        provider: 'Supabase Storage'
      }
    } catch (error) {
      return {
        success: false,
        message: `连接失败: ${error.message}`,
        provider: 'Supabase Storage'
      }
    }
  }

  /**
   * 上传文件
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   */
  async upload(file, options = {}) {
    // 验证文件
    if (!this.validateFileType(file, this.defaultConfig.allowedTypes)) {
      throw new Error(`不支持的文件类型: ${file.type}`)
    }

    if (!this.validateFileSize(file, this.defaultConfig.maxFileSize)) {
      throw new Error(`文件过大，最大支持 ${this.formatFileSize(this.defaultConfig.maxFileSize)}`)
    }

    // 生成文件路径
    const path = this.generatePath(file, options)

    try {
      // 获取当前用户
      const { data: { user } } = await this.supabase.auth.getUser()
      if (!user) {
        throw new Error('用户未登录')
      }

      // 上传到Supabase Storage
      const { data: uploadData, error: uploadError } = await this.supabase.storage
        .from(this.defaultConfig.bucket)
        .upload(path, file, {
          contentType: file.type,
          cacheControl: this.defaultConfig.cacheControl,
          upsert: options.overwrite || false
        })

      if (uploadError) {
        throw new Error(`上传失败: ${uploadError.message}`)
      }

      // 获取公开URL
      const { data: { publicUrl } } = this.supabase.storage
        .from(this.defaultConfig.bucket)
        .getPublicUrl(path)

      return {
        url: publicUrl,
        path: uploadData.path,
        size: file.size,
        type: file.type,
        storage_type: this.name,
        uploadTime: new Date().toISOString()
      }
    } catch (error) {
      console.error('Supabase上传失败:', error)
      throw new Error(`上传失败: ${error.message}`)
    }
  }

  /**
   * 删除文件
   * @param {string} path 文件路径
   */
  async delete(path) {
    try {
      const { error } = await this.supabase.storage
        .from(this.defaultConfig.bucket)
        .remove([path])

      if (error) {
        throw new Error(`删除失败: ${error.message}`)
      }

      return {
        success: true,
        path,
        storage_type: this.name,
        deleteTime: new Date().toISOString()
      }
    } catch (error) {
      console.error('Supabase删除失败:', error)
      throw new Error(`删除失败: ${error.message}`)
    }
  }

  /**
   * 获取文件URL
   * @param {string} path 文件路径
   */
  async getUrl(path) {
    try {
      const { data: { publicUrl } } = this.supabase.storage
        .from(this.defaultConfig.bucket)
        .getPublicUrl(path)

      return publicUrl
    } catch (error) {
      console.error('获取文件URL失败:', error)
      throw new Error(`获取URL失败: ${error.message}`)
    }
  }

  /**
   * 列出文件
   * @param {string} prefix 路径前缀
   * @param {Object} options 查询选项
   */
  async list(prefix = '', options = {}) {
    try {
      const { data, error } = await this.supabase.storage
        .from(this.defaultConfig.bucket)
        .list(prefix, {
          limit: options.limit || 100,
          offset: options.offset || 0,
          sortBy: options.sortBy || { column: 'created_at', order: 'desc' }
        })

      if (error) {
        throw new Error(`列出文件失败: ${error.message}`)
      }

      return {
        files: data || [],
        total: data?.length || 0,
        hasMore: (data?.length || 0) >= (options.limit || 100),
        nextOffset: (options.offset || 0) + (data?.length || 0)
      }
    } catch (error) {
      console.error('列出文件失败:', error)
      throw new Error(`列出文件失败: ${error.message}`)
    }
  }

  /**
   * 获取文件信息
   * @param {string} path 文件路径
   */
  async getFileInfo(path) {
    try {
      // Supabase Storage没有直接的文件信息API，通过list获取
      const pathParts = path.split('/')
      const fileName = pathParts.pop()
      const directory = pathParts.join('/')

      const { data, error } = await this.supabase.storage
        .from(this.defaultConfig.bucket)
        .list(directory, {
          search: fileName
        })

      if (error) {
        throw new Error(`获取文件信息失败: ${error.message}`)
      }

      const fileInfo = data?.find(item => item.name === fileName)
      if (!fileInfo) {
        throw new Error('文件不存在')
      }

      return {
        path,
        size: fileInfo.metadata?.size,
        type: fileInfo.metadata?.mimetype,
        createTime: fileInfo.created_at,
        updateTime: fileInfo.updated_at,
        storage_type: this.name
      }
    } catch (error) {
      console.error('获取文件信息失败:', error)
      throw new Error(`获取文件信息失败: ${error.message}`)
    }
  }

  /**
   * 创建目录（Supabase Storage不需要显式创建目录）
   * @param {string} path 目录路径
   */
  async createDirectory(path) {
    // Supabase Storage会在上传文件时自动创建目录
    return {
      success: true,
      message: 'Supabase Storage会在上传文件时自动创建目录',
      path
    }
  }

  /**
   * 生成文件路径（重写父类方法）
   * @param {File} file 文件对象
   * @param {Object} options 选项
   */
  generatePath(file, options = {}) {
    const { petId, userId, customPath } = options
    
    // 如果提供了自定义路径，直接使用
    if (customPath) {
      return customPath
    }
    
    const timestamp = Date.now()
    const randomStr = Math.random().toString(36).substr(2, 9)
    const ext = file.name.split('.').pop()
    const fileName = `${timestamp}_${randomStr}.${ext}`
    
    // 构建路径：userId/petId/fileName
    let path = ''
    
    if (userId) {
      path += `${userId}/`
    }
    
    if (petId) {
      path += `${petId}/`
    }
    
    path += fileName
    
    return path
  }

  /**
   * 获取存储使用情况
   */
  async getStorageUsage() {
    try {
      // 获取当前用户的所有文件
      const { data: { user } } = await this.supabase.auth.getUser()
      if (!user) {
        throw new Error('用户未登录')
      }

      const { data, error } = await this.supabase.storage
        .from(this.defaultConfig.bucket)
        .list(user.id, {
          limit: 1000 // 获取更多文件来计算使用量
        })

      if (error) {
        throw new Error(`获取存储使用情况失败: ${error.message}`)
      }

      const totalSize = data?.reduce((sum, file) => {
        return sum + (file.metadata?.size || 0)
      }, 0) || 0

      return {
        totalFiles: data?.length || 0,
        totalSize,
        formattedSize: this.formatFileSize(totalSize),
        storage_type: this.name
      }
    } catch (error) {
      console.error('获取存储使用情况失败:', error)
      throw new Error(`获取存储使用情况失败: ${error.message}`)
    }
  }
}

export default SupabaseStorage
