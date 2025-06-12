<template>
  <div id="app">
    <el-container>
      <el-header>
        <h1>🐾 Hay!Pet - 宠物成长记录</h1>
        <div class="user-info" v-if="user">
          <span>欢迎，{{ user.email }}</span>
          <el-button @click="signOut" link>退出登录</el-button>
        </div>
        <div v-else>
          <el-button @click="showLogin = true" type="primary">登录</el-button>
        </div>
      </el-header>
      
      <el-main>
        <!-- 登录对话框 -->
        <Login v-if="showLogin && !user" @login-success="handleLoginSuccess" @close="showLogin = false" />
        
        <!-- 主要内容区域 -->
        <div v-if="user">
          <el-tabs v-model="activeTab">
            <el-tab-pane label="宠物列表" name="list">
              <PetList :pets="pets" @refresh="loadPets" />
            </el-tab-pane>
            <el-tab-pane label="添加宠物" name="add">
              <PetForm @pet-added="handlePetAdded" />
            </el-tab-pane>
          </el-tabs>
        </div>
        
        <!-- 未登录提示 -->
        <div v-else class="welcome">
          <h2>欢迎使用 Hay!Pet</h2>
          <p>记录您宠物的成长点滴</p>
          
          <!-- Supabase配置提示 -->
          <el-alert
            v-if="!isSupabaseConfigured"
            title="配置提示"
            type="warning"
            :closable="false"
            style="margin: 20px 0;"
          >
            <p>请先配置Supabase连接信息：</p>
            <ol style="margin: 10px 0; padding-left: 20px;">
              <li>复制 <code>.env.example</code> 文件为 <code>.env</code></li>
              <li>在 <code>.env</code> 文件中填入您的Supabase项目URL和API密钥</li>
              <li>重新启动开发服务器</li>
            </ol>
            <p>当前运行在模拟模式下，数据不会被保存。</p>
          </el-alert>
          
          <el-button @click="showLogin = true" type="primary" size="large">开始使用</el-button>
        </div>
      </el-main>
    </el-container>
  </div>
</template>

<script setup>
import { ref, onMounted, inject } from 'vue'
import Login from './components/Login.vue'
import PetForm from './components/PetForm.vue'
import PetList from './components/PetList.vue'

const supabase = inject('supabase')
const user = ref(null)
const showLogin = ref(false)
const activeTab = ref('list')
const pets = ref([])

// 检查Supabase是否正确配置
const isSupabaseConfigured = ref(true)
const checkSupabaseConfig = () => {
  const url = import.meta.env.VITE_SUPABASE_URL
  const key = import.meta.env.VITE_SUPABASE_ANON_KEY
  isSupabaseConfigured.value = url && key && 
    url !== 'https://placeholder.supabase.co' && 
    key !== 'placeholder_anon_key' &&
    url.startsWith('https://') && 
    url.includes('.supabase.co')
}

// 检查用户登录状态
const checkUser = async () => {
  const { data: { user: currentUser } } = await supabase.auth.getUser()
  user.value = currentUser
  if (currentUser) {
    loadPets()
  }
}

// 加载宠物列表
const loadPets = async () => {
  if (!user.value) return
  
  const { data, error } = await supabase
    .from('pets')
    .select('*')
    .eq('user_id', user.value.id)
  
  if (error) {
    console.error('加载宠物列表失败:', error)
  } else {
    pets.value = data || []
  }
}

// 处理登录成功
const handleLoginSuccess = (loggedInUser) => {
  user.value = loggedInUser
  showLogin.value = false
  loadPets()
}

// 处理宠物添加成功
const handlePetAdded = () => {
  loadPets()
  activeTab.value = 'list'
}

// 退出登录
const signOut = async () => {
  await supabase.auth.signOut()
  user.value = null
  pets.value = []
}

// 监听认证状态变化
supabase.auth.onAuthStateChange((event, session) => {
  user.value = session?.user || null
  if (user.value) {
    loadPets()
  } else {
    pets.value = []
  }
})

onMounted(() => {
  checkSupabaseConfig()
  checkUser()
})
</script>

<style scoped>
#app {
  min-height: 100vh;
}

.el-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  background-color: #409eff;
  color: white;
}

.el-header h1 {
  margin: 0;
  font-size: 24px;
}

.user-info {
  display: flex;
  align-items: center;
  gap: 10px;
}

.welcome {
  text-align: center;
  padding: 50px;
}

.welcome h2 {
  color: #409eff;
  margin-bottom: 20px;
}
</style>