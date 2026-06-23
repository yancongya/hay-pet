/**
 * 花费记录图片存储迁移服务
 * 基于AI分析报告迁移的成功经验实现
 */

import { supabase } from '@/utils/supabase';
import { globalSettings } from '@/utils/settings';
import { BinfenS3Storage } from '@/services/storage/BinfenS3Storage';
import { MigrationStorageFacade, tryWithRetry, shouldRetryError } from './migration/MigrationStorageFacade.js';
import { isBinfenConfigured } from './migration/ConfigReader.js';

export class ExpenseImageMigrationService {
  constructor() {
    this.binfenStorage = null;
    this.migrationFacade = null;  // 新增：统一存储门面
    this.currentBatch = null;
    this.isPaused = false;
    this.migrationStats = {
      total: 0,
      processed: 0,
      success: 0,
      failed: 0,
      skipped: 0,
      startTime: null,
      endTime: null
    };
  }

  /**
   * 初始化缤纷云S3存储
   * @returns {boolean} 初始化是否成功
   */
  initBinfenStorage() {
    try {
      // 检查配置完整性（使用统一配置读取器）
      if (!isBinfenConfigured()) {
        console.warn('缤纷云S3配置不完整，无法初始化存储服务');
        return false;
      }

      // 创建统一存储门面
      this.migrationFacade = new MigrationStorageFacade();

      // 保持向后兼容：仍然创建原有的 binfenStorage
      const config = globalSettings.storage?.binfenS3;
      this.binfenStorage = new BinfenS3Storage(config);

      console.log('✅ 存储服务初始化成功（使用统一接口）');
      return true;
    } catch (error) {
      console.error('❌ 存储服务初始化失败:', error);
      return false;
    }
  }

  /**
   * 生成S3存储路径
   * @param {Object} expenseRecord 花费记录
   * @param {string} imageType 图片类型 ('main' | 'additional')
   * @param {number} imageIndex 图片索引（额外图片使用）
   * @returns {string} S3存储路径
   */
  generateS3Path(expenseRecord, imageType, imageIndex = 0) {
    const userEmail = globalSettings.user?.email || 'unknown';
    const petName = expenseRecord.pet_name || 'unknown';
    const recordDate = new Date(expenseRecord.date || expenseRecord.created_at);
    const timestamp = recordDate.getTime();
    
    // 生成安全的文件名
    const suffix = imageType === 'main' ? 'main' : `additional_${imageIndex}`;
    const fileName = `expense_${expenseRecord.id}_${suffix}_${timestamp}.jpg`;
    
    // 构建完整路径：用户邮箱/宠物名称/expenses/文件名
    return `${userEmail}/${petName}/expenses/${fileName}`;
  }

  /**
   * 迁移单个图片
   * @param {Object} expenseRecord 花费记录
   * @param {string} imageUrl 图片URL
   * @param {string} imagePath 图片路径
   * @param {string} imageType 图片类型
   * @param {number} imageIndex 图片索引
   * @returns {Promise<Object>} 迁移结果
   */
  async migrateImage(expenseRecord, imageUrl, imagePath, imageType, imageIndex = 0) {
    const logData = {
      expense_record_id: expenseRecord.id,
      migration_batch: this.currentBatch,
      image_type: imageType,
      image_index: imageIndex,
      original_url: imageUrl,
      original_path: imagePath,
      migration_status: 'processing'
    };

    let logRecord = null;

    try {
      // 记录开始迁移
      const { data, error: logError } = await supabase
        .from('expense_image_migration_logs')
        .insert([logData])
        .select()
        .single();

      if (logError) throw logError;
      logRecord = data;

      console.log(`📤 开始迁移图片 [${imageType}${imageIndex > 0 ? `_${imageIndex}` : ''}]: ${imageUrl}`);

      // 下载原图片
      const response = await fetch(imageUrl);
      if (!response.ok) {
        throw new Error(`下载图片失败: HTTP ${response.status}`);
      }

      const imageBlob = await response.blob();
      const fileSize = imageBlob.size;

      // 检查文件大小限制
      const maxSize = 50 * 1024 * 1024; // 50MB
      if (fileSize > maxSize) {
        throw new Error(`文件过大: ${(fileSize / 1024 / 1024).toFixed(2)}MB，超过限制 ${maxSize / 1024 / 1024}MB`);
      }

      // 生成S3路径并上传
      const s3Path = this.generateS3Path(expenseRecord, imageType, imageIndex);
      console.log(`📁 上传到S3路径: ${s3Path}`);

      // 使用统一存储门面进行上传（带重试机制）
      const uploadResult = await tryWithRetry(
        () => this.migrationFacade.upload(imageBlob, s3Path),
        {
          retries: 2, // 最多重试2次
          baseDelay: 1000,
          retryOn: shouldRetryError
        }
      );

      if (!uploadResult.success) {
        throw new Error(`[${uploadResult.errorCode}] ${uploadResult.message}`);
      }

      // 更新迁移日志为成功
      await supabase
        .from('expense_image_migration_logs')
        .update({
          s3_path: s3Path,
          s3_url: uploadResult.data.key, // 使用统一返回结构
          file_size: fileSize,
          migration_status: 'completed',
          completed_at: new Date().toISOString()
        })
        .eq('id', logRecord.id);

      console.log(`✅ 图片迁移成功 [${imageType}]: ${s3Path} (策略: ${uploadResult.meta?.strategy || 'unknown'})`);

      return {
        success: true,
        s3Path: s3Path,
        s3Url: uploadResult.data.key,
        originalSize: fileSize
      };

    } catch (error) {
      console.error(`❌ 图片迁移失败 [${imageType}]:`, error);

      // 更新失败日志
      if (logRecord?.id) {
        await supabase
          .from('expense_image_migration_logs')
          .update({
            migration_status: 'failed',
            error_message: error.message,
            completed_at: new Date().toISOString()
          })
          .eq('id', logRecord.id);
      }

      return {
        success: false,
        error: error.message
      };
    }
  }

