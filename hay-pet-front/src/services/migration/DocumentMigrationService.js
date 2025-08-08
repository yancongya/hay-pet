import userFolderManager from '@/utils/userFolderManager.js'

/**
 * 文档迁移服务
 * 负责处理AI分析报告等文档的迁移功能
 */
export class DocumentMigrationService {
  constructor(supabaseClient, binfenStorage = null) {
    this.supabase = supabaseClient
    this.binfenStorage = binfenStorage
    this.migrationStatus = 'idle' // idle, running, paused, completed, failed
    this.currentProgress = 0
    this.totalDocuments = 0
    this.processedDocuments = 0
    this.failedDocuments = 0
    this.migrationLogs = []
    this.userFolderManager = userFolderManager
  }

  /**
   * 获取需要迁移的文档列表
   * @param {string} petId - 宠物ID（可选）
   * @returns {Promise<Array>} 文档列表
   */
  async getDocumentsToMigrate(petId = null) {
    try {
      let query = this.supabase
        .from('ai_analysis_reports')
        .select('*')
        .is('storage_path', null) // 只获取未迁移的文档
        .not('analysis_content', 'is', null) // 确保有内容
      
      if (petId) {
        query = query.eq('pet_id', petId)
      }
      
      const { data, error } = await query
      
      if (error) {
        throw new Error(`获取文档列表失败: ${error.message}`)
      }
      
      return data || []
    } catch (error) {
      console.error('获取待迁移文档失败:', error)
      throw error
    }
  }

  /**
   * 获取迁移统计信息
   * @param {string} petId - 宠物ID（可选）
   * @returns {Promise<Object>} 统计信息
   */
  async getMigrationStats(petId = null) {
    try {
      let query = this.supabase
        .from('ai_analysis_reports')
        .select('*', { count: 'exact' })
      
      if (petId) {
        query = query.eq('pet_id', petId)
      }
      
      const { data, count, error } = await query
      
      if (error) {
        throw new Error(`获取统计信息失败: ${error.message}`)
      }
      
      const total = count || 0
      const completed = data?.filter(d => d.migration_status === 'completed').length || 0
      const failed = data?.filter(d => d.migration_status === 'failed').length || 0
      const pending = data?.filter(d => !d.migration_status || d.migration_status === 'pending').length || 0
      const totalSize = data?.reduce((sum, d) => sum + (d.analysis_content?.length || 0), 0) || 0
      
      return {
        total,
        completed,
        failed,
        pending,
        totalSize
      }
    } catch (error) {
      console.error('获取迁移统计失败:', error)
      throw error
    }
  }

  /**
   * 生成标准化的文件名
   * @param {Object} document - 文档对象
   * @returns {string} 标准化文件名
   */
  generateFileName(document) {
    const date = document.report_date || new Date().toISOString().split('T')[0]
    const petName = this.sanitizeFileName(document.pet_name || '未知宠物')
    const timestamp = new Date(document.created_at).getTime()
    
    return `report_${date}_${petName}_${timestamp}.md`
  }

  /**
   * 生成存储路径
   * @param {Object} document - 文档对象
   * @param {string} userEmail - 用户邮箱
   * @returns {Promise<string>} 存储路径
   */
  async generateStoragePath(document, userEmail) {
    const fileName = this.generateFileName(document)
    const petName = this.sanitizeFileName(document.pet_name || '未知宠物')

    // 生成缤纷云S3存储的真实路径格式
    // 格式: documents/用户邮箱/宠物名称/文件名
    const sanitizedEmail = this.sanitizeFileName(userEmail.replace('@', '_at_'))
    const storagePath = `documents/${sanitizedEmail}/${petName}/${fileName}`

    console.log(`[DocumentMigrationService] 生成存储路径: ${storagePath}`)
    return storagePath
  }

