<template>
  <el-dialog
    v-model="dialogVisible"
    title="用户登录"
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
    </el-form>
    
    <template #footer>
      <div class="dialog-footer">
        <el-button @click="$emit('close')">取消</el-button>
        <el-button type="primary" @click="signIn" :loading="loading">
          登录
        </el-button>
        <el-button @click="signUp" :loading="loading">
          注册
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

const form = ref({
  email: '',
  password: ''
})

const rules = {
  email: [
    { required: true, message: '请输入邮箱', trigger: 'blur' },
    { type: 'email', message: '请输入正确的邮箱格式', trigger: 'blur' }
  ],
  password: [
    { required: true, message: '请输入密码', trigger: 'blur' },
    { min: 6, message: '密码长度至少6位', trigger: 'blur' }
  ]
}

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

// 注册
const signUp = async () => {
  if (!formRef.value) return
  
  const valid = await formRef.value.validate().catch(() => false)
  if (!valid) return
  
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
.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 10px;
}
</style>