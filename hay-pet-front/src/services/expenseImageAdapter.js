/**
 * 花费记录图片适配器
 * 提供统一的图片访问接口，支持多种存储类型
 * 确保向后兼容性和渐进式迁移
 */

import { BinfenCloudS3Storage } from '@/services/storage/BinfenCloudS3Storage.js'
import { globalSettings } from '@/utils/settings.js'

export class ExpenseImageAdapter {
  /**
   * 获取花费记录的所有图片
   * @param {Object} expenseRecord 花费记录对象
   * @returns {Array} 图片数组
   */
  static getImages(expenseRecord) {
    const images = [];
    
    // 获取主图片
    const mainImage = this.getMainImage(expenseRecord);
    if (mainImage) {
      images.push({ 
        ...mainImage, 
        type: 'main',
        id: `${expenseRecord.id}_main`,
        alt: `花费记录主图片 - ${expenseRecord.description || '无描述'}`
      });
    }
    
    // 获取额外图片
    const additionalImages = this.getAdditionalImages(expenseRecord);
    images.push(...additionalImages.map((img, index) => ({ 
      ...img, 
      type: 'additional', 
      index,
      id: `${expenseRecord.id}_additional_${index}`,
      alt: `花费记录额外图片 ${index + 1} - ${expenseRecord.description || '无描述'}`
    })));
    
    return images;
  }
  
  /**
   * 获取主图片信息
   * @param {Object} record 花费记录
   * @returns {Object|null} 主图片信息
   */
  static getMainImage(record) {
    // 优先使用S3存储的图片
    if (record.storage_type === 'binfen_s3' && record.s3_image_path) {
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
      return {
        url: record.image_url,
        path: record.image_path || record.image_url,
        storage: 'supabase',
        migrated: false
      };
    }

    return null;
  }
  
  /**
   * 获取额外图片信息
   * @param {Object} record 花费记录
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
   * @param {Object} record 花费记录
   * @returns {boolean} 是否有图片
   */
  static hasImages(record) {
    return this.hasMainImage(record) || this.hasAdditionalImages(record);
  }
  
  /**
   * 检查是否有主图片
   * @param {Object} record 花费记录
   * @returns {boolean} 是否有主图片
   */
  static hasMainImage(record) {
    return !!(
      (record.storage_type === 'binfen_s3' && record.s3_image_path) ||
      record.image_url
    );
  }
  
  /**
   * 检查是否有额外图片
   * @param {Object} record 花费记录
   * @returns {boolean} 是否有额外图片
   */
  static hasAdditionalImages(record) {
    return !!(
      (record.storage_type === 'binfen_s3' && record.s3_additional_images) ||
      record.additional_images
    );
  }
  
  /**
   * 获取图片总数
   * @param {Object} record 花费记录
   * @returns {number} 图片总数
   */
  static getImageCount(record) {
    let count = 0;
    
    // 主图片
    if (this.hasMainImage(record)) {
      count++;
    }
    
    // 额外图片
    if (record.storage_type === 'binfen_s3' && record.s3_additional_images) {
      try {
        const s3Images = JSON.parse(record.s3_additional_images);
        count += s3Images.length;
      } catch (e) {
        console.warn('解析S3额外图片数量失败:', e);
      }
    } else if (record.additional_images) {
      try {
        const additionalImages = JSON.parse(record.additional_images);
        count += additionalImages.length;
      } catch (e) {
        console.warn('解析额外图片数量失败:', e);
      }
    }
    
    return count;
  }
  
  /**
   * 获取存储类型标签
   * @param {string} storageType 存储类型
   * @returns {string} 存储类型标签
   */
  static getStorageLabel(storageType) {
    const labels = {
      'binfen_s3': '缤纷云S3',
      'supabase': 'Supabase',
      'hybrid': '混合存储'
    };
    return labels[storageType] || '未知存储';
  }
  
  /**
   * 获取迁移状态信息
   * @param {Object} record 花费记录
   * @returns {Object} 迁移状态信息
   */
  static getMigrationStatus(record) {
    const status = {
      isMigrated: record.storage_type === 'binfen_s3',
      migrationStatus: record.migration_status || 'pending',
      migratedAt: record.migrated_at,
      migrationBatch: record.migration_batch,
      hasS3Images: !!(record.s3_image_path || record.s3_additional_images),
      hasOriginalImages: !!(record.image_url || record.additional_images)
    };
    
    // 计算迁移完整性
    const originalImageCount = this.getOriginalImageCount(record);
    const s3ImageCount = this.getS3ImageCount(record);
    
    status.migrationComplete = status.isMigrated && (s3ImageCount >= originalImageCount);
    status.migrationPartial = status.isMigrated && (s3ImageCount > 0 && s3ImageCount < originalImageCount);
    
    return status;
  }
  
