<script setup lang="ts">
import { useSettingsStore } from '@/stores/settings'
import { useAuthStore } from '@/stores/auth'
import { useRouter } from 'vue-router'
import { message } from 'ant-design-vue'
import { LogoutOutlined } from '@ant-design/icons-vue'

const settingsStore = useSettingsStore()
const authStore = useAuthStore()
const router = useRouter()

function handleLogout() {
  authStore.logout()
  message.success('已退出登录')
  router.push('/login')
}
</script>

<template>
  <div class="page">
    <div class="page-header">
      <h1>设置</h1>
      <p>管理应用设置</p>
    </div>
    <a-row :gutter="[16, 16]">
      <a-col :xs="24" :md="12">
        <a-card title="通用设置">
          <a-form layout="vertical">
            <a-form-item label="体重单位">
              <a-select v-model:value="settingsStore.weightUnit">
                <a-select-option value="kg">千克 (kg)</a-select-option>
                <a-select-option value="g">克 (g)</a-select-option>
                <a-select-option value="lb">磅 (lb)</a-select-option>
              </a-select>
            </a-form-item>
            <a-form-item label="日期格式">
              <a-select v-model:value="settingsStore.dateFormat">
                <a-select-option value="YYYY-MM-DD">YYYY-MM-DD</a-select-option>
                <a-select-option value="DD/MM/YYYY">DD/MM/YYYY</a-select-option>
                <a-select-option value="MM/DD/YYYY">MM/DD/YYYY</a-select-option>
              </a-select>
            </a-form-item>
          </a-form>
        </a-card>
      </a-col>
      <a-col :xs="24" :md="12">
        <a-card title="账号管理">
          <a-button type="primary" danger block @click="handleLogout">
            <LogoutOutlined /> 退出登录
          </a-button>
        </a-card>
      </a-col>
    </a-row>
  </div>
</template>

<style scoped>
.page { display: flex; flex-direction: column; gap: 24px; }
.page-header h1 { font-size: 24px; font-weight: 600; color: #1c1917; margin: 0 0 4px 0; }
.page-header p { font-size: 14px; color: #78716c; margin: 0; }
</style>