  /**
   * 清理文件名中的非法字符
   * @param {string} fileName - 原始文件名
   * @returns {string} 清理后的文件名
   */
  sanitizeFileName(fileName) {
    return fileName
      .replace(/[<>:"/\\|?*]/g, '_') // 替换非法字符
      .replace(/\s+/g, '_') // 替换空格
      .replace(/_+/g, '_') // 合并多个下划线
      .replace(/^_|_$/g, '') // 移除首尾下划线
      .substring(0, 100) // 限制长度
  }

  /**
   * 迁移单个文档
   * @param {Object} document - 文档对象
   * @param {string} userEmail - 用户邮箱
   * @param {Function} progressCallback - 进度回调函数
   * @returns {Promise<Object>} 迁移结果
   */
  async migrateSingleDocument(document, userEmail, progressCallback = null) {
    try {
      if (!this.binfenStorage) {
        throw new Error('缤纷云存储未配置，请先在存储设置中配置缤纷云')
      }
      
      // 生成存储路径
      const storagePath = await this.generateStoragePath(document, userEmail)
      
      // 创建文件内容
      const fileContent = this.createDocumentContent(document)
      
      // 上传到缤纷云存储
      const uploadResult = await this.binfenStorage.uploadFile(storagePath, fileContent)

      if (!uploadResult.success) {
        throw new Error(`上传失败: ${uploadResult.message}`)
      }

      // 获取真实的存储路径（从上传结果中获取）
      const realStoragePath = uploadResult.path || uploadResult.key || storagePath
      console.log(`[DocumentMigrationService] 文档 ${document.id} 已成功上传到缤纷云`)
      console.log(`[DocumentMigrationService] 原始路径: ${storagePath}`)
      console.log(`[DocumentMigrationService] 真实存储路径: ${realStoragePath}`)

      // 验证上传结果
      const verificationResult = await this.verifyDocumentMigration(document, realStoragePath)

      if (progressCallback) {
        progressCallback({
          documentId: document.id,
          status: 'completed',
          storagePath: realStoragePath,
          verified: verificationResult.success
        })
      }

      return {
        success: true,
        documentId: document.id,
        storagePath: realStoragePath, // 返回真实的存储路径
        verified: verificationResult.success,
        message: '迁移成功'
      }
      
    } catch (error) {
      console.error(`迁移文档失败 ${document.id}:`, error)
      
      // 更新失败状态
      try {
        await this.supabase
          .from('ai_analysis_reports')
          .update({
            migration_status: 'failed',
            migration_error: error.message
          })
          .eq('id', document.id)
      } catch (updateError) {
        console.error('更新失败状态失败:', updateError)
      }
      
      if (progressCallback) {
        progressCallback({
          documentId: document.id,
          status: 'failed',
          error: error.message
        })
      }
      
      return {
        success: false,
        documentId: document.id,
        error: error.message,
        message: '迁移失败'
      }
    }
  }

  /**
   * 创建文档内容
   * @param {Object} document - 文档对象
   * @returns {string} 格式化的文档内容
   */
  createDocumentContent(document) {
    // 处理 analysis_metadata，可能是字符串或对象
    let metadata = {}
    if (document.analysis_metadata) {
      if (typeof document.analysis_metadata === 'string') {
        try {
          metadata = JSON.parse(document.analysis_metadata)
        } catch (error) {
          console.warn('解析 analysis_metadata JSON 失败:', error)
          metadata = {}
        }
      } else if (typeof document.analysis_metadata === 'object') {
        metadata = document.analysis_metadata
      }
    }
    
    let content = `# AI分析报告\n\n`
    content += `**宠物名称:** ${document.pet_name || '未知'}\n`
    content += `**报告日期:** ${document.report_date || '未知'}\n`
    content += `**创建时间:** ${new Date(document.created_at).toLocaleString()}\n`
    
    if (metadata.analysis_type) {
      content += `**分析类型:** ${metadata.analysis_type}\n`
    }
    
    if (metadata.confidence_score) {
      content += `**置信度:** ${metadata.confidence_score}\n`
    }
    
    content += `\n---\n\n`
    content += `## 分析内容\n\n`
    content += document.analysis_content || '无内容'
    
    if (metadata.tags && metadata.tags.length > 0) {
      content += `\n\n## 标签\n\n`
      content += metadata.tags.map(tag => `- ${tag}`).join('\n')
    }
    
    content += `\n\n---\n\n`
    content += `*此文档由Hay!Pet文档迁移工具生成于 ${new Date().toLocaleString()}*\n`
    
    return content
  }

  /**
   * 验证文档迁移结果
   * @param {Object} document - 原始文档对象
   * @param {string} storagePath - 存储路径
   * @returns {Promise<Object>} 验证结果
   */
  async verifyDocumentMigration(document, storagePath) {
    try {
      if (!this.binfenStorage) {
        throw new Error('缤纷云存储未配置，无法验证')
      }
      
      // 通过列出对象来验证文件是否存在
      const listResult = await this.binfenStorage.listDirectory(storagePath.substring(0, storagePath.lastIndexOf('/')))
      
      if (!listResult.success) {
        throw new Error(`验证失败: ${listResult.message}`)
      }
      
      // 检查文件是否存在于列表中
      const fileName = storagePath.substring(storagePath.lastIndexOf('/') + 1)
      const fileExists = listResult.objects && listResult.objects.some(obj => obj.key && obj.key.endsWith(fileName))
      
      if (!fileExists) {
        return {
          success: false,
          message: '文件未找到，验证失败'
        }
      }
      
      // 简化验证：如果文件存在就认为验证通过
      // 注意：缤纷云S3可能不支持直接下载验证内容，这里采用存在性验证
      return {
        success: true,
        fileExists: true,
        message: '验证通过（文件存在）'
      }
      
    } catch (error) {
      console.error('验证文档迁移失败:', error)
      return {
        success: false,
        error: error.message,
        message: '验证失败'
      }
    }
  }

  /**
   * 批量迁移文档
   * @param {Array} documents - 文档列表
   * @param {string} userEmail - 用户邮箱
   * @param {Function} progressCallback - 进度回调函数
   * @param {Object} options - 选项
   * @returns {Promise<Object>} 迁移结果
   */
  async migrateDocuments(documents, userEmail, progressCallback = null, options = {}) {
    const {
      batchSize = 5, // 批处理大小
      retryCount = 3, // 重试次数
      delayBetweenBatches = 1000 // 批次间延迟（毫秒）
    } = options
    
    this.migrationStatus = 'running'
    this.totalDocuments = documents.length
    this.processedDocuments = 0
    this.failedDocuments = 0
    
    const results = {
      total: documents.length,
      completed: 0,
      failed: 0,
      details: []
    }
    
    try {
      // 分批处理文档
      for (let i = 0; i < documents.length; i += batchSize) {
        const batch = documents.slice(i, i + batchSize)
        
        // 并行处理当前批次
        const batchPromises = batch.map(async (document) => {
          let lastError = null
          
          // 重试机制
          for (let retry = 0; retry <= retryCount; retry++) {
            try {
              const result = await this.migrateSingleDocument(
                document, 
                userEmail, 
                progressCallback
              )
              
              this.processedDocuments++
              
              if (result.success) {
                results.completed++
              } else {
                results.failed++
                this.failedDocuments++
              }
              
              results.details.push(result)
              
              // 更新进度
              this.currentProgress = Math.round((this.processedDocuments / this.totalDocuments) * 100)
              
              if (progressCallback) {
                progressCallback({
                  type: 'progress',
                  progress: this.currentProgress,
                  processed: this.processedDocuments,
                  total: this.totalDocuments,
                  current: document
                })
              }
              
              return result
              
            } catch (error) {
              lastError = error
              if (retry < retryCount) {
                console.warn(`文档 ${document.id} 迁移失败，重试 ${retry + 1}/${retryCount}:`, error)
                await new Promise(resolve => setTimeout(resolve, 1000 * (retry + 1)))
              }
            }
          }
          
          // 所有重试都失败
          this.processedDocuments++
          this.failedDocuments++
          results.failed++
          
          const failedResult = {
            success: false,
            documentId: document.id,
            error: lastError?.message || '未知错误',
            message: '迁移失败（重试耗尽）'
          }
          
          results.details.push(failedResult)
          
          if (progressCallback) {
            progressCallback({
              type: 'progress',
              progress: Math.round((this.processedDocuments / this.totalDocuments) * 100),
              processed: this.processedDocuments,
              total: this.totalDocuments,
              current: document,
              error: lastError
            })
          }
          
          return failedResult
        })
        
        // 等待当前批次完成
        await Promise.all(batchPromises)
        
        // 批次间延迟
        if (i + batchSize < documents.length && delayBetweenBatches > 0) {
          await new Promise(resolve => setTimeout(resolve, delayBetweenBatches))
        }
      }
      
      this.migrationStatus = results.failed === 0 ? 'completed' : 'completed_with_errors'
      
      return results
      
    } catch (error) {
      console.error('批量迁移失败:', error)
      this.migrationStatus = 'failed'
      
      return {
        ...results,
        error: error.message,
        message: '批量迁移失败'
      }
    }
  }

  /**
   * 获取当前迁移状态
   * @returns {Object} 迁移状态信息
   */
  getMigrationStatus() {
    return {
      status: this.migrationStatus,
      progress: this.currentProgress,
      total: this.totalDocuments,
      processed: this.processedDocuments,
      failed: this.failedDocuments
    }
  }

  /**
   * 重置迁移状态
   */
  resetMigrationStatus() {
    this.migrationStatus = 'idle'
    this.currentProgress = 0
    this.totalDocuments = 0
    this.processedDocuments = 0
    this.failedDocuments = 0
    this.migrationLogs = []
  }

  /**
   * 清理失败的迁移记录
   * @param {string} petId - 宠物ID（可选）
   * @returns {Promise<Object>} 清理结果
   */
  async cleanupFailedMigrations(petId = null) {
    try {
      let query = this.supabase
        .from('ai_analysis_reports')
        .update({
          migration_status: null,
          migration_error: null,
          storage_type: null,
          storage_path: null,
          migrated_at: null
        })
        .eq('migration_status', 'failed')
      
      if (petId) {
        query = query.eq('pet_id', petId)
      }
      
      const { data, error } = await query
      
      if (error) {
        throw new Error(`清理失败记录失败: ${error.message}`)
      }
      
      return {
        success: true,
        message: '清理完成',
        cleanedCount: data?.length || 0
      }
      
    } catch (error) {
      console.error('清理失败迁移记录失败:', error)
      return {
        success: false,
        error: error.message,
        message: '清理失败'
      }
    }
  }

  /**
   * 获取用户邮箱（从Supabase用户信息）
   * @returns {Promise<string>} 用户邮箱
   */
  async getUserEmail() {
    try {
      const { data: { user }, error } = await this.supabase.auth.getUser()
      
      if (error) {
        throw new Error(`获取用户信息失败: ${error.message}`)
      }
      
      return user?.email || 'unknown@example.com'
      
    } catch (error) {
      console.error('获取用户邮箱失败:', error)
      return 'unknown@example.com'
    }
  }
}

export default DocumentMigrationService