  /**
   * 获取原始图片数量
   * @param {Object} record 花费记录
   * @returns {number} 原始图片数量
   */
  static getOriginalImageCount(record) {
    let count = 0;
    
    if (record.image_url) count++;
    
    if (record.additional_images) {
      try {
        const additionalImages = JSON.parse(record.additional_images);
        count += additionalImages.length;
      } catch (e) {
        console.warn('解析原始额外图片数量失败:', e);
      }
    }
    
    return count;
  }
  
  /**
   * 获取S3图片数量
   * @param {Object} record 花费记录
   * @returns {number} S3图片数量
   */
  static getS3ImageCount(record) {
    let count = 0;
    
    if (record.s3_image_path) count++;
    
    if (record.s3_additional_images) {
      try {
        const s3Images = JSON.parse(record.s3_additional_images);
        count += s3Images.length;
      } catch (e) {
        console.warn('解析S3额外图片数量失败:', e);
      }
    }
    
    return count;
  }
  
  /**
   * 生成图片预览数据（用于图片预览组件）
   * @param {Object} record 花费记录
   * @returns {Array} 预览数据数组
   */
  static getPreviewData(record) {
    const images = this.getImages(record);
    
    return images.map((image, index) => ({
      src: image.url,
      alt: image.alt,
      title: `${image.type === 'main' ? '主图片' : `额外图片 ${image.index + 1}`} - ${this.getStorageLabel(image.storage)}`,
      intro: `花费记录图片 ${index + 1}`,
      storage: image.storage,
      migrated: image.migrated
    }));
  }
  

  
  /**
   * 获取图片元数据（如果可用）
   * @param {Object} image 图片对象
   * @returns {Object} 图片元数据
   */
  static getImageMetadata(image) {
    return {
      storage: image.storage,
      migrated: image.migrated,
      type: image.type,
      index: image.index,
      url: image.url,
      path: image.path
    };
  }
  
  /**
   * 格式化图片大小显示
   * @param {number} bytes 字节数
   * @returns {string} 格式化的大小字符串
   */
  static formatFileSize(bytes) {
    if (!bytes) return '未知大小';

    const units = ['B', 'KB', 'MB', 'GB'];
    let size = bytes;
    let unitIndex = 0;

    while (size >= 1024 && unitIndex < units.length - 1) {
      size /= 1024;
      unitIndex++;
    }

    return `${size.toFixed(1)} ${units[unitIndex]}`;
  }

