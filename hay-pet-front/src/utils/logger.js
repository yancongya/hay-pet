// 日志管理工具
// 用于统一控制应用中的日志输出级别

/**
 * 日志级别配置
 * 0: 静默模式 - 只显示错误
 * 1: 简洁模式 - 显示错误和警告
 * 2: 详细模式 - 显示所有日志（开发模式）
 */
const LOG_LEVEL = import.meta.env.DEV ? 1 : 0; // 开发环境使用简洁模式，生产环境使用静默模式

/**
 * 日志工具类
 */
export class Logger {
  constructor(module = 'App') {
    this.module = module;
  }

  /**
   * 错误日志 - 总是显示
   */
  error(...args) {
    console.error(`[${this.module}]`, ...args);
  }

  /**
   * 警告日志 - 简洁模式及以上显示
   */
  warn(...args) {
    if (LOG_LEVEL >= 1) {
      console.warn(`[${this.module}]`, ...args);
    }
  }

  /**
   * 信息日志 - 详细模式显示
   */
  info(...args) {
    if (LOG_LEVEL >= 2) {
      console.log(`[${this.module}]`, ...args);
    }
  }

  /**
   * 调试日志 - 详细模式显示
   */
  debug(...args) {
    if (LOG_LEVEL >= 2) {
      console.log(`[${this.module}][DEBUG]`, ...args);
    }
  }

  /**
   * 成功日志 - 详细模式显示
   */
  success(...args) {
    if (LOG_LEVEL >= 2) {
      console.log(`[${this.module}][SUCCESS]`, ...args);
    }
  }
}

/**
 * 创建模块日志器
 */
export const createLogger = (module) => new Logger(module);

/**
 * 默认日志器
 */
export const logger = new Logger('App');

/**
 * 各模块专用日志器
 */
export const aiLogger = new Logger('AI');
export const webllmLogger = new Logger('WebLLM');
export const settingsLogger = new Logger('Settings');
export const uiLogger = new Logger('UI');
export const storageLogger = new Logger('Storage');
export const cacheLogger = new Logger('Cache');
export const photoLogger = new Logger('Photo');

/**
 * 获取当前日志级别
 */
export const getLogLevel = () => LOG_LEVEL;

/**
 * 日志级别说明
 */
export const LOG_LEVELS = {
  SILENT: 0,    // 静默模式
  SIMPLE: 1,    // 简洁模式
  VERBOSE: 2    // 详细模式
};
