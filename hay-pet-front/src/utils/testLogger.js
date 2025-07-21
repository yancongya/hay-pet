/**
 * 测试日志工具
 * 提供统一的测试日志输出格式
 */

class TestLogger {
  constructor(context = '') {
    this.context = context;
    this.startTime = null;
  }

  /**
   * 开始测试
   */
  start(message) {
    this.startTime = Date.now();
    console.log(`🧪 ${this.context ? `[${this.context}] ` : ''}${message}`);
  }

  /**
   * 测试步骤
   */
  step(message) {
    console.log(`📡 ${this.context ? `[${this.context}] ` : ''}${message}`);
  }

  /**
   * 测试成功
   */
  success(message, data = null) {
    const duration = this.startTime ? ` (${Date.now() - this.startTime}ms)` : '';
    console.log(`✅ ${this.context ? `[${this.context}] ` : ''}${message}${duration}`);
    if (data && process.env.NODE_ENV === 'development') {
      console.log('📊 测试数据:', data);
    }
  }

  /**
   * 测试失败
   */
  error(message, error = null) {
    const duration = this.startTime ? ` (${Date.now() - this.startTime}ms)` : '';
    console.error(`❌ ${this.context ? `[${this.context}] ` : ''}${message}${duration}`);
    if (error && process.env.NODE_ENV === 'development') {
      console.error('🔍 错误详情:', error);
    }
  }

  /**
   * 测试警告
   */
  warn(message, data = null) {
    console.warn(`⚠️ ${this.context ? `[${this.context}] ` : ''}${message}`);
    if (data && process.env.NODE_ENV === 'development') {
      console.warn('📋 警告数据:', data);
    }
  }

  /**
   * 测试完成
   */
  finish(message = '测试完成') {
    const duration = this.startTime ? ` (总耗时: ${Date.now() - this.startTime}ms)` : '';
    console.log(`🏁 ${this.context ? `[${this.context}] ` : ''}${message}${duration}`);
    this.startTime = null;
  }

  /**
   * 信息日志
   */
  info(message, data = null) {
    console.log(`ℹ️ ${this.context ? `[${this.context}] ` : ''}${message}`);
    if (data && process.env.NODE_ENV === 'development') {
      console.log('📄 信息数据:', data);
    }
  }

  /**
   * 调试日志（仅开发环境）
   */
  debug(message, data = null) {
    if (process.env.NODE_ENV === 'development') {
      console.log(`🔧 ${this.context ? `[${this.context}] ` : ''}${message}`);
      if (data) {
        console.log('🔍 调试数据:', data);
      }
    }
  }
}

/**
 * 创建测试日志器
 */
export function createTestLogger(context = '') {
  return new TestLogger(context);
}

/**
 * 全局测试日志器
 */
export const testLogger = new TestLogger();

/**
 * 快捷方法
 */
export const log = {
  test: {
    start: (message) => testLogger.start(message),
    step: (message) => testLogger.step(message),
    success: (message, data) => testLogger.success(message, data),
    error: (message, error) => testLogger.error(message, error),
    warn: (message, data) => testLogger.warn(message, data),
    finish: (message) => testLogger.finish(message),
    info: (message, data) => testLogger.info(message, data),
    debug: (message, data) => testLogger.debug(message, data)
  }
};
