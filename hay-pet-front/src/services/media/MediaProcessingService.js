/**
 * 媒体处理服务
 * 集成文件验证、元数据提取、缩略图生成等功能
 * 为相册的视频支持提供统一的媒体处理接口
 */

import { MediaValidator, getMediaType } from '@/utils/mediaValidator.js'
import { VideoMetadataExtractor, formatDuration, formatResolution } from '@/utils/videoMetadataExtractor.js'
import { ThumbnailGenerator } from '@/services/media/ThumbnailGenerator.js'

/**
 * 媒体处理服务类
 */
export class MediaProcessingService {
  constructor(options = {}) {
    this.validator = new MediaValidator(options.validator)
    this.videoExtractor = new VideoMetadataExtractor(options.videoExtractor)
    this.thumbnailGenerator = new ThumbnailGenerator(options.thumbnail)

    this.options = {
      enableThumbnailGeneration: options.enableThumbnailGeneration !== false,
      thumbnailSizes: options.thumbnailSizes || [
        { name: 'small', width: 150, height: 100 },
        { name: 'medium', width: 300, height: 200 },
        { name: 'large', width: 600, height: 400 }
      ],
      maxProcessingTime: options.maxProcessingTime || 60000, // 60秒
      cropMode: options.cropMode || 'cover', // 使用裁切而非拉伸
      ...options
    }
  }

  /**
   * 处理上传的媒体文件
   * @param {File} file 文件对象
   * @param {Object} options 处理选项
   * @returns {Promise<Object>} 处理结果
   */
  async processMediaFile(file, options = {}) {
    const startTime = Date.now()
    
    try {
      // 1. 文件验证
      console.log('🔍 开始验证文件:', file.name)
      const validationResult = this.validator.validateFile(file, options.validation)
      
      if (!validationResult.valid) {
        throw new Error(`文件验证失败: ${validationResult.errors.join(', ')}`)
      }

      const mediaType = validationResult.mediaType
      console.log(`✅ 文件验证通过，媒体类型: ${mediaType}`)

      // 2. 基础处理结果
      const result = {
        valid: true,
        mediaType,
        fileInfo: validationResult.fileInfo,
        metadata: null,
        thumbnails: [],
        processingTime: 0,
        warnings: validationResult.warnings || []
      }

      // 3. 根据媒体类型进行特定处理
      if (mediaType === 'video') {
        console.log('🎬 开始处理视频文件')
        await this.processVideoFile(file, result, options)
      } else if (mediaType === 'image') {
        console.log('🖼️ 开始处理图片文件')
        await this.processImageFile(file, result, options)
      }

      // 4. 计算处理时间
      result.processingTime = Date.now() - startTime
      console.log(`⏱️ 媒体处理完成，耗时: ${result.processingTime}ms`)

      return result

    } catch (error) {
      console.error('❌ 媒体处理失败:', error)
      throw new Error(`媒体处理失败: ${error.message}`)
    }
  }

  /**
   * 处理视频文件
   * @param {File} file 视频文件
   * @param {Object} result 结果对象
   * @param {Object} options 选项
   */
  async processVideoFile(file, result, options = {}) {
    try {
      // 提取视频元数据
      console.log('📊 提取视频元数据...')
      const metadata = await this.videoExtractor.extractMetadata(file)
      
      result.metadata = {
        ...metadata,
        // 格式化显示字段
        durationFormatted: formatDuration(metadata.duration),
        resolutionFormatted: formatResolution(metadata.width, metadata.height),
        fileSizeFormatted: this.validator.formatFileSize(metadata.fileSize)
      }

      console.log('📊 视频元数据提取完成:', {
        duration: result.metadata.durationFormatted,
        resolution: result.metadata.resolutionFormatted,
        hasAudio: result.metadata.hasAudio,
        codec: result.metadata.codec
      })

      // 验证视频时长限制
      const maxDuration = options.maxDuration || 600 // 默认10分钟
      if (metadata.duration > maxDuration) {
        result.warnings.push(`视频时长 ${result.metadata.durationFormatted} 超过建议的 ${formatDuration(maxDuration)}`)
      }

      // 生成缩略图
      if (this.options.enableThumbnailGeneration && options.generateThumbnails !== false) {
        console.log('🖼️ 生成视频缩略图...')
        await this.generateThumbnails(file, result, options)
      }

    } catch (error) {
      console.error('视频处理失败:', error)
      result.warnings.push(`视频元数据提取失败: ${error.message}`)
      
      // 创建基础元数据
      result.metadata = {
        duration: 0,
        width: 0,
        height: 0,
        resolution: 'unknown',
        hasAudio: true, // 保守估计
        codec: 'unknown',
        fileSize: file.size,
        fileName: file.name,
        mimeType: file.type
      }
    }
  }

  /**
   * 处理图片文件
   * @param {File} file 图片文件
   * @param {Object} result 结果对象
   * @param {Object} options 选项
   */
  async processImageFile(file, result, options = {}) {
    try {
      // 提取图片元数据
      console.log('📊 提取图片元数据...')
      const metadata = await this.extractImageMetadata(file)
      
      result.metadata = {
        ...metadata,
        fileSizeFormatted: this.validator.formatFileSize(metadata.fileSize)
      }

      console.log('📊 图片元数据提取完成:', {
        resolution: `${metadata.width}×${metadata.height}`,
        size: result.metadata.fileSizeFormatted
      })

      // 生成缩略图
      if (this.options.enableThumbnailGeneration && options.generateThumbnails !== false) {
        console.log('🖼️ 生成图片缩略图...')
        await this.generateThumbnails(file, result, options)
      }

    } catch (error) {
      console.error('图片处理失败:', error)
      result.warnings.push(`图片元数据提取失败: ${error.message}`)
      
      // 创建基础元数据
      result.metadata = {
        width: 0,
        height: 0,
        fileSize: file.size,
        fileName: file.name,
        mimeType: file.type
      }
    }
  }

