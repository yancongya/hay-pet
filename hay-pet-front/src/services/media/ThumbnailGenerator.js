/**
 * 缩略图生成器
 * 支持视频和图片的多尺寸缩略图生成
 * 使用Canvas API实现高质量的裁切和缩放
 */

import { isVideoFile, isImageFile } from '@/utils/mediaValidator.js'

/**
 * 缩略图生成器类
 */
export class ThumbnailGenerator {
  constructor(options = {}) {
    this.options = {
      // 默认尺寸配置
      sizes: options.sizes || [
        { name: 'small', width: 150, height: 100 },
        { name: 'medium', width: 300, height: 200 },
        { name: 'large', width: 600, height: 400 }
      ],
      // 默认质量设置
      quality: options.quality || 0.8,
      format: options.format || 'image/jpeg',
      cropMode: options.cropMode || 'cover', // 'cover' 或 'contain'
      // 视频特定设置
      videoTimeOffsets: options.videoTimeOffsets || [1, 3, 5], // 多个时间点
      maxProcessingTime: options.maxProcessingTime || 30000,
      ...options
    }
  }

  /**
   * 为媒体文件生成所有尺寸的缩略图
   * @param {File} file 媒体文件
   * @param {Object} options 生成选项
   * @returns {Promise<Array>} 缩略图数组
   */
  async generateAllThumbnails(file, options = {}) {
    const mergedOptions = { ...this.options, ...options }
    const thumbnails = []

    try {
      if (isVideoFile(file)) {
        console.log('🎬 生成视频缩略图:', file.name)
        const videoThumbnails = await this.generateVideoThumbnails(file, mergedOptions)
        thumbnails.push(...videoThumbnails)
      } else if (isImageFile(file)) {
        console.log('🖼️ 生成图片缩略图:', file.name)
        const imageThumbnails = await this.generateImageThumbnails(file, mergedOptions)
        thumbnails.push(...imageThumbnails)
      } else {
        throw new Error('不支持的文件类型')
      }

      console.log(`✅ 缩略图生成完成，共 ${thumbnails.length} 个`)
      return thumbnails
    } catch (error) {
      console.error('❌ 缩略图生成失败:', error)
      throw error
    }
  }

  /**
   * 生成视频缩略图
   * @param {File} file 视频文件
   * @param {Object} options 选项
   * @returns {Promise<Array>} 视频缩略图数组
   */
  async generateVideoThumbnails(file, options = {}) {
    const { sizes, videoTimeOffsets, quality, format, cropMode } = options
    const thumbnails = []

    // 获取视频元数据
    const videoMetadata = await this.getVideoMetadata(file)
    const duration = videoMetadata.duration

    // 计算实际的时间偏移点
    const timeOffsets = videoTimeOffsets.map(offset => {
      if (offset < 1) return 1 // 最小1秒
      return Math.min(offset, duration - 1) // 不超过视频长度
    }).filter((offset, index, arr) => arr.indexOf(offset) === index) // 去重

    // 为每个尺寸和时间点生成缩略图
    for (const size of sizes) {
      for (let i = 0; i < timeOffsets.length; i++) {
        const timeOffset = timeOffsets[i]
        
        try {
          console.log(`📸 生成 ${size.name} 尺寸缩略图 (${timeOffset}s)...`)
          
          const thumbnail = await this.generateVideoThumbnail(file, {
            ...size,
            timeOffset,
            quality,
            format,
            cropMode
          })

          thumbnails.push({
            ...thumbnail,
            size: size.name,
            timeIndex: i,
            totalTimePoints: timeOffsets.length,
            metadata: {
              originalSize: videoMetadata,
              generatedAt: new Date().toISOString()
            }
          })
        } catch (error) {
          console.warn(`⚠️ ${size.name} 尺寸缩略图生成失败 (${timeOffset}s):`, error.message)
        }
      }
    }

    return thumbnails
  }

