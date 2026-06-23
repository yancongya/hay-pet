import { createApp } from 'vue'
import { createPinia } from 'pinia'
import ElementPlus from 'element-plus'
import 'element-plus/dist/index.css'
import zhCn from 'element-plus/es/locale/lang/zh-cn'
import * as ElementPlusIconsVue from '@element-plus/icons-vue'
import { MotionPlugin } from '@vueuse/motion'
import './style.css'
import App from './App.vue'
import router from './router' // 导入路由
import { initSettings, globalSettings } from './utils/settings' // 导入设置初始化函数和全局设置
import { supabase } from './utils/supabase' // 导入统一的supabase实例
import { initializeStorageManager } from './services/storage' // 导入存储管理器初始化函数
import './utils/echarts' // 导入统一的ECharts配置

// 异步初始化应用
async function initializeApp() {
  try {
    // 首先初始化全局设置（包括123云盘凭证）
    console.log('开始初始化全局设置...');
    await initSettings();
    console.log('全局设置初始化完成');
    
    // 设置初始化完成后，初始化存储管理器
    initializeStorageManager();

    // 调试工具已禁用，如需启用请取消注释
    // if (import.meta.env.DEV) {
    //   import('./utils/storageTest.js').then(({ exposeTestFunctions }) => {
    //     exposeTestFunctions();
    //   });
    //   import('./utils/fixMigration.js').then(({ exposeMigrationFix }) => {
    //     exposeMigrationFix();
    //   });
    //   import('./utils/debugBasePath.js');
    //   import('./utils/api-test-helper.js').then(({ setupConsoleTest }) => {
    //     setupConsoleTest();
    //   });
    // }
    
    // 创建Vue应用
    createVueApp();
  } catch (error) {
    console.error('初始化设置失败:', error);
    // 即使设置初始化失败，也要创建应用
    createVueApp();
  }
}

// 创建Vue应用的函数
function createVueApp() {

  // 全局设置事件监听器为 passive，解决滚轮事件警告
  if (typeof window !== 'undefined') {
    // 重写 addEventListener 以默认添加 passive 选项到滚轮事件
    const originalAddEventListener = EventTarget.prototype.addEventListener;
    EventTarget.prototype.addEventListener = function(type, listener, options) {
      // 为滚动相关事件添加passive选项，提升页面响应性
      if (type === 'wheel' || type === 'mousewheel' || type === 'touchmove' || type === 'touchstart') {
        if (typeof options === 'boolean') {
          options = { capture: options, passive: true };
        } else if (typeof options === 'object' && options !== null) {
          // 如果已经明确设置了passive为false，则保持原设置
          if (options.passive !== false) {
            options = { ...options, passive: true };
          }
        } else {
          options = { passive: true };
        }
      }
      return originalAddEventListener.call(this, type, listener, options);
    };
  }

  const app = createApp(App)

  // 创建并使用Pinia
  const pinia = createPinia()
  app.use(pinia)

  // 注册Element Plus
  app.use(ElementPlus, {
    locale: zhCn,
    zIndex: 3000,
  })

  // 注册Motion插件
  app.use(MotionPlugin)

  // 全局注册所有图标
  for (const [key, component] of Object.entries(ElementPlusIconsVue)) {
    app.component(key, component)
  }

  // 提供Supabase实例给所有组件
  app.provide('supabase', supabase)

  // 提供全局设置给所有组件
  app.provide('globalSettings', globalSettings)

  app.use(router) // 使用路由

  app.mount('#app')
}

// 启动应用初始化
initializeApp();