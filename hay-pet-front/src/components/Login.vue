<template>
  <el-dialog
    v-model="dialogVisible"
:title="isRegisterMode ? '用户注册' : '用户登录'"
    width="400px"
    @close="$emit('close')"
  >
    <el-form ref="formRef" :model="form" :rules="rules" label-width="80px">
      <el-form-item label="邮箱" prop="email">
        <el-input
          v-model="form.email"
          type="email"
          placeholder="请输入邮箱"
          autocomplete="email"
        />
      </el-form-item>
      
      <el-form-item label="密码" prop="password">
        <el-input
          v-model="form.password"
          type="password"
          placeholder="请输入密码"
          autocomplete="current-password"
          show-password
        />
      </el-form-item>
      
      <!-- 邀请码输入框（仅在邀请制模式且注册时显示） -->
      <el-form-item 
        v-if="registrationMode === 'invite' && isRegisterMode" 
        label="邀请码" 
        prop="inviteCode"
      >
        <el-input
          v-model="form.inviteCode"
          placeholder="请输入邀请码"
        />
      </el-form-item>
    </el-form>
    
    <template #footer>
      <div class="dialog-footer">
        <el-button @click="$emit('close')">取消</el-button>
        <el-button type="primary" @click="signIn" :loading="loading">
          登录
        </el-button>
        <el-button 
          v-if="registrationMode !== 'disabled' && !isRegisterMode" 
          @click="switchToRegister" 
          :loading="loading"
        >
          注册
        </el-button>
        <el-button 
          v-if="isRegisterMode" 
          @click="signUp" 
          :loading="loading"
          type="success"
        >
          确认注册
        </el-button>
        <el-button 
          v-if="isRegisterMode" 
          @click="switchToLogin" 
          :loading="loading"
        >
          返回登录
        </el-button>
      </div>
    </template>
  </el-dialog>
</template>

<script setup>
import { ref, inject, computed } from 'vue'
import { ElMessage } from 'element-plus'

const emit = defineEmits(['login-success', 'close'])

const supabase = inject('supabase')
const formRef = ref()
const loading = ref(false)
const dialogVisible = computed(() => true)
const isRegisterMode = ref(false)

const form = ref({
  email: '',
  password: '',
  inviteCode: ''
})

// 获取环境变量配置
const registrationMode = import.meta.env.VITE_REGISTRATION_MODE || 'open'
const configuredInviteCode = import.meta.env.VITE_INVITE_CODE || ''

const rules = computed(() => ({
  email: [
    { required: true, message: '请输入邮箱', trigger: 'blur' },
    { type: 'email', message: '请输入正确的邮箱格式', trigger: 'blur' }
  ],
  password: [
    { required: true, message: '请输入密码', trigger: 'blur' },
    { min: 6, message: '密码长度至少6位', trigger: 'blur' }
  ],
  inviteCode: [
    { 
      required: registrationMode === 'invite' && isRegisterMode.value, 
      message: '请输入邀请码', 
      trigger: 'blur' 
    }
  ]
}))

// 登录
const signIn = async () => {
  if (!formRef.value) return
  
  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return
  
  loading.value = true
  
  try {
    const { data, error } = await supabase.auth.signInWithPassword({
      email: form.value.email,
      password: form.value.password
    })
    
    if (error) {
      ElMessage.error(`登录失败: ${error.message}`)
    } else {
      ElMessage.success('登录成功')
      emit('login-success', data.user)
    }
  } catch (err) {
    ElMessage.error('登录过程中发生错误')
    console.error('登录错误:', err)
  } finally {
    loading.value = false
  }
}

// 切换到注册模式
const switchToRegister = () => {
  isRegisterMode.value = true
  // 清空邀请码
  form.value.inviteCode = ''
}

// 切换到登录模式
const switchToLogin = () => {
  isRegisterMode.value = false
  // 清空邀请码
  form.value.inviteCode = ''
}

