/**
 * 统一错误消息格式化工具
 * 为迁移模块提供一致的错误提示格式
 */

/**
 * 错误码到用户友好消息的映射
 */
const ERROR_MESSAGES = {
  // 配置相关错误
  'MIG.CONFIG.MISSING': '存储配置缺失，请在设置页面配置缤纷云S3参数',
  'MIG.CONFIG.INVALID': '存储配置无效，请检查配置参数',
  
  // 存储策略错误
  'MIG.STORAGE.STRATEGY_NOT_FOUND': '没有可用的存储策略，请检查存储服务配置',
  
  // 路径相关错误
  'MIG.PATH.INVALID': '文件路径无效，请检查文件路径格式',
  'MIG.PATH.TOO_LONG': '文件路径过长，请使用较短的文件名或路径',
  
  // 上传相关错误
  'MIG.UPLOAD.FAIL': '文件上传失败，请稍后重试',
  'MIG.UPLOAD.INVALID_FILE': '无效的文件，请选择有效的文件进行上传',
  'MIG.UPLOAD.TOO_LARGE': '文件过大，请选择小于50MB的文件',
  'MIG.UPLOAD.UNAUTHORIZED': '上传权限不足，请检查存储服务配置',
  
  // 读取相关错误
  'MIG.READ.NOT_FOUND': '文件不存在或已被删除',
  'MIG.READ.PERMISSION': '文件读取权限不足，请检查存储服务配置',
  
  // 网络相关错误
  'MIG.NETWORK.TEMP': '网络连接异常，请检查网络连接后重试',
  
  // S3相关错误
  'MIG.S3.RATE_LIMIT': '请求频率过高，请稍后重试'
}

/**
 * 错误类型分类
 */
const ERROR_TYPES = {
  CONFIG: ['MIG.CONFIG.MISSING', 'MIG.CONFIG.INVALID'],
  NETWORK: ['MIG.NETWORK.TEMP', 'MIG.S3.RATE_LIMIT'],
  PERMISSION: ['MIG.UPLOAD.UNAUTHORIZED', 'MIG.READ.PERMISSION'],
  VALIDATION: ['MIG.PATH.INVALID', 'MIG.PATH.TOO_LONG', 'MIG.UPLOAD.INVALID_FILE', 'MIG.UPLOAD.TOO_LARGE'],
  NOT_FOUND: ['MIG.READ.NOT_FOUND'],
  SYSTEM: ['MIG.STORAGE.STRATEGY_NOT_FOUND', 'MIG.UPLOAD.FAIL']
}

/**
 * 格式化错误消息
 * @param {string|Error} error 错误对象或错误消息
 * @returns {Object} 格式化后的错误信息
 */
export function formatErrorMessage(error) {
  let errorCode = null
  let originalMessage = ''
  let userMessage = ''
  
  if (typeof error === 'string') {
    originalMessage = error
    // 尝试从消息中提取错误码
    const codeMatch = error.match(/\[([A-Z_\.]+)\]/)
    if (codeMatch) {
      errorCode = codeMatch[1]
      originalMessage = error.replace(/\[[A-Z_\.]+\]\s*/, '')
    }
  } else if (error instanceof Error) {
    originalMessage = error.message
    // 尝试从消息中提取错误码
    const codeMatch = error.message.match(/\[([A-Z_\.]+)\]/)
    if (codeMatch) {
      errorCode = codeMatch[1]
      originalMessage = error.message.replace(/\[[A-Z_\.]+\]\s*/, '')
    }
  }
  
  // 获取用户友好的消息
  if (errorCode && ERROR_MESSAGES[errorCode]) {
    userMessage = ERROR_MESSAGES[errorCode]
  } else {
    userMessage = originalMessage || '操作失败，请稍后重试'
  }
  
  return {
    errorCode,
    originalMessage,
    userMessage,
    type: getErrorType(errorCode),
    isRetryable: isRetryableError(errorCode)
  }
}

/**
 * 获取错误类型
 * @param {string} errorCode 错误码
 * @returns {string} 错误类型
 */
export function getErrorType(errorCode) {
  if (!errorCode) return 'UNKNOWN'
  
  for (const [type, codes] of Object.entries(ERROR_TYPES)) {
    if (codes.includes(errorCode)) {
      return type
    }
  }
  
  return 'UNKNOWN'
}

