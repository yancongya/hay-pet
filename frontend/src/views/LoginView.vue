<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { message } from 'ant-design-vue'
import { UserOutlined, LockOutlined, MailOutlined } from '@ant-design/icons-vue'

const router = useRouter()
const authStore = useAuthStore()
const isLogin = ref(true)
const form = ref({ email: '', password: '', confirmPassword: '', displayName: '' })

async function handleSubmit() {
  try {
    if (isLogin.value) {
      await authStore.login(form.value.email, form.value.password)
    } else {
      if (form.value.password !== form.value.confirmPassword) {
        message.error('两次密码不一致')
        return
      }
      await authStore.register(form.value.email, form.value.password, form.value.displayName)
    }
    message.success(isLogin.value ? '登录成功' : '注册成功')
    router.push('/')
  } catch (error: any) {
    message.error(error.message || '操作失败')
  }
}
</script>

<template>
  <div class="login-page">
    <div class="login-container">
      <div class="login-header">
        <span class="logo">🐾</span>
        <h1>Hay!Pet</h1>
        <p>宠物成长记录与智能分析平台</p>
      </div>
      <a-card class="login-card">
        <a-tabs v-model:activeKey="isLogin" centered>
          <a-tab-pane :key="true" tab="登录" />
          <a-tab-pane :key="false" tab="注册" />
        </a-tabs>
        <a-form @finish="handleSubmit" :model="form" layout="vertical">
          <a-form-item v-if="!isLogin">
            <a-input v-model:value="form.displayName" placeholder="昵称" size="large">
              <template #prefix><UserOutlined /></template>
            </a-input>
          </a-form-item>
          <a-form-item :rules="[{ required: true, type: 'email' }]">
            <a-input v-model:value="form.email" placeholder="邮箱" size="large">
              <template #prefix><MailOutlined /></template>
            </a-input>
          </a-form-item>
          <a-form-item :rules="[{ required: true, min: 6 }]">
            <a-input-password v-model:value="form.password" placeholder="密码" size="large">
              <template #prefix><LockOutlined /></template>
            </a-input-password>
          </a-form-item>
          <a-form-item v-if="!isLogin">
            <a-input-password v-model:value="form.confirmPassword" placeholder="确认密码" size="large">
              <template #prefix><LockOutlined /></template>
            </a-input-password>
          </a-form-item>
          <a-form-item>
            <a-button type="primary" html-type="submit" block size="large" :loading="authStore.loading">
              {{ isLogin ? '登录' : '注册' }}
            </a-button>
          </a-form-item>
        </a-form>
      </a-card>
    </div>
  </div>
</template>

<style scoped>
.login-page {
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #fff7ed 0%, #fef3c7 50%, #fde68a 100%);
}
.login-container { width: 100%; max-width: 400px; padding: 20px; }
.login-header { text-align: center; margin-bottom: 32px; }
.logo { font-size: 48px; display: block; margin-bottom: 16px; }
.login-header h1 { font-size: 28px; font-weight: 700; color: #1c1917; margin: 0 0 8px 0; }
.login-header p { font-size: 14px; color: #78716c; margin: 0; }
.login-card { border-radius: 16px; box-shadow: 0 4px 20px rgba(0,0,0,0.08); }
</style>
