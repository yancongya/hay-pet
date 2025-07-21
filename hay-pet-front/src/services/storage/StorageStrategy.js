/**
 * 存储策略基础接口
 * 定义所有存储策略必须实现的方法
 */

export class StorageStrategy {
  constructor(config) {
    this.config = config
    this.name = 'base'
  }

  /**
   * 上传文件
   * @param {File} file 文件对象
   * @param {Object} options 上传选项
   * @returns {Promise<Object>} 上传结果
   */
  async upload(file, options = {}) {
    throw new Error('upload method must be implemented')
  }

  /**
   * 删除文件
   * @param {string} path 文件路径
   * @returns {Promise<Object>} 删除结果
   */
  async delete(path) {
    throw new Error('delete method must be implemented')
  }

  /**
   * 获取文件URL
   * @param {string} path 文件路径
   * @returns {Promise<string>} 文件URL
   */
  async getUrl(path) {
    throw new Error('getUrl method must be implemented')
  }

  /**
   * 列出文件
   * @param {string} prefix 路径前缀
   * @param {Object} options 查询选项
   * @returns {Promise<Array>} 文件列表
   */
  async list(prefix = '', options = {}) {
    throw new Error('list method must be implemented')
  }

  /**
   * 测试连接
   * @returns {Promise<Object>} 测试结果
   */
  async testConnection() {
    throw new Error('testConnection method must be implemented')
  }

  /**
   * 获取存储策略名称
   * @returns {string} 策略名称
   */
  getName() {
    return this.name
  }

  /**
   * 验证配置
   * @returns {boolean} 配置是否有效
   */
  validateConfig() {
    return true
  }

  /**
   * 生成文件路径
   * @param {File} file 文件对象
   * @param {Object} options 选项
   * @returns {string} 生成的路径
   */
  generatePath(file, options = {}) {
    const { petId, prefix = '' } = options
    const timestamp = Date.now()
    const randomStr = Math.random().toString(36).substr(2, 9)
    const ext = file.name.split('.').pop()
    
    let path = prefix
    if (petId) {
      path += `/pets/${petId}`
    }
    path += `/${timestamp}_${randomStr}.${ext}`
    
    return path.replace(/\/+/g, '/') // 清理多余的斜杠
  }

  /**
   * 格式化文件大小
   * @param {number} bytes 字节数
   * @returns {string} 格式化的大小
   */
  formatFileSize(bytes) {
    if (bytes === 0) return '0 B'
    const k = 1024
    const sizes = ['B', 'KB', 'MB', 'GB']
    const i = Math.floor(Math.log(bytes) / Math.log(k))
    return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i]
  }

  /**
   * 验证文件类型
   * @param {File} file 文件对象
   * @param {Array} allowedTypes 允许的文件类型
   * @returns {boolean} 是否允许
   */
  validateFileType(file, allowedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp']) {
    return allowedTypes.includes(file.type)
  }

  /**
   * 验证文件大小
   * @param {File} file 文件对象
   * @param {number} maxSize 最大大小（字节）
   * @returns {boolean} 是否允许
   */
  validateFileSize(file, maxSize = 10 * 1024 * 1024) { // 默认10MB
    return file.size <= maxSize
  }
}

export default StorageStrategy
