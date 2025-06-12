<template>
  <div id="app">
    <el-container style="height: 100vh;">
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
      <el-container>
        <el-aside width="250px" class="sidebar">
          <SidebarMenu v-if="user" />
        </el-aside>
        <el-main class="main-content">
          <!-- 登录对话框 -->
          <Login v-if="showLogin && !user" @login-success="handleLoginSuccess" @close="showLogin = false" />
          
          <!-- 主要内容区域 -->
          <div v-if="user">
            <router-view></router-view> <!-- 路由出口 -->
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
    </el-container>
  </div>
</template>

<script setup>
import { ref, onMounted, inject } from 'vue'
import Login from './components/Login.vue'
import SidebarMenu from './components/SidebarMenu.vue';

const supabase = inject('supabase')
const user = ref(null)
const showLogin = ref(false)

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
  // 移除旧的 loadPets() 调用，因为宠物数据将由各视图组件自行加载
}

// 处理登录成功
const handleLoginSuccess = (loggedInUser) => {
  user.value = loggedInUser
  showLogin.value = false
  // 移除旧的 loadPets() 调用
}

// 退出登录
const signOut = async () => {
  await supabase.auth.signOut()
  user.value = null
  // 可以在这里添加路由跳转到登录页或首页的逻辑
}

// 监听认证状态变化
supabase.auth.onAuthStateChange((event, session) => {
  user.value = session?.user || null
  // 移除旧的 loadPets() 调用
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

.el-container {
  height: 100vh; /* 使容器占满整个视口高度 */
}

.el-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  background-color: #409eff;
  color: white;
  flex-shrink: 0; /* 防止header在内容过多时被压缩 */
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

.sidebar {
  /* width: 250px; 已在 el-aside 上设置 */
  border-right: 1px solid #e6e6e6;
  background-color: #f4f6f8; /* 给侧边栏一个背景色以区分 */
  display: flex;
  flex-direction: column;
}

.main-content {
  padding: 20px;
  overflow-y: auto; /* 如果内容超出，允许滚动 */
}
</style>