/**
 * 判断错误是否可重试
 * @param {string} errorCode 错误码
 * @returns {boolean} 是否可重试
 */
export function isRetryableError(errorCode) {
  const retryableTypes = ['NETWORK', 'SYSTEM']
  const retryableCodes = ['MIG.UPLOAD.FAIL']
  
  return retryableTypes.includes(getErrorType(errorCode)) || retryableCodes.includes(errorCode)
}

/**
 * 为Element Plus消息组件格式化错误
 * @param {string|Error} error 错误对象或错误消息
 * @returns {Object} Element Plus消息配置
 */
export function formatElMessage(error) {
  const formatted = formatErrorMessage(error)
  
  return {
    message: formatted.userMessage,
    type: 'error',
    duration: formatted.type === 'NETWORK' ? 5000 : 4000, // 网络错误显示更久
    showClose: true
  }
}

/**
 * 为日志记录格式化错误
 * @param {string|Error} error 错误对象或错误消息
 * @param {string} context 上下文信息（如文件名、操作类型等）
 * @returns {string} 格式化后的日志消息
 */
export function formatLogMessage(error, context = '') {
  const formatted = formatErrorMessage(error)
  
  let logMessage = ''
  if (context) {
    logMessage += `${context} - `
  }
  
  if (formatted.errorCode) {
    logMessage += `[${formatted.errorCode}] `
  }
  
  logMessage += formatted.originalMessage || formatted.userMessage
  
  return logMessage
}

/**
 * 批量格式化错误统计
 * @param {Array} errors 错误列表
 * @returns {Object} 错误统计信息
 */
export function formatErrorStats(errors) {
  const stats = {
    total: errors.length,
    byType: {},
    retryable: 0,
    nonRetryable: 0
  }
  
  errors.forEach(error => {
    const formatted = formatErrorMessage(error)
    const type = formatted.type
    
    stats.byType[type] = (stats.byType[type] || 0) + 1
    
    if (formatted.isRetryable) {
      stats.retryable++
    } else {
      stats.nonRetryable++
    }
  })
  
  return stats
}

/**
 * 生成错误建议
 * @param {string|Error} error 错误对象或错误消息
 * @returns {Array<string>} 建议列表
 */
export function getErrorSuggestions(error) {
  const formatted = formatErrorMessage(error)
  const suggestions = []
  
  switch (formatted.type) {
    case 'CONFIG':
      suggestions.push('请前往设置页面检查缤纷云S3配置')
      suggestions.push('确保AccessKey、SecretKey、Endpoint和Bucket都已正确配置')
      break
      
    case 'NETWORK':
      suggestions.push('请检查网络连接是否正常')
      suggestions.push('稍后重试操作')
      if (formatted.errorCode === 'MIG.S3.RATE_LIMIT') {
        suggestions.push('请降低操作频率，避免过于频繁的请求')
      }
      break
      
    case 'PERMISSION':
      suggestions.push('请检查存储服务的访问权限配置')
      suggestions.push('确保AccessKey具有足够的读写权限')
      break
      
    case 'VALIDATION':
      if (formatted.errorCode === 'MIG.UPLOAD.TOO_LARGE') {
        suggestions.push('请选择小于50MB的文件')
        suggestions.push('可以尝试压缩文件后再上传')
      } else if (formatted.errorCode === 'MIG.PATH.TOO_LONG') {
        suggestions.push('请使用较短的文件名')
        suggestions.push('避免使用过深的文件夹层级')
      }
      break
      
    case 'NOT_FOUND':
      suggestions.push('请确认文件是否存在')
      suggestions.push('文件可能已被删除或移动')
      break
      
    case 'SYSTEM':
      suggestions.push('请稍后重试')
      suggestions.push('如果问题持续存在，请联系技术支持')
      break
      
    default:
      suggestions.push('请稍后重试')
      break
  }
  
  return suggestions
}

/**
 * 创建完整的错误报告
 * @param {string|Error} error 错误对象或错误消息
 * @param {string} context 上下文信息
 * @returns {Object} 完整的错误报告
 */
export function createErrorReport(error, context = '') {
  const formatted = formatErrorMessage(error)
  const suggestions = getErrorSuggestions(error)
  
  return {
    ...formatted,
    context,
    suggestions,
    timestamp: new Date().toISOString(),
    logMessage: formatLogMessage(error, context),
    elMessage: formatElMessage(error)
  }
}
