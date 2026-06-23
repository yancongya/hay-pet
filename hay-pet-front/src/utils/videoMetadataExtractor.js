/**
 * 视频元数据提取工具
 * 使用HTML5 Video API提取视频的基础信息
 * 包括时长、分辨率、编码格式、音频轨道等
 */

/**
 * 视频元数据提取器类
 */
export class VideoMetadataExtractor {
  constructor(options = {}) {
    this.options = {
      timeout: options.timeout || 30000, // 30秒超时
      enableAudioDetection: options.enableAudioDetection !== false,
      enableCodecDetection: options.enableCodecDetection !== false,
      ...options
    }
  }

  /**
   * 从视频文件提取元数据
   * @param {File} file 视频文件对象
   * @returns {Promise<Object>} 元数据对象
   */
  async extractMetadata(file) {
    if (!file) {
      throw new Error('文件对象为空')
    }

    if (!file.type.startsWith('video/')) {
      throw new Error('不是视频文件')
    }

    return new Promise((resolve, reject) => {
      const video = document.createElement('video')
      const objectUrl = URL.createObjectURL(file)
      
      // 设置超时
      const timeoutId = setTimeout(() => {
        cleanup()
        reject(new Error('视频元数据提取超时'))
      }, this.options.timeout)

      const cleanup = () => {
        clearTimeout(timeoutId)
        URL.revokeObjectURL(objectUrl)
        video.remove()
      }

      const handleError = (error) => {
        cleanup()
        reject(new Error(`视频加载失败: ${error.message || '未知错误'}`))
      }

      const handleLoadedMetadata = async () => {
        try {
          const metadata = {
            // 基础信息
            duration: Math.round(video.duration) || 0,
            width: video.videoWidth || 0,
            height: video.videoHeight || 0,
            resolution: video.videoWidth && video.videoHeight ? 
              `${video.videoWidth}x${video.videoHeight}` : null,
            
            // 文件信息
            fileSize: file.size,
            fileName: file.name,
            mimeType: file.type,
            lastModified: new Date(file.lastModified),
            
            // 计算属性
            aspectRatio: video.videoWidth && video.videoHeight ? 
              (video.videoWidth / video.videoHeight).toFixed(2) : null,
            bitrate: file.size && video.duration ? 
              Math.round((file.size * 8) / video.duration) : null, // bps
            
            // 初始化其他属性
            hasAudio: false,
            codec: null,
            audioCodec: null,
            videoCodec: null,
            frameRate: null,
            
            // 质量评估
            quality: this.assessVideoQuality(video.videoWidth, video.videoHeight, file.size, video.duration)
          }

          // 检测音频轨道
          if (this.options.enableAudioDetection) {
            metadata.hasAudio = await this.detectAudioTrack(video)
          }

          // 检测编码格式
          if (this.options.enableCodecDetection) {
            const codecInfo = await this.detectCodec(video, file)
            metadata.codec = codecInfo.codec
            metadata.videoCodec = codecInfo.videoCodec
            metadata.audioCodec = codecInfo.audioCodec
          }

          // 尝试检测帧率
          try {
            metadata.frameRate = await this.detectFrameRate(video)
          } catch (error) {
            console.warn('帧率检测失败:', error.message)
          }

          cleanup()
          resolve(metadata)
        } catch (error) {
          handleError(error)
        }
      }

      // 设置事件监听器
      video.addEventListener('loadedmetadata', handleLoadedMetadata)
      video.addEventListener('error', (e) => handleError(e.error || new Error('视频加载错误')))
      
      // 设置视频属性
      video.preload = 'metadata'
      video.muted = true // 静音以避免自动播放限制
      video.src = objectUrl
    })
  }

