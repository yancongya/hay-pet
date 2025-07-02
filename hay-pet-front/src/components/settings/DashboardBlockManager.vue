<template>
  <div class="dashboard-block-manager">
    <!-- 加载状态 -->
    <div v-if="loading" class="dashboard-skeleton">
      <el-skeleton animated>
        <template #template>
          <div v-for="i in 4" :key="i" class="block-item-skeleton">
            <div class="skeleton-left">
              <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
              <el-skeleton-item variant="circle" style="width: 24px; height: 24px; margin-left: 12px;" />
              <el-skeleton-item variant="text" style="width: 120px; height: 16px; margin-left: 8px;" />
            </div>
            <div class="skeleton-right">
              <el-skeleton-item variant="text" style="width: 60px; height: 20px; margin-right: 8px;" />
              <el-skeleton-item variant="text" style="width: 40px; height: 24px;" />
            </div>
          </div>
        </template>
      </el-skeleton>
    </div>

    <!-- 实际内容 -->
    <template v-else>
      <div class="block-list">
        <draggable
          v-model="localBlocks"
          item-key="id"
          handle=".block-drag-handle"
          @end="onDragEnd"
          :animation="300"
          ghost-class="ghost-item"
          chosen-class="chosen-item"
          drag-class="drag-item"
        >
          <template #item="{ element: block, index }">
            <div
              class="block-item"
              :class="{ 'block-disabled': !block.visible }"
            >
              <div class="block-drag-handle">
                <el-icon><Rank /></el-icon>
              </div>

              <div class="block-info">
                <div class="block-header">
                  <div class="block-title-section">
                    <el-icon v-if="block.icon" class="block-icon">
                      <component :is="getIconComponent(block.icon)" />
                    </el-icon>
                    <span class="block-title">{{ block.name }}</span>
                  </div>
                  <div class="block-controls">
                    <el-tag v-if="block.required" type="info" size="small" class="required-tag">必需板块</el-tag>
                    <el-switch
                      v-model="block.visible"
                      @change="updateBlockVisibility(block.id, $event)"
                      :disabled="block.required"
                      size="default"
                      style="--el-switch-on-color: var(--el-color-primary); --el-switch-off-color: var(--el-border-color);"
                    />
                  </div>
                </div>
              </div>
            </div>
          </template>
        </draggable>
      </div>

      <div class="manager-actions">
        <el-button @click="resetToDefault" :loading="resetting">
          <el-icon><RefreshLeft /></el-icon>
          恢复默认设置
        </el-button>
        <el-button type="primary" @click="saveSettings" :loading="saving">
          <el-icon><Check /></el-icon>
          保存设置
        </el-button>
      </div>
    </template>

  </div>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, watch } from 'vue';
import { Rank, RefreshLeft, Check, Avatar, TrendCharts, Money, Bell, FirstAidKit, Picture } from '@element-plus/icons-vue';
import { ElMessage } from 'element-plus';
import { useDashboardStore } from '@/stores/dashboard';
import type { DashboardBlock } from '@/types/dashboard';
import draggable from 'vuedraggable';

const dashboardStore = useDashboardStore();

const localBlocks = ref<DashboardBlock[]>([]);
const saving = ref(false);
const resetting = ref(false);
const loading = ref(true);

// 图标映射
const iconMap = {
  'Avatar': Avatar,
  'TrendCharts': TrendCharts,
  'Money': Money,
  'Bell': Bell,
  'FirstAidKit': FirstAidKit,
  'Picture': Picture
};

// 获取图标组件
function getIconComponent(iconName: string) {
  return iconMap[iconName] || Avatar;
}

// 初始化本地数据
function initializeLocalBlocks() {
  localBlocks.value = JSON.parse(JSON.stringify(dashboardStore.blocks));
}

// 更新板块可见性
function updateBlockVisibility(blockId: string, visible: boolean) {
  const block = localBlocks.value.find(b => b.id === blockId);
  if (block) {
    block.visible = visible;
  }
}