// 注册
const signUp = async () => {
  if (!formRef.value) return
  
  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return
  
  // 邀请制模式下验证邀请码
  if (registrationMode === 'invite') {
    if (!form.value.inviteCode) {
      ElMessage.error('请输入邀请码')
      return
    }
    if (form.value.inviteCode !== configuredInviteCode) {
      ElMessage.error('邀请码错误')
      return
    }
  }
  
  loading.value = true
  
  try {
    const { data, error } = await supabase.auth.signUp({
      email: form.value.email,
      password: form.value.password
    })
    
    if (error) {
      ElMessage.error(`注册失败: ${error.message}`)
    } else {
      ElMessage.success('注册成功，请检查邮箱确认')
      if (data.user) {
        emit('login-success', data.user)
      }
    }
  } catch (err) {
    ElMessage.error('注册过程中发生错误')
    console.error('注册错误:', err)
  } finally {
    loading.value = false
  }
}
</script>

<style scoped>
/* 对话框样式覆盖 */
:deep(.el-dialog) {
  border-radius: 20px;
  overflow: hidden;
  box-shadow: 0 20px 60px rgba(0, 0, 0, 0.15);
  backdrop-filter: blur(10px);
}

:deep(.el-dialog__header) {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
  padding: 24px 24px 20px;
  margin: 0;
  border-radius: 20px 20px 0 0;
}

:deep(.el-dialog__title) {
  font-size: 20px;
  font-weight: 600;
  color: white;
}

:deep(.el-dialog__body) {
  padding: 32px 24px 20px;
  background: linear-gradient(135deg, #f8f9ff 0%, #f0f2ff 100%);
}

:deep(.el-dialog__footer) {
  background: linear-gradient(135deg, #f8f9ff 0%, #f0f2ff 100%);
  padding: 20px 24px 24px;
  border-radius: 0 0 20px 20px;
}

/* 表单样式增强 */
:deep(.el-form-item__label) {
  font-weight: 500;
  color: #4a5568;
}

:deep(.el-input__wrapper) {
  border-radius: 12px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
  transition: all 0.3s ease;
}

:deep(.el-input__wrapper:hover) {
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.1);
}

:deep(.el-input__wrapper.is-focus) {
  box-shadow: 0 0 0 2px rgba(102, 126, 234, 0.2);
}

/* 按钮样式增强 */
.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
  flex-wrap: wrap;
}

:deep(.el-button) {
  border-radius: 10px;
  padding: 12px 24px;
  font-weight: 500;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
}

:deep(.el-button--primary) {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  border: none;
}

:deep(.el-button--primary:hover) {
  background: linear-gradient(135deg, #5a6fd8 0%, #6a4190 100%);
  transform: translateY(-2px);
  box-shadow: 0 6px 20px rgba(102, 126, 234, 0.4);
}

:deep(.el-button--success) {
  background: linear-gradient(135deg, #48bb78 0%, #38a169 100%);
  border: none;
}

:deep(.el-button--success:hover) {
  background: linear-gradient(135deg, #38a169 0%, #2f855a 100%);
  transform: translateY(-2px);
  box-shadow: 0 6px 20px rgba(72, 187, 120, 0.4);
}

:deep(.el-button:not(.el-button--primary):not(.el-button--success)) {
  background: white;
  border: 1px solid #e2e8f0;
  color: #4a5568;
}

:deep(.el-button:not(.el-button--primary):not(.el-button--success):hover) {
  background: #f7fafc;
  border-color: #cbd5e0;
  transform: translateY(-1px);
}

/* 响应式设计 */
@media (max-width: 480px) {
  :deep(.el-dialog) {
    margin: 5vh auto;
    width: 90% !important;
  }
  
  .dialog-footer {
    flex-direction: column;
  }
  
  :deep(.el-button) {
    width: 100%;
    margin: 0;
  }
}
</style>