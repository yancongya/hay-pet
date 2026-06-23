/**
 * 媒体文件验证工具
 * 支持图片和视频文件的类型检测、大小验证等功能
 * 为视频上传功能提供统一的文件验证接口
 */

// 支持的图片格式
export const SUPPORTED_IMAGE_TYPES = [
  'image/jpeg',
  'image/jpg', 
  'image/png',
  'image/gif',
  'image/webp',
  'image/bmp',
  'image/svg+xml',
  'image/avif'
]

// 支持的视频格式
export const SUPPORTED_VIDEO_TYPES = [
  'video/mp4',
  'video/webm',
  'video/ogg',
  'video/avi',
  'video/mov',
  'video/wmv',
  'video/flv',
  'video/mkv',
  'video/m4v',
  'video/3gp',
  'video/quicktime'
]

// 所有支持的媒体格式
export const SUPPORTED_MEDIA_TYPES = [
  ...SUPPORTED_IMAGE_TYPES,
  ...SUPPORTED_VIDEO_TYPES
]

// 文件扩展名映射
export const IMAGE_EXTENSIONS = ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.svg', '.avif']
export const VIDEO_EXTENSIONS = ['.mp4', '.webm', '.ogg', '.avi', '.mov', '.wmv', '.flv', '.mkv', '.m4v', '.3gp']
export const MEDIA_EXTENSIONS = [...IMAGE_EXTENSIONS, ...VIDEO_EXTENSIONS]

// 文件大小限制（字节）
export const FILE_SIZE_LIMITS = {
  image: 10 * 1024 * 1024,    // 图片：10MB
  video: 100 * 1024 * 1024,   // 视频：100MB
  default: 50 * 1024 * 1024   // 默认：50MB
}

/**
 * 媒体文件验证器类
 */
export class MediaValidator {
  constructor(options = {}) {
    this.options = {
      maxImageSize: options.maxImageSize || FILE_SIZE_LIMITS.image,
      maxVideoSize: options.maxVideoSize || FILE_SIZE_LIMITS.video,
      allowedImageTypes: options.allowedImageTypes || SUPPORTED_IMAGE_TYPES,
      allowedVideoTypes: options.allowedVideoTypes || SUPPORTED_VIDEO_TYPES,
      strictMode: options.strictMode || false, // 严格模式：同时检查MIME类型和文件扩展名
      ...options
    }
  }

  /**
   * 检查是否为图片文件
   * @param {File} file 文件对象
   * @returns {boolean} 是否为图片
   */
  isImageFile(file) {
    if (!file) return false
    
    const mimeTypeCheck = this.options.allowedImageTypes.includes(file.type.toLowerCase())
    
    if (!this.options.strictMode) {
      return mimeTypeCheck
    }
    
    // 严格模式：同时检查扩展名
    const extensionCheck = this.isImageExtension(file.name)
    return mimeTypeCheck && extensionCheck
  }

  /**
   * 检查是否为视频文件
   * @param {File} file 文件对象
   * @returns {boolean} 是否为视频
   */
  isVideoFile(file) {
    if (!file) return false
    
    const mimeTypeCheck = this.options.allowedVideoTypes.includes(file.type.toLowerCase())
    
    if (!this.options.strictMode) {
      return mimeTypeCheck
    }
    
    // 严格模式：同时检查扩展名
    const extensionCheck = this.isVideoExtension(file.name)
    return mimeTypeCheck && extensionCheck
  }

  /**
   * 检查是否为媒体文件（图片或视频）
   * @param {File} file 文件对象
   * @returns {boolean} 是否为媒体文件
   */
  isMediaFile(file) {
    return this.isImageFile(file) || this.isVideoFile(file)
  }

  /**
   * 根据文件扩展名检查是否为图片
   * @param {string} filename 文件名
   * @returns {boolean} 是否为图片
   */
  isImageExtension(filename) {
    if (!filename) return false
    const ext = this.getFileExtension(filename)
    return IMAGE_EXTENSIONS.includes(ext)
  }

  /**
   * 根据文件扩展名检查是否为视频
   * @param {string} filename 文件名
   * @returns {boolean} 是否为视频
   */
  isVideoExtension(filename) {
    if (!filename) return false
    const ext = this.getFileExtension(filename)
    return VIDEO_EXTENSIONS.includes(ext)
  }

  /**
   * 获取文件扩展名
   * @param {string} filename 文件名
   * @returns {string} 扩展名（包含点号）
   */
  getFileExtension(filename) {
    if (!filename) return ''
    const lastDotIndex = filename.lastIndexOf('.')
    return lastDotIndex >= 0 ? filename.slice(lastDotIndex).toLowerCase() : ''
  }

  /**
   * 获取媒体类型
   * @param {File} file 文件对象
   * @returns {string} 媒体类型：'image', 'video', 'unknown'
   */
  getMediaType(file) {
    if (this.isImageFile(file)) return 'image'
    if (this.isVideoFile(file)) return 'video'
    return 'unknown'
  }