// 拖拽结束处理
function onDragEnd() {
  // 更新每个板块的order属性
  localBlocks.value.forEach((block, index) => {
    block.order = index + 1;
  });
  
  // 显示提示信息
  ElMessage.success('排序已更新，请点击保存设置按钮保存更改');
}

// 保存设置
async function saveSettings() {
  saving.value = true;
  try {
    // 更新 store 中的配置
    dashboardStore.updateBlocksOrder(localBlocks.value);
    
    // 保存到 localStorage
    await dashboardStore.saveConfig();
    
    ElMessage.success('设置已保存');
  } catch (error) {
    console.error('保存设置失败:', error);
    ElMessage.error('保存失败，请重试');
  } finally {
    saving.value = false;
  }
}

// 重置为默认设置
async function resetToDefault() {
  resetting.value = true;
  try {
    const result = await dashboardStore.resetToDefault();
    if (result.success) {
      initializeLocalBlocks();
      ElMessage.success('已恢复默认设置');
    } else {
      console.error('重置设置失败:', result.error);
      ElMessage.error(`重置失败: ${result.error || '请重试'}`);
    }
  } catch (error) {
    console.error('重置设置失败:', error);
    ElMessage.error('重置失败，请重试');
  } finally {
    resetting.value = false;
  }
}

// 监听 store 变化
watch(
  () => dashboardStore.blocks,
  () => {
    initializeLocalBlocks();
  },
  { deep: true }
);

onMounted(async () => {
  try {
    loading.value = true;
    // 异步加载配置，优先从数据库加载
    await dashboardStore.loadConfigAsync();
    initializeLocalBlocks();
  } catch (error) {
    console.error('加载仪表板配置失败:', error);
  } finally {
    loading.value = false;
  }
});
</script>

<style scoped>
.dashboard-block-manager {
  width: 100%;
}



.block-list {
  display: flex;
  flex-direction: column;
  gap: 22px;
  margin-bottom: 24px;
}

.block-item {
  display: flex;
  align-items: center;
  gap: 16px;
  padding: 20px;
  background: var(--el-bg-color);
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 14px;
  transition: all 0.4s cubic-bezier(0.25, 0.8, 0.25, 1);
  cursor: move;
  position: relative;
  overflow: hidden;
}

.block-item::before {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: linear-gradient(135deg,
    var(--el-color-primary-light-9) 0%,
    var(--el-color-primary-light-8) 50%,
    transparent 100%);
  opacity: 0;
  transition: opacity 0.4s ease;
  pointer-events: none;
}

.block-item::after {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: linear-gradient(90deg,
    var(--el-color-primary-light-7) 0%,
    transparent 3px);
  opacity: 0;
  transition: opacity 0.4s ease;
  pointer-events: none;
}

.block-item:hover {
  border-color: var(--el-color-primary-light-6);
  box-shadow:
    0 4px 20px rgba(64, 158, 255, 0.12),
    0 2px 8px rgba(64, 158, 255, 0.08);
  transform: translateY(-2px);
}

.block-item:hover::before {
  opacity: 0.6;
}

.block-item:hover::after {
  opacity: 1;
}

.block-item.block-disabled {
  opacity: 0.6;
  background: var(--el-bg-color-page);
  cursor: not-allowed;
}

.block-item.block-disabled:hover {
  transform: none !important;
  box-shadow: none !important;
  border-color: var(--el-border-color-lighter) !important;
}

.block-item.block-disabled:hover::before,
.block-item.block-disabled:hover::after {
  opacity: 0 !important;
}

.block-drag-handle {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 32px;
  height: 32px;
  color: var(--el-text-color-secondary);
  cursor: grab;
  border-radius: 8px;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  position: relative;
  z-index: 1;
  background: transparent;
  border: 1px solid transparent;
}

