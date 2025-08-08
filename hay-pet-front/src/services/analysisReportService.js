import { supabase } from '@/utils/supabase';
import { BinfenCloudS3Storage } from '@/services/storage/BinfenCloudS3Storage.js';
import { getSettings } from '@/utils/settings.js';

/**
 * AI分析报告服务
 * 处理分析报告的CRUD操作，支持缤纷云S3存储
 */
export class AnalysisReportService {
  static binfenStorage = null;

  /**
   * 初始化缤纷云S3存储服务
   */
  static initBinfenStorage() {
    try {
      const settings = getSettings();
      const binfenS3Config = settings.storage?.binfenS3;

      if (!binfenS3Config || !binfenS3Config.accessKeyId || !binfenS3Config.secretAccessKey || !binfenS3Config.endpoint || !binfenS3Config.bucket) {
        console.warn('缤纷云S3配置不完整，将使用数据库存储');
        return false;
      }

      this.binfenStorage = new BinfenCloudS3Storage(binfenS3Config);
      console.log('缤纷云S3存储服务初始化成功');
      return true;
    } catch (error) {
      console.error('缤纷云S3存储服务初始化失败:', error);
      return false;
    }
  }

  /**
   * 生成文档文件名
   */
  static generateFileName(reportData) {
    const timestamp = new Date().toISOString();
    const petName = reportData.petName || 'unknown';
    const reportId = Date.now();
    return `report_${timestamp}_${petName}_${reportId}.md`;
  }

