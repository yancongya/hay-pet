<script setup lang="ts">
import { PlusOutlined } from '@ant-design/icons-vue'
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div><h1>健康事件</h1><p>管理宠物健康记录</p></div>
      <a-button type="primary"><PlusOutlined /> 添加事件</a-button>
    </div>
    <a-card><a-empty description="暂无健康事件" /></a-card>
  </div>
</template>

<style scoped>
.page { display: flex; flex-direction: column; gap: 24px; }
.page-header { display: flex; align-items: center; justify-content: space-between; }
.page-header h1 { font-size: 24px; font-weight: 600; color: #1c1917; margin: 0 0 4px 0; }
.page-header p { font-size: 14px; color: #78716c; margin: 0; }
</style>
