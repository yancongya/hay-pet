// Dashboard板块配置状态管理
import { defineStore } from 'pinia';
import { ref, computed } from 'vue';
import type { DashboardConfig, DashboardBlock } from '@/types/dashboard';
import { DEFAULT_DASHBOARD_CONFIG } from '@/types/dashboard';

export const useDashboardStore = defineStore('dashboard', () => {
  const config = ref<DashboardConfig>(loadConfigFromStorage());
  
  // 获取可见的板块，按order排序
  const visibleBlocks = computed(() => {
    return config.value.blocks
      .filter(block => block.visible)
      .sort((a, b) => a.order - b.order);
  });
  
  // 获取所有板块，按order排序
  const allBlocks = computed(() => {
    return config.value.blocks.sort((a, b) => a.order - b.order);
  });
  
  // 更新板块可见性
  function updateBlockVisibility(blockId: string, visible: boolean) {
    const block = config.value.blocks.find(b => b.id === blockId);
    if (block && !block.required) {
      block.visible = visible;
      saveConfigToStorage();
    }
  }
  
  // 更新板块排序
  function updateBlockOrder(blockIds: string[]) {
    blockIds.forEach((id, index) => {
      const block = config.value.blocks.find(b => b.id === id);
      if (block) {
        block.order = index + 1;
      }
    });
    saveConfigToStorage();
  }
  
  // 重置为默认配置
  function resetToDefault() {
    config.value = JSON.parse(JSON.stringify(DEFAULT_DASHBOARD_CONFIG));
    config.value.lastModified = new Date();
    saveConfigToStorage();
  }
  
  // 从localStorage加载配置
  function loadConfigFromStorage(): DashboardConfig {
    try {
      const stored = localStorage.getItem('dashboard-config');
      if (stored) {
        const parsed = JSON.parse(stored);
        // 合并默认配置，确保新增的板块也能显示
        return mergeWithDefault(parsed);
      }
    } catch (error) {
      console.warn('Failed to load dashboard config:', error);
    }
    return JSON.parse(JSON.stringify(DEFAULT_DASHBOARD_CONFIG));
  }
  
  // 保存配置到localStorage
  function saveConfigToStorage() {
    try {
      config.value.lastModified = new Date();
      localStorage.setItem('dashboard-config', JSON.stringify(config.value));
    } catch (error) {
      console.error('Failed to save dashboard config:', error);
    }
  }
  
  // 合并默认配置
  function mergeWithDefault(userConfig: any): DashboardConfig {
    const defaultBlocks = DEFAULT_DASHBOARD_CONFIG.blocks;
    const userBlocks = userConfig.blocks || [];
    
    // 确保所有默认板块都存在
    const mergedBlocks = defaultBlocks.map(defaultBlock => {
      const userBlock = userBlocks.find((b: DashboardBlock) => b.id === defaultBlock.id);
      return userBlock ? { ...defaultBlock, ...userBlock } : { ...defaultBlock };
    });
    
    return {
      blocks: mergedBlocks,
      lastModified: userConfig.lastModified ? new Date(userConfig.lastModified) : new Date()
    };
  }
  
  // 手动加载配置（用于组件中调用）
  function loadConfig() {
    config.value = loadConfigFromStorage();
  }

  // 保存配置（用于组件中调用）
  function saveConfig() {
    saveConfigToStorage();
  }

  // 批量更新板块顺序（用于拖拽排序）
  function updateBlocksOrder(blocks: DashboardBlock[]) {
    config.value.blocks = blocks;
    saveConfigToStorage();
  }

  // 获取所有板块（用于设置页面）
  const blocks = computed(() => config.value.blocks);

  return {
    config,
    blocks,
    visibleBlocks,
    allBlocks,
    updateBlockVisibility,
    updateBlockOrder,
    updateBlocksOrder,
    resetToDefault,
    loadConfig,
    saveConfig
  };
});