  /**
   * 生成图片缩略图
   * @param {File} file 图片文件
   * @param {Object} options 选项
   * @returns {Promise<Array>} 图片缩略图数组
   */
  async generateImageThumbnails(file, options = {}) {
    const { sizes, quality, format, cropMode } = options
    const thumbnails = []

    // 获取图片元数据
    const imageMetadata = await this.getImageMetadata(file)

    // 为每个尺寸生成缩略图
    for (const size of sizes) {
      try {
        console.log(`📸 生成 ${size.name} 尺寸图片缩略图...`)
        
        const thumbnail = await this.generateImageThumbnail(file, {
          ...size,
          quality,
          format,
          cropMode
        })

        thumbnails.push({
          ...thumbnail,
          size: size.name,
          metadata: {
            originalSize: imageMetadata,
            generatedAt: new Date().toISOString()
          }
        })
      } catch (error) {
        console.warn(`⚠️ ${size.name} 尺寸图片缩略图生成失败:`, error.message)
      }
    }

    return thumbnails
  }

  /**
   * 生成单个视频缩略图
   * @param {File} file 视频文件
   * @param {Object} options 选项
   * @returns {Promise<Object>} 缩略图对象
   */
  async generateVideoThumbnail(file, options = {}) {
    const {
      width = 300,
      height = 200,
      timeOffset = 1,
      quality = 0.8,
      format = 'image/jpeg',
      cropMode = 'cover'
    } = options

    return new Promise((resolve, reject) => {
      const video = document.createElement('video')
      const canvas = document.createElement('canvas')
      const ctx = canvas.getContext('2d')
      const objectUrl = URL.createObjectURL(file)

      // 设置超时
      const timeoutId = setTimeout(() => {
        cleanup()
        reject(new Error('缩略图生成超时'))
      }, this.options.maxProcessingTime)

      const cleanup = () => {
        clearTimeout(timeoutId)
        URL.revokeObjectURL(objectUrl)
        video.remove()
        canvas.remove()
      }

      video.addEventListener('loadedmetadata', () => {
        canvas.width = width
        canvas.height = height
        video.currentTime = timeOffset
      })

      video.addEventListener('seeked', () => {
        try {
          this.drawImageWithCrop(ctx, video, width, height, cropMode)
          
          canvas.toBlob((blob) => {
            cleanup()
            resolve({
              blob,
              dataUrl: canvas.toDataURL(format, quality),
              width,
              height,
              timeOffset,
              size: blob.size,
              cropMode,
              format,
              originalSize: {
                width: video.videoWidth,
                height: video.videoHeight
              }
            })
          }, format, quality)
        } catch (error) {
          cleanup()
          reject(error)
        }
      })

      video.addEventListener('error', () => {
        cleanup()
        reject(new Error('视频加载失败'))
      })

      video.preload = 'metadata'
      video.muted = true
      video.src = objectUrl
    })
  }

  /**
   * 生成单个图片缩略图
   * @param {File} file 图片文件
   * @param {Object} options 选项
   * @returns {Promise<Object>} 缩略图对象
   */
  async generateImageThumbnail(file, options = {}) {
    const {
      width = 300,
      height = 200,
      quality = 0.8,
      format = 'image/jpeg',
      cropMode = 'cover'
    } = options

    return new Promise((resolve, reject) => {
      const img = new Image()
      const canvas = document.createElement('canvas')
      const ctx = canvas.getContext('2d')
      const objectUrl = URL.createObjectURL(file)

      const cleanup = () => {
        URL.revokeObjectURL(objectUrl)
        canvas.remove()
      }

      img.onload = () => {
        try {
          canvas.width = width
          canvas.height = height
          
          this.drawImageWithCrop(ctx, img, width, height, cropMode)
          
          canvas.toBlob((blob) => {
            cleanup()
            resolve({
              blob,
              dataUrl: canvas.toDataURL(format, quality),
              width,
              height,
              size: blob.size,
              cropMode,
              format,
              originalSize: {
                width: img.naturalWidth,
                height: img.naturalHeight
              }
            })
          }, format, quality)
        } catch (error) {
          cleanup()
          reject(error)
        }
      }

      img.onerror = () => {
        cleanup()
        reject(new Error('图片加载失败'))
      }

      img.src = objectUrl
    })
  }

