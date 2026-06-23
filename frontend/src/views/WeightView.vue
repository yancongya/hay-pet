<script setup lang="ts">
import { ref } from 'vue'
import { PlusOutlined, LineChartOutlined } from '@ant-design/icons-vue'

const activeTab = ref('chart')
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div>
        <h1>体重追踪</h1>
        <p>记录宠物体重变化</p>
      </div>
      <a-button type="primary"><PlusOutlined /> 记录体重</a-button>
    </div>

    <a-card>
      <a-empty description="暂无体重记录">
        <a-button type="primary">开始记录</a-button>
      </a-empty>
    </a-card>
  </div>
</template>

<style scoped>
.page { display: flex; flex-direction: column; gap: 24px; }
.page-header { display: flex; align-items: center; justify-content: space-between; }
.page-header h1 { font-size: 24px; font-weight: 600; color: #1c1917; margin: 0 0 4px 0; }
.page-header p { font-size: 14px; color: #78716c; margin: 0; }
</style>
