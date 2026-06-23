<script setup lang="ts">
import { ref } from 'vue'
import { useRouter } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { message } from 'ant-design-vue'

const router = useRouter()
const authStore = useAuthStore()
const isLogin = ref(true)

const form = ref({
  email: '',
  password: '',
  confirmPassword: '',
  displayName: '',
})

async function handleSubmit() {
  try {
    if (isLogin.value) {
      await authStore.login(form.value.email, form.value.password)
      message.success('登录成功')
    } else {
      if (form.value.password !== form.value.confirmPassword) {
        message.error('两次密码不一致')
        return
      }
      await authStore.register(form.value.email, form.value.password, form.value.displayName)
      message.success('注册成功')
    }
    router.push('/')
  } catch (error: any) {
    message.error(error.message || '操作失败')
  }
}
</script>

<template>
  <div class="login-container">
    <a-card :title="isLogin ? '登录 Hay!Pet' : '注册 Hay!Pet'" style="width: 400px">
      <a-form @finish="handleSubmit" :model="form" layout="vertical">
        <a-form-item v-if="!isLogin" name="displayName" label="昵称">
          <a-input v-model:value="form.displayName" placeholder="请输入昵称" />
        </a-form-item>
        <a-form-item name="email" label="邮箱" :rules="[{ required: true, type: 'email', message: '请输入有效邮箱' }]">
          <a-input v-model:value="form.email" placeholder="请输入邮箱" />
        </a-form-item>
        <a-form-item name="password" label="密码" :rules="[{ required: true, min: 6, message: '密码至少6位' }]">
          <a-input-password v-model:value="form.password" placeholder="请输入密码" />
        </a-form-item>
        <a-form-item v-if="!isLogin" name="confirmPassword" label="确认密码" :rules="[{ required: true, message: '请确认密码' }]">
          <a-input-password v-model:value="form.confirmPassword" placeholder="请再次输入密码" />
        </a-form-item>
        <a-form-item>
          <a-button type="primary" html-type="submit" block :loading="authStore.loading">
            {{ isLogin ? '登录' : '注册' }}
          </a-button>
        </a-form-item>
        <a-form-item>
          <a-button type="link" block @click="isLogin = !isLogin">
            {{ isLogin ? '没有账号？去注册' : '已有账号？去登录' }}
          </a-button>
        </a-form-item>
      </a-form>
    </a-card>
  </div>
</template>

<style scoped>
.login-container {
  height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
}
</style>