  /**
   * 检测音频轨道
   * @param {HTMLVideoElement} video 视频元素
   * @returns {Promise<boolean>} 是否有音频
   */
  async detectAudioTrack(video) {
    try {
      // 方法1：检查audioTracks
      if (video.audioTracks && video.audioTracks.length > 0) {
        return true
      }

      // 方法2：尝试播放并检测音频上下文
      if (window.AudioContext || window.webkitAudioContext) {
        const AudioContext = window.AudioContext || window.webkitAudioContext
        const audioContext = new AudioContext()
        
        try {
          const source = audioContext.createMediaElementSource(video)
          const analyser = audioContext.createAnalyser()
          source.connect(analyser)
          
          // 简单检测：如果能创建音频源，通常表示有音频
          audioContext.close()
          return true
        } catch (error) {
          audioContext.close()
          return false
        }
      }

      // 方法3：检查视频的mozHasAudio属性（Firefox）
      if (typeof video.mozHasAudio !== 'undefined') {
        return video.mozHasAudio
      }

      // 方法4：检查webkitAudioDecodedByteCount（Chrome/Safari）
      if (typeof video.webkitAudioDecodedByteCount !== 'undefined') {
        return video.webkitAudioDecodedByteCount > 0
      }

      // 默认假设有音频（保守估计）
      return true
    } catch (error) {
      console.warn('音频检测失败:', error.message)
      return true // 默认假设有音频
    }
  }

  /**
   * 检测编码格式
   * @param {HTMLVideoElement} video 视频元素
   * @param {File} file 文件对象
   * @returns {Promise<Object>} 编码信息
   */
  async detectCodec(video, file) {
    const result = {
      codec: null,
      videoCodec: null,
      audioCodec: null
    }

    try {
      // 基于MIME类型推断编码格式
      const mimeType = file.type.toLowerCase()
      
      if (mimeType.includes('mp4')) {
        result.videoCodec = 'H.264'
        result.audioCodec = 'AAC'
        result.codec = 'H.264/AAC'
      } else if (mimeType.includes('webm')) {
        result.videoCodec = 'VP8/VP9'
        result.audioCodec = 'Vorbis/Opus'
        result.codec = 'VP8/VP9'
      } else if (mimeType.includes('ogg')) {
        result.videoCodec = 'Theora'
        result.audioCodec = 'Vorbis'
        result.codec = 'Theora/Vorbis'
      } else if (mimeType.includes('avi')) {
        result.videoCodec = 'Various'
        result.audioCodec = 'Various'
        result.codec = 'AVI Container'
      } else if (mimeType.includes('mov') || mimeType.includes('quicktime')) {
        result.videoCodec = 'H.264'
        result.audioCodec = 'AAC'
        result.codec = 'QuickTime'
      }

      // 尝试使用MediaSource API获取更精确的编码信息
      if (window.MediaSource && MediaSource.isTypeSupported) {
        // 这里可以添加更精确的编码检测逻辑
        // 但需要更复杂的实现，暂时使用基于MIME类型的推断
      }

    } catch (error) {
      console.warn('编码格式检测失败:', error.message)
    }

    return result
  }

  /**
   * 检测帧率
   * @param {HTMLVideoElement} video 视频元素
   * @returns {Promise<number>} 帧率
   */
  async detectFrameRate(video) {
    return new Promise((resolve, reject) => {
      if (!video.requestVideoFrameCallback) {
        // 如果不支持requestVideoFrameCallback，返回估算值
        resolve(30) // 默认30fps
        return
      }

      let frameCount = 0
      let startTime = null
      const maxFrames = 30 // 检测30帧
      
      const frameCallback = (now, metadata) => {
        if (!startTime) {
          startTime = now
        }
        
        frameCount++
        
        if (frameCount >= maxFrames) {
          const duration = (now - startTime) / 1000 // 转换为秒
          const fps = Math.round(frameCount / duration)
          resolve(fps)
        } else {
          video.requestVideoFrameCallback(frameCallback)
        }
      }

      // 开始播放以触发帧回调
      video.currentTime = 1 // 跳到1秒位置
      video.play().then(() => {
        video.requestVideoFrameCallback(frameCallback)
        
        // 5秒后超时
        setTimeout(() => {
          video.pause()
          if (frameCount > 0 && startTime) {
            const duration = (performance.now() - startTime) / 1000
            const fps = Math.round(frameCount / duration)
            resolve(fps)
          } else {
            resolve(30) // 默认值
          }
        }, 5000)
      }).catch(() => {
        resolve(30) // 默认值
      })
    })
  }

  /**
   * 评估视频质量
   * @param {number} width 宽度
   * @param {number} height 高度
   * @param {number} fileSize 文件大小
   * @param {number} duration 时长
   * @returns {string} 质量等级
   */
  assessVideoQuality(width, height, fileSize, duration) {
    if (!width || !height) return 'unknown'
    
    const pixels = width * height
    const bitrate = fileSize && duration ? (fileSize * 8) / duration : 0
    
    // 基于分辨率判断
    if (pixels >= 3840 * 2160) return '4K'
    if (pixels >= 2560 * 1440) return '2K'
    if (pixels >= 1920 * 1080) return '1080p'
    if (pixels >= 1280 * 720) return '720p'
    if (pixels >= 854 * 480) return '480p'
    if (pixels >= 640 * 360) return '360p'
    
    return 'low'
  }