  /**
   * 生成缤纷云S3的访问URL
   * @param {string} s3Path S3路径
   * @returns {string} 访问URL或错误占位符
   */
  static generateS3Url(s3Path) {
    if (!s3Path) return '';

    try {
      const config = globalSettings?.storage?.binfenS3;

      if (!config?.endpoint || !config?.bucket) {
        // 返回一个表示配置缺失的占位符图片
        return `data:image/svg+xml;base64,PHN2ZyB3aWR0aD0iMjAwIiBoZWlnaHQ9IjEwMCIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj48cmVjdCB3aWR0aD0iMjAwIiBoZWlnaHQ9IjEwMCIgZmlsbD0iI2ZmZjJlOCIgc3Ryb2tlPSIjZmZiZjAwIiBzdHJva2Utd2lkdGg9IjIiLz48dGV4dCB4PSIxMDAiIHk9IjMwIiBmb250LWZhbWlseT0iQXJpYWwiIGZvbnQtc2l6ZT0iMTIiIGZpbGw9IiNmZjk5MDAiIHRleHQtYW5jaG9yPSJtaWRkbGUiPuS4jeWumuWbvueJhzwvdGV4dD48dGV4dCB4PSIxMDAiIHk9IjUwIiBmb250LWZhbWlseT0iQXJpYWwiIGZvbnQtc2l6ZT0iMTAiIGZpbGw9IiNmZjk5MDAiIHRleHQtYW5jaG9yPSJtaWRkbGUiPuivt+WcqOiuvue9ruS4remFjee9rlMz5a2Y5YKoPC90ZXh0Pjx0ZXh0IHg9IjEwMCIgeT0iNzAiIGZvbnQtZmFtaWx5PSJBcmlhbCIgZm9udC1zaXplPSI4IiBmaWxsPSIjZmY5OTAwIiB0ZXh0LWFuY2hvcj0ibWlkZGxlIj7lm77niYfot6/lvoQ6ICR7czNQYXRofTwvdGV4dD48L3N2Zz4=`.replace('${s3Path}', encodeURIComponent(s3Path));
      }

      // 生成公共访问URL
      // 格式: https://endpoint/bucket/path
      let endpoint = config.endpoint.replace(/\/$/, ''); // 移除末尾斜杠

      // 确保endpoint有协议前缀
      if (!endpoint.startsWith('http://') && !endpoint.startsWith('https://')) {
        endpoint = 'https://' + endpoint;
      }

      const bucket = config.bucket;
      const cleanPath = s3Path.startsWith('/') ? s3Path.substring(1) : s3Path;

      // URL编码路径中的特殊字符（如中文）
      const encodedPath = cleanPath.split('/').map(segment => encodeURIComponent(segment)).join('/');

      const finalUrl = `${endpoint}/${bucket}/${encodedPath}`;
      return finalUrl;
    } catch (error) {
      // 返回错误占位符
      return `data:image/svg+xml;base64,PHN2ZyB3aWR0aD0iMjAwIiBoZWlnaHQ9IjEwMCIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj48cmVjdCB3aWR0aD0iMjAwIiBoZWlnaHQ9IjEwMCIgZmlsbD0iI2ZmZWJlZSIgc3Ryb2tlPSIjZmY0NzU3IiBzdHJva2Utd2lkdGg9IjIiLz48dGV4dCB4PSIxMDAiIHk9IjMwIiBmb250LWZhbWlseT0iQXJpYWwiIGZvbnQtc2l6ZT0iMTIiIGZpbGw9IiNmZjQ3NTciIHRleHQtYW5jaG9yPSJtaWRkbGUiPuWbvueJh+WKoOi9veWksei0pTwvdGV4dD48dGV4dCB4PSIxMDAiIHk9IjUwIiBmb250LWZhbWlseT0iQXJpYWwiIGZvbnQtc2l6ZT0iMTAiIGZpbGw9IiNmZjQ3NTciIHRleHQtYW5jaG9yPSJtaWRkbGUiPuivt+ajgOafpeS4juiBlOezu+euoeeQhuWRmDwvdGV4dD48L3N2Zz4=`;
    }
  }

  /**
   * 验证图片URL是否可访问（改进版本）
   * @param {string} url 图片URL
   * @returns {Promise<boolean>} URL是否可访问
   */
  static async validateImageUrl(url) {
    try {
      // 创建超时控制器
      const controller = new AbortController();
      const timeoutId = setTimeout(() => controller.abort(), 5000); // 5秒超时

      const response = await fetch(url, {
        method: 'HEAD',
        mode: 'cors',
        cache: 'no-cache',
        signal: controller.signal
      });

      clearTimeout(timeoutId);
      return response.ok;
    } catch (error) {
      console.warn('图片URL验证失败:', url, error);
      return false;
    }
  }

  /**
   * 获取图片的多种可能URL（用于降级处理）
   * @param {string} s3Path S3路径
   * @returns {Array<string>} 可能的URL数组
   */
  static getPossibleUrls(s3Path) {
    const urls = [];

    if (!s3Path) return urls;

    const config = globalSettings?.storage?.binfenS3;
    if (!config?.endpoint || !config?.bucket) {
      return [s3Path];
    }

    // 1. 标准公共URL
    const standardUrl = this.generateS3Url(s3Path);
    if (standardUrl !== s3Path) {
      urls.push(standardUrl);
    }

    // 2. 不同的endpoint格式尝试
    const endpoints = [
      config.endpoint,
      config.endpoint.replace(/^https?:\/\//, 'https://'),
      config.endpoint.replace(/^https?:\/\//, 'http://')
    ];

    endpoints.forEach(endpoint => {
      const cleanEndpoint = endpoint.replace(/\/$/, '');
      const cleanPath = s3Path.startsWith('/') ? s3Path.substring(1) : s3Path;
      const url = `${cleanEndpoint}/${config.bucket}/${cleanPath}`;
      if (!urls.includes(url)) {
        urls.push(url);
      }
    });

    return urls;
  }
}
