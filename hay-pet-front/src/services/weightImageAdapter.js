/**
 * 通用记录图片适配器
 * 统一处理各种记录的图片数据，支持多种存储类型
 */

import { globalSettings } from '@/utils/settings.js';

export class RecordImageAdapter {
  /**
   * 获取记录的所有图片
   * @param {Object} record 记录对象（体重记录、花费记录等）
   * @param {string} recordType 记录类型 ('weight', 'expense', etc.)
   * @returns {Array} 图片数组
   */
  static getImages(record, recordType = 'weight') {
    const images = [];

    // 获取主图片
    const mainImage = this.getMainImage(record);
    if (mainImage) {
      const description = this.getRecordDescription(record, recordType);
      images.push({
        ...mainImage,
        type: 'main',
        id: `${record.id}_main`,
        alt: `${recordType === 'weight' ? '体重' : '花费'}记录主图片 - ${description}`
      });
    }

    // 获取额外图片
    const additionalImages = this.getAdditionalImages(record);
    images.push(...additionalImages.map((img, index) => ({
      ...img,
      type: 'additional',
      index,
      id: `${record.id}_additional_${index}`,
      alt: `${recordType === 'weight' ? '体重' : '花费'}记录额外图片 ${index + 1} - ${this.getRecordDescription(record, recordType)}`
    })));

    return images;
  }

  /**
   * 获取记录描述
   * @param {Object} record 记录对象
   * @param {string} recordType 记录类型
   * @returns {string} 记录描述
   */
  static getRecordDescription(record, recordType) {
    if (recordType === 'weight') {
      return record.notes || '无备注';
    } else if (recordType === 'expense') {
      return record.description || '无描述';
    }
    return '无描述';
  }
  
  /**
   * 获取主图片信息
   * @param {Object} record 记录对象
   * @returns {Object|null} 主图片信息
   */
  static getMainImage(record) {
    console.log('RecordImageAdapter - getMainImage:', {
      recordId: record.id,
      storage_type: record.storage_type,
      s3_image_path: record.s3_image_path,
      image_url: record.image_url
    });

    // 优先使用S3存储的图片
    if (record.storage_type === 'binfen_s3' && record.s3_image_path) {
      console.log('RecordImageAdapter - 使用S3主图片路径:', record.s3_image_path);
      return {
        url: record.s3_image_path, // 先返回路径，组件中会异步获取真实URL
        path: record.s3_image_path,
        storage: 'binfen_s3',
        migrated: true,
        needsUrlGeneration: true // 标记需要URL生成
      };
    }

    // 降级到原始存储
    if (record.image_url) {
      console.log('RecordImageAdapter - 使用Supabase主图片:', record.image_url);
      return {
        url: record.image_url,
        path: record.image_path || record.image_url,
        storage: 'supabase',
        migrated: false
      };
    }

    console.log('RecordImageAdapter - 没有找到主图片');
    return null;
  }
  
  /**
   * 获取额外图片信息
   * @param {Object} record 体重记录
   * @returns {Array} 额外图片数组
   */
  static getAdditionalImages(record) {
    const images = [];
    
    // 优先使用S3存储的额外图片
    if (record.storage_type === 'binfen_s3' && record.s3_additional_images) {
      try {
        const s3Images = JSON.parse(record.s3_additional_images);
        images.push(...s3Images.map(path => ({
          url: path, // 先返回路径，组件中会异步获取真实URL
          path: path,
          storage: 'binfen_s3',
          migrated: true,
          needsUrlGeneration: true // 标记需要URL生成
        })));
      } catch (e) {
        console.warn('解析S3额外图片数据失败:', e);
      }
    }
    
    // 如果没有S3图片或需要补充，使用原始存储的图片
    if (record.additional_images && (!record.s3_additional_images || record.storage_type !== 'binfen_s3')) {
      try {
        const supabaseImages = JSON.parse(record.additional_images);
        const supabasePaths = record.additional_image_paths 
          ? JSON.parse(record.additional_image_paths) 
          : [];
          
        images.push(...supabaseImages.map((url, index) => ({
          url: url,
          path: supabasePaths[index] || url,
          storage: 'supabase',
          migrated: false
        })));
      } catch (e) {
        console.warn('解析Supabase额外图片数据失败:', e);
      }
    }
    
    return images;
  }
  
  /**
   * 检查记录是否有图片
   * @param {Object} record 体重记录
   * @returns {boolean} 是否有图片
   */
  static hasImages(record) {
    return this.hasMainImage(record) || this.hasAdditionalImages(record);
  }
  
  /**
   * 检查是否有主图片
   * @param {Object} record 体重记录
   * @returns {boolean} 是否有主图片
   */
  static hasMainImage(record) {
    return !!(record.s3_image_path || record.image_url);
  }
  
  /**
   * 检查是否有额外图片
   * @param {Object} record 体重记录
   * @returns {boolean} 是否有额外图片
   */
  static hasAdditionalImages(record) {
    return !!(record.s3_additional_images || record.additional_images);
  }
  
  /**
   * 生成S3图片的公共URL（降级方案）
   * @param {string} s3Path S3路径
   * @returns {string} 公共URL
   */
  static generateS3Url(s3Path) {
    const config = globalSettings?.storage?.binfenS3;
    if (!config || !config.endpoint || !config.bucket) {
      console.warn('缺少S3配置信息，无法生成URL');
      return s3Path;
    }
    
    // 构建公共URL
    const cleanEndpoint = config.endpoint.replace(/\/$/, '');
    const cleanPath = s3Path.replace(/^\//, '');
    const publicUrl = `${cleanEndpoint}/${config.bucket}/${cleanPath}`;
    
    console.log('生成S3公共URL:', publicUrl);
    return publicUrl;
  }
  
  /**
   * 获取图片总数
   * @param {Object} record 体重记录
   * @returns {number} 图片总数
   */
  static getImageCount(record) {
    return this.getImages(record).length;
  }
  
  /**
   * 获取图片摘要信息
   * @param {Object} record 体重记录
   * @returns {Object} 图片摘要
   */
  static getImageSummary(record) {
    const images = this.getImages(record);
    const s3Count = images.filter(img => img.storage === 'binfen_s3').length;
    const supabaseCount = images.filter(img => img.storage === 'supabase').length;
    
    return {
      total: images.length,
      s3: s3Count,
      supabase: supabaseCount,
      hasImages: images.length > 0
    };
  }
}