  /**
   * 使用裁切模式绘制图像
   * @param {CanvasRenderingContext2D} ctx 画布上下文
   * @param {HTMLImageElement|HTMLVideoElement} source 源图像
   * @param {number} canvasWidth 画布宽度
   * @param {number} canvasHeight 画布高度
   * @param {string} cropMode 裁切模式
   */
  drawImageWithCrop(ctx, source, canvasWidth, canvasHeight, cropMode) {
    const sourceWidth = source.videoWidth || source.naturalWidth || source.width
    const sourceHeight = source.videoHeight || source.naturalHeight || source.height
    
    const sourceAspect = sourceWidth / sourceHeight
    const canvasAspect = canvasWidth / canvasHeight
    
    let sx = 0, sy = 0, sw = sourceWidth, sh = sourceHeight
    let dx = 0, dy = 0, dw = canvasWidth, dh = canvasHeight
    
    if (cropMode === 'cover') {
      // 裁切模式：填满画布，可能裁切部分内容
      if (sourceAspect > canvasAspect) {
        // 源图像更宽，裁切左右
        sw = sourceHeight * canvasAspect
        sx = (sourceWidth - sw) / 2
      } else {
        // 源图像更高，裁切上下
        sh = sourceWidth / canvasAspect
        sy = (sourceHeight - sh) / 2
      }
    } else if (cropMode === 'contain') {
      // 包含模式：完整显示图像，可能有边距
      if (sourceAspect > canvasAspect) {
        // 源图像更宽，上下有边距
        dh = canvasWidth / sourceAspect
        dy = (canvasHeight - dh) / 2
      } else {
        // 源图像更高，左右有边距
        dw = canvasHeight * sourceAspect
        dx = (canvasWidth - dw) / 2
      }
      
      // 清除画布（白色背景）
      ctx.fillStyle = '#ffffff'
      ctx.fillRect(0, 0, canvasWidth, canvasHeight)
    }
    
    // 绘制图像
    ctx.drawImage(source, sx, sy, sw, sh, dx, dy, dw, dh)
  }

  /**
   * 获取视频元数据
   * @param {File} file 视频文件
   * @returns {Promise<Object>} 视频元数据
   */
  async getVideoMetadata(file) {
    return new Promise((resolve, reject) => {
      const video = document.createElement('video')
      const objectUrl = URL.createObjectURL(file)

      const cleanup = () => {
        URL.revokeObjectURL(objectUrl)
        video.remove()
      }

      video.addEventListener('loadedmetadata', () => {
        const metadata = {
          width: video.videoWidth,
          height: video.videoHeight,
          duration: video.duration
        }
        cleanup()
        resolve(metadata)
      })

      video.addEventListener('error', () => {
        cleanup()
        reject(new Error('视频元数据获取失败'))
      })

      video.preload = 'metadata'
      video.muted = true
      video.src = objectUrl
    })
  }

  /**
   * 获取图片元数据
   * @param {File} file 图片文件
   * @returns {Promise<Object>} 图片元数据
   */
  async getImageMetadata(file) {
    return new Promise((resolve, reject) => {
      const img = new Image()
      const objectUrl = URL.createObjectURL(file)

      const cleanup = () => {
        URL.revokeObjectURL(objectUrl)
      }

      img.onload = () => {
        const metadata = {
          width: img.naturalWidth,
          height: img.naturalHeight
        }
        cleanup()
        resolve(metadata)
      }

      img.onerror = () => {
        cleanup()
        reject(new Error('图片元数据获取失败'))
      }

      img.src = objectUrl
    })
  }
}

// 创建默认生成器实例
export const defaultThumbnailGenerator = new ThumbnailGenerator()

// 便捷函数
export const generateAllThumbnails = (file, options) => 
  defaultThumbnailGenerator.generateAllThumbnails(file, options)

export const generateVideoThumbnails = (file, options) => 
  defaultThumbnailGenerator.generateVideoThumbnails(file, options)

export const generateImageThumbnails = (file, options) => 
  defaultThumbnailGenerator.generateImageThumbnails(file, options)

export default ThumbnailGenerator
