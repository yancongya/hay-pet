// API Key本地存储管理工具
import { ElMessage } from 'element-plus';

/**
 * API Key存储管理器
 */
export class ApiKeyStorage {
  constructor() {
    this.storageKey = 'hay-pet-api-keys';
    this.encryptionKey = 'hay-pet-encrypt-key-2024';
  }

  /**
   * 简单的加密函数（基于异或运算）
   * @param {string} text - 要加密的文本
   * @returns {string} 加密后的文本
   */
  encrypt(text) {
    if (!text) return '';
    
    let result = '';
    for (let i = 0; i < text.length; i++) {
      const charCode = text.charCodeAt(i) ^ this.encryptionKey.charCodeAt(i % this.encryptionKey.length);
      result += String.fromCharCode(charCode);
    }
    return btoa(result); // Base64编码
  }

  /**
   * 简单的解密函数
   * @param {string} encryptedText - 加密的文本
   * @returns {string} 解密后的文本
   */
  decrypt(encryptedText) {
    if (!encryptedText) return '';
    
    try {
      const decoded = atob(encryptedText); // Base64解码
      let result = '';
      for (let i = 0; i < decoded.length; i++) {
        const charCode = decoded.charCodeAt(i) ^ this.encryptionKey.charCodeAt(i % this.encryptionKey.length);
        result += String.fromCharCode(charCode);
      }
      return result;
    } catch (error) {
      console.error('解密失败:', error);
      return '';
    }
  }

  /**
   * 保存API Key到本地存储
   * @param {string} provider - 提供商名称
   * @param {string} apiKey - API Key
   */
  saveApiKey(provider, apiKey) {
    try {
      const existingData = this.getAllApiKeys();
      existingData[provider] = {
        key: this.encrypt(apiKey),
        timestamp: Date.now(),
        lastUsed: Date.now()
      };
      
      localStorage.setItem(this.storageKey, JSON.stringify(existingData));
      console.log(`${provider} API Key已保存到本地缓存`);
    } catch (error) {
      console.error('保存API Key失败:', error);
      throw new Error('保存API Key失败');
    }
  }

  /**
   * 获取指定提供商的API Key
   * @param {string} provider - 提供商名称
   * @returns {string} API Key
   */
  getApiKey(provider) {
    try {
      const allKeys = this.getAllApiKeys();
      const providerData = allKeys[provider];
      
      if (!providerData) {
        return '';
      }

      // 更新最后使用时间
      providerData.lastUsed = Date.now();
      localStorage.setItem(this.storageKey, JSON.stringify(allKeys));
      
      return this.decrypt(providerData.key);
    } catch (error) {
      console.error('获取API Key失败:', error);
      return '';
    }
  }

  /**
   * 获取所有API Key数据
   * @returns {Object} 所有API Key数据
   */
  getAllApiKeys() {
    try {
      const data = localStorage.getItem(this.storageKey);
      return data ? JSON.parse(data) : {};
    } catch (error) {
      console.error('获取API Key数据失败:', error);
      return {};
    }
  }

  /**
   * 删除指定提供商的API Key
   * @param {string} provider - 提供商名称
   */
  removeApiKey(provider) {
    try {
      const allKeys = this.getAllApiKeys();
      delete allKeys[provider];
      localStorage.setItem(this.storageKey, JSON.stringify(allKeys));
      console.log(`${provider} API Key已从缓存中删除`);
    } catch (error) {
      console.error('删除API Key失败:', error);
      throw new Error('删除API Key失败');
    }
  }

  /**
   * 清空所有API Key
   */
  clearAllApiKeys() {
    try {
      localStorage.removeItem(this.storageKey);
      console.log('所有API Key已清空');
    } catch (error) {
      console.error('清空API Key失败:', error);
      throw new Error('清空API Key失败');
    }
  }

  /**
   * 检查API Key是否存在
   * @param {string} provider - 提供商名称
   * @returns {boolean} 是否存在
   */
  hasApiKey(provider) {
    const allKeys = this.getAllApiKeys();
    return !!(allKeys[provider] && allKeys[provider].key);
  }

  /**
   * 获取API Key的元数据
   * @param {string} provider - 提供商名称
   * @returns {Object} 元数据
   */
  getApiKeyMetadata(provider) {
    const allKeys = this.getAllApiKeys();
    const providerData = allKeys[provider];
    
    if (!providerData) {
      return null;
    }

    return {
      hasKey: !!providerData.key,
      timestamp: providerData.timestamp,
      lastUsed: providerData.lastUsed,
      savedDate: new Date(providerData.timestamp).toLocaleString(),
      lastUsedDate: new Date(providerData.lastUsed).toLocaleString()
    };
  }

  /**
   * 获取所有提供商的状态
   * @returns {Object} 所有提供商的状态
   */
  getAllProvidersStatus() {
    const allKeys = this.getAllApiKeys();
    const status = {};
    
    const providers = ['zhipu', 'tongyi', 'volcengine', 'deepseek'];
    
    providers.forEach(provider => {
      status[provider] = this.getApiKeyMetadata(provider) || {
        hasKey: false,
        timestamp: null,
        lastUsed: null
      };
    });
    
    return status;
  }

  /**
   * 导出API Key数据（用于备份）
   * @returns {string} 导出的数据
   */
  exportApiKeys() {
    try {
      const allKeys = this.getAllApiKeys();
      const exportData = {
        version: '1.0',
        timestamp: Date.now(),
        data: allKeys
      };
      return JSON.stringify(exportData, null, 2);
    } catch (error) {
      console.error('导出API Key失败:', error);
      throw new Error('导出失败');
    }
  }

  /**
   * 导入API Key数据（用于恢复）
   * @param {string} importData - 导入的数据
   */
  importApiKeys(importData) {
    try {
      const parsed = JSON.parse(importData);
      if (parsed.version && parsed.data) {
        localStorage.setItem(this.storageKey, JSON.stringify(parsed.data));
        console.log('API Key数据导入成功');
      } else {
        throw new Error('数据格式不正确');
      }
    } catch (error) {
      console.error('导入API Key失败:', error);
      throw new Error('导入失败：数据格式不正确');
    }
  }

  /**
   * 获取存储使用情况
   * @returns {Object} 存储使用情况
   */
  getStorageUsage() {
    try {
      const data = localStorage.getItem(this.storageKey) || '';
      const sizeInBytes = new Blob([data]).size;
      const sizeInKB = (sizeInBytes / 1024).toFixed(2);
      
      return {
        sizeInBytes,
        sizeInKB,
        keyCount: Object.keys(this.getAllApiKeys()).length
      };
    } catch (error) {
      console.error('获取存储使用情况失败:', error);
      return {
        sizeInBytes: 0,
        sizeInKB: '0.00',
        keyCount: 0
      };
    }
  }
}

// 创建单例实例
export const apiKeyStorage = new ApiKeyStorage();

// 便捷函数
export const apiKeyUtils = {
  /**
   * 保存API Key
   */
  save: (provider, key) => apiKeyStorage.saveApiKey(provider, key),
  
  /**
   * 获取API Key
   */
  get: (provider) => apiKeyStorage.getApiKey(provider),
  
  /**
   * 删除API Key
   */
  remove: (provider) => apiKeyStorage.removeApiKey(provider),
  
  /**
   * 清空所有
   */
  clear: () => apiKeyStorage.clearAllApiKeys(),
  
  /**
   * 检查是否存在
   */
  has: (provider) => apiKeyStorage.hasApiKey(provider),
  
  /**
   * 获取状态
   */
  status: () => apiKeyStorage.getAllProvidersStatus()
};