  /**
   * 验证文件大小
   * @param {File} file 文件对象
   * @param {number} maxSize 最大大小（字节），可选
   * @returns {boolean} 是否符合大小限制
   */
  validateFileSize(file, maxSize = null) {
    if (!file) return false
    
    let sizeLimit = maxSize
    if (!sizeLimit) {
      const mediaType = this.getMediaType(file)
      sizeLimit = mediaType === 'image' ? this.options.maxImageSize : 
                  mediaType === 'video' ? this.options.maxVideoSize : 
                  FILE_SIZE_LIMITS.default
    }
    
    return file.size <= sizeLimit
  }

  /**
   * 验证文件类型
   * @param {File} file 文件对象
   * @param {Array} allowedTypes 允许的类型数组，可选
   * @returns {boolean} 是否符合类型要求
   */
  validateFileType(file, allowedTypes = null) {
    if (!file) return false
    
    const types = allowedTypes || [...this.options.allowedImageTypes, ...this.options.allowedVideoTypes]
    return types.includes(file.type.toLowerCase())
  }

  /**
   * 综合验证文件
   * @param {File} file 文件对象
   * @param {Object} options 验证选项
   * @returns {Object} 验证结果
   */
  validateFile(file, options = {}) {
    const result = {
      valid: false,
      mediaType: 'unknown',
      errors: [],
      warnings: [],
      fileInfo: null
    }

    if (!file) {
      result.errors.push('文件对象为空')
      return result
    }

    // 获取文件信息
    result.fileInfo = {
      name: file.name,
      size: file.size,
      type: file.type,
      lastModified: file.lastModified,
      extension: this.getFileExtension(file.name)
    }

    // 检查媒体类型
    result.mediaType = this.getMediaType(file)
    
    if (result.mediaType === 'unknown') {
      result.errors.push(`不支持的文件类型: ${file.type}`)
      return result
    }

    // 检查文件大小
    const maxSize = options.maxSize || (result.mediaType === 'image' ? this.options.maxImageSize : this.options.maxVideoSize)
    if (!this.validateFileSize(file, maxSize)) {
      result.errors.push(`文件过大: ${this.formatFileSize(file.size)}，最大支持 ${this.formatFileSize(maxSize)}`)
    }

    // 检查文件名长度
    if (file.name.length > 255) {
      result.errors.push('文件名过长，最大支持255个字符')
    }

    // 检查特殊字符
    if (!/^[a-zA-Z0-9\u4e00-\u9fa5._\-\s()[\]]+$/.test(file.name)) {
      result.warnings.push('文件名包含特殊字符，可能影响上传')
    }

    // 视频文件特殊检查
    if (result.mediaType === 'video') {
      // 检查视频时长限制（需要在后续元数据提取时验证）
      result.warnings.push('视频文件将在上传后进行时长和格式验证')
    }

    result.valid = result.errors.length === 0
    return result
  }

  /**
   * 格式化文件大小
   * @param {number} bytes 字节数
   * @returns {string} 格式化后的大小
   */
  formatFileSize(bytes) {
    if (bytes === 0) return '0 B'
    const k = 1024
    const sizes = ['B', 'KB', 'MB', 'GB', 'TB']
    const i = Math.floor(Math.log(bytes) / Math.log(k))
    return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
  }

  /**
   * 获取推荐的文件格式列表
   * @param {string} mediaType 媒体类型：'image', 'video', 'all'
   * @returns {Array} 推荐格式列表
   */
  getRecommendedFormats(mediaType = 'all') {
    switch (mediaType) {
      case 'image':
        return ['JPEG', 'PNG', 'WebP']
      case 'video':
        return ['MP4', 'WebM', 'MOV']
      default:
        return ['JPEG', 'PNG', 'WebP', 'MP4', 'WebM', 'MOV']
    }
  }
}

// 创建默认验证器实例
export const defaultMediaValidator = new MediaValidator()

// 便捷函数
export const isImageFile = (file) => defaultMediaValidator.isImageFile(file)
export const isVideoFile = (file) => defaultMediaValidator.isVideoFile(file)
export const isMediaFile = (file) => defaultMediaValidator.isMediaFile(file)
export const getMediaType = (file) => defaultMediaValidator.getMediaType(file)
export const validateFile = (file, options) => defaultMediaValidator.validateFile(file, options)
export const formatFileSize = (bytes) => defaultMediaValidator.formatFileSize(bytes)

// 向后兼容的函数
export const safeIsImageFile = (filename) => {
  if (!filename) return false
  return IMAGE_EXTENSIONS.some(ext => filename.toLowerCase().endsWith(ext))
}

export const safeIsVideoFile = (filename) => {
  if (!filename) return false
  return VIDEO_EXTENSIONS.some(ext => filename.toLowerCase().endsWith(ext))
}

export const isPreviewableFile = (filename) => {
  return safeIsImageFile(filename) || safeIsVideoFile(filename)
}