  /**
   * 迁移单条花费记录的所有图片
   * @param {Object} expenseRecord 花费记录
   * @returns {Promise<Object>} 迁移结果
   */
  async migrateExpenseRecordImages(expenseRecord) {
    console.log(`🔄 开始迁移花费记录 ${expenseRecord.id} 的图片...`);

    // 更新记录状态为迁移中
    await supabase
      .from('expense_records')
      .update({
        migration_status: 'processing',
        migration_batch: this.currentBatch
      })
      .eq('id', expenseRecord.id);

    const results = {
      recordId: expenseRecord.id,
      mainImage: null,
      additionalImages: [],
      success: false,
      error: null
    };

    try {
      const s3Paths = [];

      // 迁移主图片
      if (expenseRecord.image_url) {
        const mainResult = await this.migrateImage(
          expenseRecord,
          expenseRecord.image_url,
          expenseRecord.image_path,
          'main'
        );

        results.mainImage = mainResult;
        if (mainResult.success) {
          s3Paths.push(mainResult.s3Path);
        }
      }

      // 迁移额外图片
      if (expenseRecord.additional_images) {
        try {
          const additionalUrls = JSON.parse(expenseRecord.additional_images);
          const additionalPaths = expenseRecord.additional_image_paths 
            ? JSON.parse(expenseRecord.additional_image_paths) 
            : [];

          for (let i = 0; i < additionalUrls.length; i++) {
            const url = additionalUrls[i];
            const path = additionalPaths[i] || '';

            const additionalResult = await this.migrateImage(
              expenseRecord,
              url,
              path,
              'additional',
              i
            );

            results.additionalImages.push(additionalResult);
            if (additionalResult.success) {
              s3Paths.push(additionalResult.s3Path);
            }
          }
        } catch (parseError) {
          console.warn('解析额外图片数据失败:', parseError);
        }
      }

      // 检查是否有成功迁移的图片
      const hasSuccessfulMigration = 
        (results.mainImage?.success) || 
        results.additionalImages.some(img => img.success);

      if (hasSuccessfulMigration) {
        // 更新记录的S3路径信息
        const updateData = {
          storage_type: 'binfen_s3',
          migration_status: 'completed',
          migrated_at: new Date().toISOString()
        };

        // 设置主图片S3路径
        if (results.mainImage?.success) {
          updateData.s3_image_path = results.mainImage.s3Path;
        }

        // 设置额外图片S3路径
        const successfulAdditionalPaths = results.additionalImages
          .filter(img => img.success)
          .map(img => img.s3Path);

        if (successfulAdditionalPaths.length > 0) {
          updateData.s3_additional_images = JSON.stringify(successfulAdditionalPaths);
        }

        await supabase
          .from('expense_records')
          .update(updateData)
          .eq('id', expenseRecord.id);

        results.success = true;
        console.log(`✅ 花费记录 ${expenseRecord.id} 迁移完成`);
      } else {
        // 所有图片迁移都失败
        await supabase
          .from('expense_records')
          .update({
            migration_status: 'failed'
          })
          .eq('id', expenseRecord.id);

        results.error = '所有图片迁移都失败';
        console.error(`❌ 花费记录 ${expenseRecord.id} 迁移失败: ${results.error}`);
      }

    } catch (error) {
      // 更新记录状态为失败
      await supabase
        .from('expense_records')
        .update({
          migration_status: 'failed'
        })
        .eq('id', expenseRecord.id);

      results.error = error.message;
      console.error(`❌ 花费记录 ${expenseRecord.id} 迁移异常:`, error);
    }

    return results;
  }

