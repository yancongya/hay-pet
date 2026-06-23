<script setup lang="ts">
import { useSettingsStore } from '@/stores/settings'
import { useAuthStore } from '@/stores/auth'
import { useRouter } from 'vue-router'
import { message } from 'ant-design-vue'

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
  <div>
    <a-page-header title="设置" sub-title="管理应用设置" />

    <a-row :gutter="[16, 16]">
      <a-col :span="12">
        <a-card title="通用设置">
          <a-form layout="vertical">
            <a-form-item label="体重单位">
              <a-select v-model:value="settingsStore.weightUnit" @change="settingsStore.setWeightUnit">
                <a-select-option value="kg">千克 (kg)</a-select-option>
                <a-select-option value="g">克 (g)</a-select-option>
                <a-select-option value="lb">磅 (lb)</a-select-option>
              </a-select>
            </a-form-item>
            <a-form-item label="日期格式">
              <a-select v-model:value="settingsStore.dateFormat" @change="settingsStore.setDateFormat">
                <a-select-option value="YYYY-MM-DD">YYYY-MM-DD</a-select-option>
                <a-select-option value="DD/MM/YYYY">DD/MM/YYYY</a-select-option>
                <a-select-option value="MM/DD/YYYY">MM/DD/YYYY</a-select-option>
              </a-select>
            </a-form-item>
          </a-form>
        </a-card>
      </a-col>

      <a-col :span="12">
        <a-card title="账号管理">
          <a-space direction="vertical" style="width: 100%">
            <a-button type="primary" danger block @click="handleLogout">
              退出登录
            </a-button>
          </a-space>
        </a-card>
      </a-col>
    </a-row>
  </div>
</template>