  /**
   * 生成视频缩略图
   * @param {File} file 视频文件
   * @param {Object} options 选项
   * @returns {Promise<Object>} 缩略图信息
   */
  async generateThumbnail(file, options = {}) {
    const {
      timeOffset = 1, // 截图时间点（秒）
      width = 300,
      height = 200,
      quality = 0.8,
      format = 'image/jpeg',
      cropMode = 'cover' // 'cover' (裁切) 或 'contain' (包含)
    } = options

    return new Promise((resolve, reject) => {
      const video = document.createElement('video')
      const canvas = document.createElement('canvas')
      const ctx = canvas.getContext('2d')
      const objectUrl = URL.createObjectURL(file)

      const cleanup = () => {
        URL.revokeObjectURL(objectUrl)
        video.remove()
        canvas.remove()
      }

      video.addEventListener('loadedmetadata', () => {
        // 设置画布尺寸
        canvas.width = width
        canvas.height = height

        // 跳转到指定时间点
        video.currentTime = Math.min(timeOffset, video.duration - 1)
      })

      video.addEventListener('seeked', () => {
        try {
          // 计算裁切参数以避免拉伸
          const videoAspect = video.videoWidth / video.videoHeight
          const canvasAspect = width / height

          let sx = 0, sy = 0, sw = video.videoWidth, sh = video.videoHeight
          let dx = 0, dy = 0, dw = width, dh = height

          if (cropMode === 'cover') {
            // 裁切模式：填满画布，可能裁切部分内容
            if (videoAspect > canvasAspect) {
              // 视频更宽，裁切左右
              sw = video.videoHeight * canvasAspect
              sx = (video.videoWidth - sw) / 2
            } else {
              // 视频更高，裁切上下
              sh = video.videoWidth / canvasAspect
              sy = (video.videoHeight - sh) / 2
            }
          } else {
            // 包含模式：完整显示视频，可能有黑边
            if (videoAspect > canvasAspect) {
              // 视频更宽，上下有黑边
              dh = width / videoAspect
              dy = (height - dh) / 2
            } else {
              // 视频更高，左右有黑边
              dw = height * videoAspect
              dx = (width - dw) / 2
            }

            // 清除画布（黑色背景）
            ctx.fillStyle = '#000000'
            ctx.fillRect(0, 0, width, height)
          }

          // 绘制视频帧到画布
          ctx.drawImage(video, sx, sy, sw, sh, dx, dy, dw, dh)

          // 转换为Blob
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

      video.addEventListener('error', (e) => {
        cleanup()
        reject(new Error('视频加载失败'))
      })

      video.preload = 'metadata'
      video.muted = true
      video.src = objectUrl
    })
  }
}

// 创建默认提取器实例
export const defaultVideoExtractor = new VideoMetadataExtractor()

// 便捷函数
export const extractVideoMetadata = (file, options) => 
  defaultVideoExtractor.extractMetadata(file, options)

export const generateVideoThumbnail = (file, options) => 
  defaultVideoExtractor.generateThumbnail(file, options)

// 工具函数
export const formatDuration = (seconds) => {
  if (!seconds || seconds < 0) return '00:00'
  
  const hours = Math.floor(seconds / 3600)
  const minutes = Math.floor((seconds % 3600) / 60)
  const secs = Math.floor(seconds % 60)
  
  if (hours > 0) {
    return `${hours.toString().padStart(2, '0')}:${minutes.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`
  }
  
  return `${minutes.toString().padStart(2, '0')}:${secs.toString().padStart(2, '0')}`
}

export const formatResolution = (width, height) => {
  if (!width || !height) return 'Unknown'
  return `${width}×${height}`
}

export const formatBitrate = (bitrate) => {
  if (!bitrate) return 'Unknown'
  
  if (bitrate >= 1000000) {
    return `${(bitrate / 1000000).toFixed(1)} Mbps`
  }
  
  if (bitrate >= 1000) {
    return `${(bitrate / 1000).toFixed(1)} Kbps`
  }
  
  return `${bitrate} bps`
}
