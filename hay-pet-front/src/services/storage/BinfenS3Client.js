/**
 * 滨纷云S3兼容存储客户端
 * 基于AWS SDK v3实现，兼容S3 API
 */

import { S3Client, ListBucketsCommand, ListObjectsV2Command, PutObjectCommand, GetObjectCommand, DeleteObjectCommand, HeadBucketCommand } from '@aws-sdk/client-s3'
import { getSignedUrl } from '@aws-sdk/s3-request-presigner'

export class BinfenS3Client {
  constructor(config) {
    this.config = config
    this.client = null
    this.initClient()
  }

  /**
   * 初始化S3客户端
   */
  initClient() {
    if (!this.config.accessKeyId || !this.config.secretAccessKey || !this.config.endpoint) {
      throw new Error('缺少必要的配置信息')
    }

    // 验证和格式化endpoint
    let endpoint = this.config.endpoint.trim()
    if (!endpoint) {
      throw new Error('Endpoint不能为空')
    }

    // 如果没有协议前缀，添加https://
    if (!endpoint.startsWith('http://') && !endpoint.startsWith('https://')) {
      endpoint = 'https://' + endpoint
    }

    // 验证URL格式
    try {
      new URL(endpoint)
    } catch (error) {
      throw new Error(`Endpoint格式无效: ${endpoint}。请输入有效的URL，例如: https://s3.binfen.com`)
    }

    this.client = new S3Client({
      region: 'auto', // 滨纷云使用auto region
      endpoint: endpoint,
      credentials: {
        accessKeyId: this.config.accessKeyId,
        secretAccessKey: this.config.secretAccessKey
      },
      forcePathStyle: true // 滨纷云需要使用路径样式
    })
  }

  /**
   * 测试连接
   */
  async testConnection() {
    try {
      if (!this.client) {
        this.initClient()
      }

      // 尝试列出存储桶来测试连接
      const command = new ListBucketsCommand({})
      const response = await this.client.send(command)
      
      return {
        success: true,
        message: `连接成功，找到 ${response.Buckets?.length || 0} 个存储桶`,
        buckets: response.Buckets || []
      }
    } catch (error) {
      console.error('滨纷云S3连接测试失败:', error)
      return {
        success: false,
        message: `连接失败: ${error.message}`,
        error: error.message
      }
    }
  }

  /**
   * 列出所有存储桶
   */
  async listBuckets() {
    try {
      const command = new ListBucketsCommand({})
      const response = await this.client.send(command)
      
      return {
        success: true,
        buckets: response.Buckets?.map(bucket => ({
          name: bucket.Name,
          creationDate: bucket.CreationDate?.toISOString()
        })) || []
      }
    } catch (error) {
      console.error('列出存储桶失败:', error)
      return {
        success: false,
        error: error.message
      }
    }
  }

  /**
   * 获取存储桶信息
   */
  async getBucketInfo(bucketName) {
    try {
      const command = new HeadBucketCommand({ Bucket: bucketName })
      await this.client.send(command)
      
      return {
        success: true,
        message: `存储桶 ${bucketName} 可访问`
      }
    } catch (error) {
      console.error('获取存储桶信息失败:', error)
      return {
        success: false,
        error: error.message
      }
    }
  }

  /**
   * 列出对象
   */
  async listObjects(bucketName, prefix = '', delimiter = '/') {
    try {
      const command = new ListObjectsV2Command({
        Bucket: bucketName,
        Prefix: prefix,
        Delimiter: delimiter
      })
      
      const response = await this.client.send(command)
      
      const objects = []
      
      // 添加文件夹（CommonPrefixes）
      if (response.CommonPrefixes) {
        response.CommonPrefixes.forEach(prefix => {
          const folderName = prefix.Prefix.slice(prefix.Prefix.lastIndexOf('/', prefix.Prefix.length - 2) + 1, -1)
          objects.push({
            key: prefix.Prefix,
            displayName: folderName,
            isFolder: true,
            size: 0,
            lastModified: null
          })
        })
      }
      
      // 添加文件（Contents）
      if (response.Contents) {
        response.Contents.forEach(obj => {
          // 跳过当前目录本身
          if (obj.Key === prefix) return
          
          const fileName = obj.Key.split('/').pop()
          objects.push({
            key: obj.Key,
            displayName: fileName,
            isFolder: false,
            size: obj.Size,
            lastModified: obj.LastModified?.toISOString()
          })
        })
      }
      
      return {
        success: true,
        objects: objects
      }
    } catch (error) {
      console.error('列出对象失败:', error)
      return {
        success: false,
        error: error.message
      }
    }
  }

  /**
   * 上传文件
   */
  async uploadFile(bucketName, key, file, onProgress = null) {
    try {
      // 处理文件数据，确保在浏览器环境中正确工作
      let fileBody
      
      if (file instanceof File || file instanceof Blob) {
        // 在浏览器环境中，将 File/Blob 转换为 ArrayBuffer
        fileBody = await file.arrayBuffer()
      } else if (file instanceof ArrayBuffer) {
        fileBody = file
      } else if (typeof file === 'string') {
        // 如果是字符串，转换为 Uint8Array
        fileBody = new TextEncoder().encode(file)
      } else {
        // 其他情况直接使用
        fileBody = file
      }
      
      const command = new PutObjectCommand({
        Bucket: bucketName,
        Key: key,
        Body: fileBody,
        ContentType: (file instanceof File || file instanceof Blob) ? (file.type || 'application/octet-stream') : 'application/octet-stream'
      })
      
      const response = await this.client.send(command)
      
      return {
        success: true,
        message: '文件上传成功',
        etag: response.ETag,
        key: key
      }
    } catch (error) {
      console.error('文件上传失败:', error)
      return {
        success: false,
        error: error.message
      }
    }
  }

  /**
   * 下载文件（生成预签名URL）
   */
  async downloadFile(bucketName, key) {
    try {
      const command = new GetObjectCommand({
        Bucket: bucketName,
        Key: key
      })

      // 生成预签名URL用于下载
      const signedUrl = await getSignedUrl(this.client, command, { expiresIn: 3600 })

      return {
        success: true,
        downloadUrl: signedUrl
      }
    } catch (error) {
      console.error('生成下载链接失败:', error)
      return {
        success: false,
        error: error.message
      }
    }
  }

  /**
   * 读取文件内容
   */
  async readFileContent(bucketName, key) {
    try {
      const command = new GetObjectCommand({
        Bucket: bucketName,
        Key: key
      })

      const response = await this.client.send(command)

      // 读取文件内容
      const content = await response.Body.transformToString()

      return {
        success: true,
        content: content,
        contentType: response.ContentType,
        lastModified: response.LastModified
      }
    } catch (error) {
      console.error('读取文件内容失败:', error)
      return {
        success: false,
        error: error.message
      }
    }
  }

  /**
   * 删除对象
   */
  async deleteObject(bucketName, key) {
    try {
      const command = new DeleteObjectCommand({
        Bucket: bucketName,
        Key: key
      })
      
      await this.client.send(command)
      
      return {
        success: true,
        message: '删除成功'
      }
    } catch (error) {
      console.error('删除对象失败:', error)
      return {
        success: false,
        error: error.message
      }
    }
  }

  /**
   * 格式化文件大小
   */
  static formatFileSize(bytes) {
    if (bytes === 0) return '0 B'
    const k = 1024
    const sizes = ['B', 'KB', 'MB', 'GB', 'TB']
    const i = Math.floor(Math.log(bytes) / Math.log(k))
    return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
  }
}