  /**
   * 生成缤纷云S3存储路径
   */
  static async generateS3Path(reportData, fileName) {
    const { data: { user } } = await supabase.auth.getUser();
    const userEmail = user?.email || 'unknown@example.com';
    const petName = reportData.petName || 'unknown';

    // 使用正确的路径格式：用户邮箱/宠物名称/documents/文件名
    // 对路径中的目录部分进行编码，保留原始文件名
    const pathParts = [userEmail, petName, 'documents', fileName];
    const encodedParts = pathParts.map((part, index) => {
      // 最后一个部分是文件名，保留原始文件名
      if (index === pathParts.length - 1) {
        return part;
      }
      // 其他部分是目录名，需要编码中文字符
      return encodeURIComponent(part);
    });

    return encodedParts.join('/');
  }
  /**
   * 保存AI分析报告
   * @param {Object} reportData - 报告数据
   * @param {string} reportData.petId - 宠物ID
   * @param {string} reportData.petName - 宠物名称
   * @param {string} reportData.analysisContent - 分析内容（Markdown格式）
   * @param {Object} reportData.metadata - 元数据
   * @returns {Promise<Object>} 保存结果
   */
  static async saveReport(reportData) {
    try {
      console.log('开始保存AI分析报告...');

      // 尝试初始化缤纷云S3存储
      const s3Available = this.initBinfenStorage();
      let storagePath = null;
      let storageType = 'database';

      if (s3Available && this.binfenStorage) {
        try {
          // 生成文件名和路径
          const fileName = this.generateFileName(reportData);
          const s3Path = await this.generateS3Path(reportData, fileName);

          console.log(`准备上传到缤纷云S3: ${s3Path}`);

          // 创建Markdown文件内容
          const fileContent = new Blob([reportData.analysisContent], { type: 'text/markdown' });

          // 上传到缤纷云S3
          const uploadResult = await this.binfenStorage.uploadFile(s3Path, fileContent);

          if (uploadResult.success) {
            storagePath = uploadResult.path || uploadResult.key || s3Path;
            storageType = 'binfen_s3';
            console.log(`文档已成功上传到缤纷云S3: ${storagePath}`);
          } else {
            console.warn('缤纷云S3上传失败，将使用数据库存储:', uploadResult.message);
          }
        } catch (s3Error) {
          console.warn('缤纷云S3存储失败，将使用数据库存储:', s3Error.message);
        }
      }

      // 保存到数据库
      const dbData = {
        pet_id: reportData.petId,
        pet_name: reportData.petName,
        analysis_content: storageType === 'binfen_s3' ? null : reportData.analysisContent, // 只有S3存储成功时才不在数据库中存储内容
        analysis_metadata: reportData.metadata,
        report_date: new Date().toISOString(),
        storage_path: storagePath,
        storage_type: storageType
      };

      const { data, error } = await supabase
        .from('ai_analysis_reports')
        .insert([dbData])
        .select()
        .single();

      if (error) throw error;

      console.log('AI分析报告保存成功:', {
        id: data.id,
        storageType,
        storagePath
      });

      return {
        success: true,
        data: data,
        storageType,
        storagePath
      };
    } catch (error) {
      console.error('保存分析报告失败:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * 获取分析报告列表
   * @param {Object} options - 查询选项
   * @param {string} options.petId - 宠物ID（可选）
   * @param {number} options.limit - 限制数量（默认50）
   * @param {number} options.offset - 偏移量（默认0）
   * @returns {Promise<Object>} 查询结果
   */
  static async getReports(options = {}) {
    try {
      let query = supabase
        .from('ai_analysis_reports')
        .select('*')
        .order('report_date', { ascending: false });

      // 如果指定了宠物ID，则过滤
      if (options.petId) {
        query = query.eq('pet_id', options.petId);
      }

      // 设置分页
      const limit = options.limit || 50;
      const offset = options.offset || 0;
      query = query.range(offset, offset + limit - 1);

      const { data, error } = await query;

      if (error) throw error;

      return {
        success: true,
        data: data || []
      };
    } catch (error) {
      console.error('获取分析报告失败:', error);
      return {
        success: false,
        error: error.message,
        data: []
      };
    }
  }

  /**
   * 获取单个分析报告
   * @param {string} reportId - 报告ID
   * @returns {Promise<Object>} 查询结果
   */
  static async getReport(reportId) {
    try {
      const { data, error } = await supabase
        .from('ai_analysis_reports')
        .select('*')
        .eq('id', reportId)
        .single();

      if (error) throw error;

      // 如果报告存储在缤纷云S3中，需要从S3读取内容
      if (data.storage_type === 'binfen_s3' && data.storage_path && !data.analysis_content) {
        try {
          console.log(`从缤纷云S3读取报告内容: ${data.storage_path}`);
          console.log('报告数据:', {
            id: data.id,
            storage_type: data.storage_type,
            storage_path: data.storage_path,
            has_analysis_content: !!data.analysis_content
          });

          // 初始化缤纷云S3存储
          const s3Available = this.initBinfenStorage();
          console.log('S3存储服务可用:', s3Available);

          if (s3Available && this.binfenStorage) {
            // 尝试直接使用存储的路径
            let downloadResult = await this.binfenStorage.downloadFile(data.storage_path);
            console.log('S3下载结果（原始路径）:', downloadResult);

            // 如果失败，尝试解码路径
            if (!downloadResult.success) {
              console.log('尝试解码路径...');
              const decodedPath = decodeURIComponent(data.storage_path);
              console.log('解码后的路径:', decodedPath);
              downloadResult = await this.binfenStorage.downloadFile(decodedPath);
              console.log('S3下载结果（解码路径）:', downloadResult);
            }

            if (downloadResult.success && downloadResult.content) {
              data.analysis_content = downloadResult.content;
              console.log('成功从缤纷云S3读取报告内容，内容长度:', downloadResult.content.length);
            } else {
              console.warn('从缤纷云S3读取内容失败:', downloadResult.message);
            }
          } else {
            console.warn('S3存储服务不可用');
          }
        } catch (s3Error) {
          console.warn('从缤纷云S3读取内容时出错:', s3Error.message);
        }
      }

      return {
        success: true,
        data: data
      };
    } catch (error) {
      console.error('获取分析报告失败:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * 删除分析报告
   * @param {string} reportId - 报告ID
   * @returns {Promise<Object>} 删除结果
   */
  static async deleteReport(reportId) {
    try {
      // 先获取报告信息，检查是否需要删除S3文件
      const { data: report, error: fetchError } = await supabase
        .from('ai_analysis_reports')
        .select('storage_type, storage_path')
        .eq('id', reportId)
        .single();

      if (fetchError) throw fetchError;

      // 如果报告存储在缤纷云S3中，先删除S3文件
      if (report && report.storage_type === 'binfen_s3' && report.storage_path) {
        try {
          console.log(`删除缤纷云S3文件: ${report.storage_path}`);

          const s3Available = this.initBinfenStorage();
          if (s3Available && this.binfenStorage) {
            const deleteResult = await this.binfenStorage.deleteFile(report.storage_path);

            if (deleteResult.success) {
              console.log('缤纷云S3文件删除成功');
            } else {
              console.warn('缤纷云S3文件删除失败:', deleteResult.message);
            }
          }
        } catch (s3Error) {
          console.warn('删除缤纷云S3文件时出错:', s3Error.message);
        }
      }

      // 删除数据库记录
      const { error } = await supabase
        .from('ai_analysis_reports')
        .delete()
        .eq('id', reportId);

      if (error) throw error;

      console.log('分析报告删除成功:', reportId);

      return {
        success: true
      };
    } catch (error) {
      console.error('删除分析报告失败:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * 批量删除分析报告
   * @param {Array<string>} reportIds - 报告ID数组
   * @returns {Promise<Object>} 删除结果
   */
  static async deleteReports(reportIds) {
    try {
      const { error } = await supabase
        .from('ai_analysis_reports')
        .delete()
        .in('id', reportIds);

      if (error) throw error;

      return {
        success: true
      };
    } catch (error) {
      console.error('批量删除分析报告失败:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * 清空所有分析报告
   * @param {string} petId - 宠物ID（可选，如果提供则只清空该宠物的报告）
   * @returns {Promise<Object>} 删除结果
   */
  static async clearAllReports(petId = null) {
    try {
      let query = supabase
        .from('ai_analysis_reports')
        .delete();

      if (petId) {
        query = query.eq('pet_id', petId);
      } else {
        // 删除所有记录，使用一个永远不会匹配的条件来避免意外删除
        query = query.neq('id', '00000000-0000-0000-0000-000000000000');
      }

      const { error } = await query;

      if (error) throw error;

      return {
        success: true
      };
    } catch (error) {
      console.error('清空分析报告失败:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * 获取分析报告统计信息
   * @param {string} petId - 宠物ID（可选）
   * @returns {Promise<Object>} 统计结果
   */
  static async getReportStats(petId = null) {
    try {
      let query = supabase
        .from('ai_analysis_reports')
        .select('id', { count: 'exact' });

      if (petId) {
        query = query.eq('pet_id', petId);
      }

      const { count, error } = await query;

      if (error) throw error;

      return {
        success: true,
        data: {
          totalReports: count || 0
        }
      };
    } catch (error) {
      console.error('获取分析报告统计失败:', error);
      return {
        success: false,
        error: error.message,
        data: {
          totalReports: 0
        }
      };
    }
  }

  /**
   * 更新分析报告
   * @param {string} reportId - 报告ID
   * @param {Object} updateData - 更新数据
   * @returns {Promise<Object>} 更新结果
   */
  static async updateReport(reportId, updateData) {
    try {
      const { data, error } = await supabase
        .from('ai_analysis_reports')
        .update(updateData)
        .eq('id', reportId)
        .select()
        .single();

      if (error) throw error;

      return {
        success: true,
        data: data
      };
    } catch (error) {
      console.error('更新分析报告失败:', error);
      return {
        success: false,
        error: error.message
      };
    }
  }
}

export default AnalysisReportService;