  /**
   * 提取图片元数据
   * @param {File} file 图片文件
   * @returns {Promise<Object>} 图片元数据
   */
  async extractImageMetadata(file) {
    return new Promise((resolve, reject) => {
      const img = new Image()
      const objectUrl = URL.createObjectURL(file)

      const cleanup = () => {
        URL.revokeObjectURL(objectUrl)
      }

      img.onload = () => {
        const metadata = {
          width: img.naturalWidth,
          height: img.naturalHeight,
          resolution: `${img.naturalWidth}x${img.naturalHeight}`,
          aspectRatio: (img.naturalWidth / img.naturalHeight).toFixed(2),
          fileSize: file.size,
          fileName: file.name,
          mimeType: file.type,
          lastModified: new Date(file.lastModified)
        }

        cleanup()
        resolve(metadata)
      }

      img.onerror = () => {
        cleanup()
        reject(new Error('图片加载失败'))
      }

      img.src = objectUrl
    })
  }

  /**
   * 生成缩略图（统一处理图片和视频）
   * @param {File} file 媒体文件
   * @param {Object} result 结果对象
   * @param {Object} options 选项
   */
  async generateThumbnails(file, result, options = {}) {
    try {
      const thumbnailOptions = {
        sizes: options.thumbnailSizes || this.options.thumbnailSizes,
        quality: options.thumbnailQuality || 0.8,
        format: options.thumbnailFormat || 'image/jpeg',
        cropMode: options.cropMode || this.options.cropMode,
        videoTimeOffsets: options.videoTimeOffsets || [1, 3, 5]
      }

      const thumbnails = await this.thumbnailGenerator.generateAllThumbnails(file, thumbnailOptions)

      // 转换为结果格式
      result.thumbnails = thumbnails.map(thumb => ({
        size: thumb.size,
        width: thumb.width,
        height: thumb.height,
        blob: thumb.blob,
        dataUrl: thumb.dataUrl,
        fileSize: thumb.size,
        timeOffset: thumb.timeOffset || 0,
        timeIndex: thumb.timeIndex || 0,
        cropMode: thumb.cropMode,
        originalSize: thumb.originalSize,
        metadata: thumb.metadata
      }))

      console.log(`✅ 缩略图生成完成，共 ${result.thumbnails.length} 个`)
    } catch (error) {
      console.error('缩略图生成失败:', error)
      result.warnings.push(`缩略图生成失败: ${error.message}`)
    }
  }

  /**
   * 批量处理媒体文件
   * @param {Array<File>} files 文件数组
   * @param {Object} options 处理选项
   * @returns {Promise<Array>} 处理结果数组
   */
  async processMediaFiles(files, options = {}) {
    const results = []
    const maxConcurrent = options.maxConcurrent || 3 // 最大并发数

    console.log(`🚀 开始批量处理 ${files.length} 个文件，最大并发: ${maxConcurrent}`)

    // 分批处理
    for (let i = 0; i < files.length; i += maxConcurrent) {
      const batch = files.slice(i, i + maxConcurrent)
      console.log(`📦 处理批次 ${Math.floor(i / maxConcurrent) + 1}/${Math.ceil(files.length / maxConcurrent)}`)

      const batchPromises = batch.map(async (file, index) => {
        try {
          const result = await this.processMediaFile(file, options)
          return { success: true, file, result, index: i + index }
        } catch (error) {
          console.error(`文件 ${file.name} 处理失败:`, error)
          return { 
            success: false, 
            file, 
            error: error.message, 
            index: i + index 
          }
        }
      })

      const batchResults = await Promise.all(batchPromises)
      results.push(...batchResults)
    }

    const successCount = results.filter(r => r.success).length
    const failCount = results.length - successCount

    console.log(`✅ 批量处理完成: ${successCount} 成功, ${failCount} 失败`)

    return results
  }

  /**
   * 获取支持的媒体格式信息
   * @returns {Object} 格式信息
   */
  getSupportedFormats() {
    return {
      image: {
        types: this.validator.options.allowedImageTypes,
        extensions: ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.svg'],
        maxSize: this.validator.options.maxImageSize,
        recommended: ['JPEG', 'PNG', 'WebP']
      },
      video: {
        types: this.validator.options.allowedVideoTypes,
        extensions: ['.mp4', '.webm', '.ogg', '.avi', '.mov', '.wmv', '.flv', '.mkv'],
        maxSize: this.validator.options.maxVideoSize,
        recommended: ['MP4', 'WebM', 'MOV']
      }
    }
  }
}

// 创建默认服务实例
export const defaultMediaProcessor = new MediaProcessingService()

// 便捷函数
export const processMediaFile = (file, options) => 
  defaultMediaProcessor.processMediaFile(file, options)

export const processMediaFiles = (files, options) => 
  defaultMediaProcessor.processMediaFiles(files, options)

export const getSupportedFormats = () => 
  defaultMediaProcessor.getSupportedFormats()

export default MediaProcessingService