  /**
   * 批量迁移花费记录图片
   * @param {number} batchSize 批次大小
   * @param {number} maxRetries 最大重试次数
   * @returns {Promise<Object>} 迁移统计结果
   */
  async batchMigrateExpenseImages(batchSize = 10, maxRetries = 3) {
    if (!this.initBinfenStorage()) {
      throw new Error('缤纷云S3存储初始化失败，请检查配置');
    }

    this.currentBatch = `batch_${Date.now()}`;
    this.migrationStats = {
      total: 0,
      processed: 0,
      success: 0,
      failed: 0,
      skipped: 0,
      startTime: new Date(),
      endTime: null
    };

    console.log(`🚀 开始批量迁移花费记录图片，批次ID: ${this.currentBatch}`);

    try {
      // 获取待迁移的记录
      const { data: records, error } = await supabase
        .from('expense_records')
        .select('*')
        .or('storage_type.eq.supabase,storage_type.is.null')
        .or('image_url.not.is.null,additional_images.not.is.null')
        .in('migration_status', ['pending', 'failed'])
        .order('created_at', { ascending: true })
        .limit(batchSize);

      if (error) throw error;

      this.migrationStats.total = records.length;
      console.log(`📊 找到 ${records.length} 条待迁移记录`);

      if (records.length === 0) {
        console.log('✅ 没有需要迁移的记录');
        return this.migrationStats;
      }

      // 逐条处理记录
      for (const record of records) {
        if (this.isPaused) {
          console.log('⏸️ 迁移已暂停');
          break;
        }

        try {
          const result = await this.migrateExpenseRecordImages(record);
          
          if (result.success) {
            this.migrationStats.success++;
          } else {
            this.migrationStats.failed++;
          }

          this.migrationStats.processed++;

          // 添加延迟避免过于频繁的请求
          await new Promise(resolve => setTimeout(resolve, 100));

        } catch (error) {
          console.error(`处理记录 ${record.id} 时发生异常:`, error);
          this.migrationStats.failed++;
          this.migrationStats.processed++;
        }
      }

      this.migrationStats.endTime = new Date();
      const duration = this.migrationStats.endTime - this.migrationStats.startTime;

      console.log(`🎉 批量迁移完成！统计信息:
        - 总记录数: ${this.migrationStats.total}
        - 处理完成: ${this.migrationStats.processed}
        - 迁移成功: ${this.migrationStats.success}
        - 迁移失败: ${this.migrationStats.failed}
        - 跳过记录: ${this.migrationStats.skipped}
        - 耗时: ${(duration / 1000).toFixed(2)}秒
        - 成功率: ${(this.migrationStats.success / this.migrationStats.processed * 100).toFixed(2)}%
      `);

      return this.migrationStats;

    } catch (error) {
      console.error('❌ 批量迁移过程中发生错误:', error);
      this.migrationStats.endTime = new Date();
      throw error;
    }
  }

  /**
   * 暂停迁移
   */
  pause() {
    this.isPaused = true;
    console.log('⏸️ 迁移已暂停');
  }

  /**
   * 恢复迁移
   */
  resume() {
    this.isPaused = false;
    console.log('▶️ 迁移已恢复');
  }

  /**
   * 获取迁移统计信息
   * @returns {Promise<Object>} 统计信息
   */
  async getMigrationStats() {
    try {
      const { data: totalRecords, count: totalCount } = await supabase
        .from('expense_records')
        .select('id', { count: 'exact' })
        .or('image_url.not.is.null,additional_images.not.is.null');

      const { data: completedRecords, count: completedCount } = await supabase
        .from('expense_records')
        .select('id', { count: 'exact' })
        .eq('migration_status', 'completed');

      const { data: failedRecords, count: failedCount } = await supabase
        .from('expense_records')
        .select('id', { count: 'exact' })
        .eq('migration_status', 'failed');

      const total = totalCount || 0;
      const completed = completedCount || 0;
      const failed = failedCount || 0;
      const pending = total - completed - failed;

      return {
        total,
        completed,
        failed,
        pending,
        progress: total > 0 ? ((completed / total) * 100).toFixed(2) : '0.00'
      };
    } catch (error) {
      console.error('获取迁移统计信息失败:', error);
      return {
        total: 0,
        completed: 0,
        failed: 0,
        pending: 0,
        progress: '0.00'
      };
    }
  }
}
