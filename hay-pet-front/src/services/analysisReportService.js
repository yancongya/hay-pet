import { supabase } from '@/utils/supabase';

/**
 * AI分析报告服务
 * 处理分析报告的CRUD操作
 */
export class AnalysisReportService {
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
      const { data, error } = await supabase
        .from('ai_analysis_reports')
        .insert([
          {
            pet_id: reportData.petId,
            pet_name: reportData.petName,
            analysis_content: reportData.analysisContent,
            analysis_metadata: reportData.metadata,
            report_date: new Date().toISOString()
          }
        ])
        .select()
        .single();

      if (error) throw error;

      return {
        success: true,
        data: data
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
      const { error } = await supabase
        .from('ai_analysis_reports')
        .delete()
        .eq('id', reportId);

      if (error) throw error;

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
