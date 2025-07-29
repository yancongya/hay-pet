// basePath调试工具
import { globalSettings } from './settings'

// 调试basePath的保存和加载
export const debugBasePath = {
  // 检查当前状态
  checkCurrentState() {
    console.log('=== basePath 当前状态检查 ===')
    console.log('globalSettings:', globalSettings)
    console.log('globalSettings.storage:', globalSettings?.storage)
    console.log('globalSettings.storage.cloudPan123:', globalSettings?.storage?.cloudPan123)
    console.log('globalSettings.storage.cloudPan123.basePath:', globalSettings?.storage?.cloudPan123?.basePath)
    
    // 检查localStorage
    const savedSettings = localStorage.getItem('hay-pet-settings')
    if (savedSettings) {
      try {
        const parsed = JSON.parse(savedSettings)
        console.log('localStorage中的设置:', parsed)
        console.log('localStorage中的basePath:', parsed?.storage?.cloudPan123?.basePath)
      } catch (error) {
        console.error('解析localStorage失败:', error)
      }
    } else {
      console.log('localStorage中没有保存的设置')
    }
  },

  // 手动设置basePath
  setBasePath(value) {
    console.log('=== 手动设置basePath ===')
    console.log('设置值:', value)
    
    // 确保全局设置结构存在
    if (!globalSettings.storage) {
      globalSettings.storage = {}
    }
    if (!globalSettings.storage.cloudPan123) {
      globalSettings.storage.cloudPan123 = {}
    }
    
    // 设置basePath
    globalSettings.storage.cloudPan123.basePath = value
    
    // 保存到localStorage
    localStorage.setItem('hay-pet-settings', JSON.stringify(globalSettings))
    
    console.log('设置完成，当前状态:')
    this.checkCurrentState()
  },

  // 清除basePath
  clearBasePath() {
    console.log('=== 清除basePath ===')
    if (globalSettings?.storage?.cloudPan123) {
      delete globalSettings.storage.cloudPan123.basePath
    }
    
    // 更新localStorage
    localStorage.setItem('hay-pet-settings', JSON.stringify(globalSettings))
    
    console.log('清除完成，当前状态:')
    this.checkCurrentState()
  },

  // 测试保存和加载
  testSaveLoad(testValue = '1234567') {
    console.log('=== 测试保存和加载 ===')
    console.log('测试值:', testValue)
    
    // 保存
    this.setBasePath(testValue)
    
    // 模拟页面刷新 - 清除内存中的设置
    const originalSettings = { ...globalSettings }
    Object.keys(globalSettings).forEach(key => {
      delete globalSettings[key]
    })
    
    console.log('模拟刷新后，内存中的设置已清除')
    
    // 重新加载
    const savedSettings = localStorage.getItem('hay-pet-settings')
    if (savedSettings) {
      try {
        const parsed = JSON.parse(savedSettings)
        Object.assign(globalSettings, parsed)
        console.log('重新加载成功')
        console.log('加载后的basePath:', globalSettings?.storage?.cloudPan123?.basePath)
        
        if (globalSettings?.storage?.cloudPan123?.basePath === testValue) {
          console.log('✅ 测试成功：basePath正确保存和加载')
        } else {
          console.log('❌ 测试失败：basePath值不匹配')
        }
      } catch (error) {
        console.error('❌ 测试失败：重新加载时解析失败', error)
      }
    } else {
      console.log('❌ 测试失败：localStorage中没有保存的设置')
    }
  },

  // 监控basePath变化
  watchBasePath() {
    console.log('=== 开始监控basePath变化 ===')
    
    let lastValue = globalSettings?.storage?.cloudPan123?.basePath
    console.log('初始值:', lastValue)
    
    const checkInterval = setInterval(() => {
      const currentValue = globalSettings?.storage?.cloudPan123?.basePath
      if (currentValue !== lastValue) {
        console.log('basePath变化检测:', lastValue, '->', currentValue)
        lastValue = currentValue
      }
    }, 1000)
    
    // 10秒后停止监控
    setTimeout(() => {
      clearInterval(checkInterval)
      console.log('=== 停止监控basePath变化 ===')
    }, 10000)
  }
}

// 在开发环境下暴露到全局
if (import.meta.env.DEV) {
  window.debugBasePath = debugBasePath
  console.log('basePath调试工具已暴露到 window.debugBasePath')
  console.log('可用方法:')
  console.log('- debugBasePath.checkCurrentState() - 检查当前状态')
  console.log('- debugBasePath.setBasePath(value) - 手动设置basePath')
  console.log('- debugBasePath.clearBasePath() - 清除basePath')
  console.log('- debugBasePath.testSaveLoad(value) - 测试保存和加载')
  console.log('- debugBasePath.watchBasePath() - 监控basePath变化')
}