.block-drag-handle::before {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: linear-gradient(135deg, var(--el-color-primary-light-8), var(--el-color-primary-light-9));
  border-radius: 8px;
  opacity: 0;
  transition: opacity 0.3s ease;
  z-index: -1;
}

.block-drag-handle:hover {
  color: var(--el-color-primary);
  transform: scale(1.15) rotate(5deg);
  border-color: var(--el-color-primary-light-5);
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.2);
}

.block-drag-handle:hover::before {
  opacity: 1;
}

.block-drag-handle:active {
  cursor: grabbing;
  transform: scale(0.9) rotate(-2deg);
  box-shadow: 0 2px 8px rgba(64, 158, 255, 0.3);
}

/* 拖拽状态样式 */
.ghost-item {
  opacity: 0.4;
  background: var(--el-color-primary-light-9);
  border: 2px dashed var(--el-color-primary-light-5);
  transform: scale(0.98);
}

.chosen-item {
  transform: scale(1.05) rotate(2deg);
  box-shadow: 0 8px 25px rgba(64, 158, 255, 0.3);
  border-color: var(--el-color-primary-light-3);
  z-index: 1000;
}

.drag-item {
  transform: rotate(8deg) scale(1.05);
  opacity: 0.9;
  box-shadow: 0 10px 30px rgba(0, 0, 0, 0.2);
}

.block-info {
  flex: 1;
}

.block-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 8px;
}

.block-controls {
  display: flex;
  align-items: center;
  gap: 12px;
  position: relative;
  z-index: 1;
}

.required-tag {
  flex-shrink: 0;
  transition: all 0.4s cubic-bezier(0.25, 0.8, 0.25, 1);
}

.block-item:hover .required-tag {
  background-color: var(--el-color-info-light-8);
  border-color: var(--el-color-info-light-5);
}

.block-title-section {
  display: flex;
  align-items: center;
  gap: 8px;
  position: relative;
  z-index: 1;
}

.block-icon {
  font-size: 16px;
  color: var(--el-color-primary);
  flex-shrink: 0;
  transition: all 0.4s cubic-bezier(0.25, 0.8, 0.25, 1);
  position: relative;
  z-index: 1;
}

.block-title {
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
  transition: all 0.4s cubic-bezier(0.25, 0.8, 0.25, 1);
  position: relative;
  z-index: 1;
}

.block-item:hover .block-icon {
  color: var(--el-color-primary);
  transform: scale(1.05);
}

.block-item:hover .block-title {
  color: var(--el-color-primary-dark-2);
}



.manager-actions {
  display: flex;
  justify-content: center;
  gap: 16px;
  margin-bottom: 32px;
  padding: 20px;
  background: var(--el-bg-color-page);
  border-radius: 12px;
  border: 1px solid var(--el-border-color-lighter);
}

.manager-actions .el-button {
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}

.manager-actions .el-button:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}

.manager-actions .el-button:active {
  transform: translateY(0);
}

/* 骨架屏样式 */
.dashboard-skeleton {
  padding: 0;
}

.block-item-skeleton {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px;
  margin-bottom: 12px;
  background: var(--el-bg-color);
  border-radius: 12px;
  border: 1px solid var(--el-border-color-lighter);
}

.skeleton-left {
  display: flex;
  align-items: center;
  flex: 1;
}

.skeleton-right {
  display: flex;
  align-items: center;
  gap: 8px;
}

/* 骨架屏动画 */
.dashboard-skeleton {
  opacity: 0;
  animation: fadeInUp 0.3s ease-out forwards;
}

@keyframes fadeInUp {
  from {
    opacity: 0;
    transform: translateY(20px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

@media (max-width: 768px) {
  .dashboard-block-manager {
    padding: 0 16px;
  }
  
  .block-item {
    padding: 12px;
  }
  
  .block-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }
  

  
  .manager-actions {
    flex-direction: column;
  }
}
</style>