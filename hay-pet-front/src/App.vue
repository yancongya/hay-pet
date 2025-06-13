<template>
  <div id="app">
    <el-container>
      <!-- 顶部导航栏 -->
      <el-header class="top-navigation" style="background: transparent; height: auto; padding: 10px 24px; box-shadow: none;">
        <!-- 左侧：菜单按钮和Logo -->
        <div class="nav-left" style="width: 100%; display: flex; justify-content: center;">
          <div class="logo-container" @click="refreshPage" style="cursor: pointer; user-select: none;">
            <img src="./public/logo.png" alt="Hay!Pet Logo" class="logo-image" />
            <h1 class="app-title" style="font-size: 24px; color: #333; margin: 0 0 0 10px;">Hay!Pet</h1>
          </div>
        </div>
        
        <!-- 中间和右侧元素隐藏，只保留标题logo -->
      </el-header>
      
      <!-- 主要内容区域 -->
      <el-container class="main-container">
        <!-- 可收缩侧边栏 -->
        <el-drawer
          v-model="sidebarVisible"
          :with-header="false"
          direction="ltr"
          size="280px"
          class="sidebar-drawer"
        >
          <SidebarMenu v-if="user" @pet-changed="handlePetChanged" />
        </el-drawer>
        
        <!-- 主内容区 -->
        <el-main class="main-content" :class="{ 'full-width': !sidebarVisible }">
          <!-- 登录对话框 -->
          <Login v-if="showLogin && !user" @login-success="handleLoginSuccess" @close="showLogin = false" />
          
          <!-- 主要内容区域 -->
          <div v-if="user">
            <router-view></router-view> <!-- 路由出口 -->
          </div>
          
          <!-- 未登录欢迎页面 -->
          <div v-else class="welcome-container">
            <div class="welcome-card">
              <!-- 品牌标识 -->
              <div class="brand-section">
                <div class="brand-icon">
                  <div class="paw-icon">🐾</div>
                </div>
                <h1 class="brand-title">Hay!Pet</h1>
                <p class="brand-subtitle">记录您宠物的成长点滴</p>
              </div>
              
              <!-- 主要内容 -->
              <div class="welcome-content">
                <h2 class="welcome-title">欢迎回来！</h2>
                <p class="welcome-description">
                  开始记录您毛茸茸朋友的美好时光<br>
                  健康追踪 · 成长记录 · 美好回忆
                </p>
                
                <!-- 配置提示（如果需要） -->
                <div v-if="!isSupabaseConfigured" class="config-notice">
                  <div class="notice-icon">⚠️</div>
                  <div class="notice-content">
                    <h4>配置提示</h4>
                    <p>请先配置Supabase连接信息以保存数据</p>
                    <details class="config-details">
                      <summary>查看配置步骤</summary>
                      <ol>
                        <li>复制 <code>.env.example</code> 文件为 <code>.env</code></li>
                        <li>在 <code>.env</code> 文件中填入您的Supabase项目信息</li>
                      </ol>
                    </details>
                  </div>
                </div>
                
                <!-- 行动按钮 -->
                <div class="action-section">
                  <el-button 
                    @click="showLogin = true" 
                    type="primary" 
                    size="large"
                    class="start-button"
                  >
                    <span>开始使用</span>
                    <el-icon class="button-icon"><ArrowRight /></el-icon>
                  </el-button>
                </div>
              </div>
              
              <!-- 装饰元素已移除 -->
            </div>
          </div>
        </el-main>
      </el-container>
    </el-container>
    
    <!-- 宠物切换对话框 -->
    <el-dialog v-model="showPetSwitcher" title="切换宠物" width="400px">
      <div class="pet-switcher-dialog">
        <el-scrollbar max-height="300px">
          <div 
            v-for="pet in pets" 
            :key="pet.id" 
            class="pet-option" 
            :class="{ active: currentPetId === pet.id.toString() }"
            @click="selectPet(pet.id)"
          >
            <el-avatar :size="40">{{ pet.name.charAt(0) }}</el-avatar>
            <div class="pet-info">
              <div class="pet-name">{{ pet.name }}</div>
              <div class="pet-type">{{ pet.type || '未设置类型' }}</div>
            </div>
            <el-icon v-if="currentPetId === pet.id.toString()" class="check-icon"><Check /></el-icon>
          </div>
        </el-scrollbar>
        <el-divider />
        <el-button type="primary" @click="openAddPetDialog" style="width: 100%;">
          <el-icon><Plus /></el-icon>
          添加新宠物
        </el-button>
      </div>
    </el-dialog>
  </div>
</template>

<script>
import { ref, onMounted, computed, inject } from 'vue'
import { useRouter } from 'vue-router'
import Login from './components/Login.vue'
import SidebarMenu from './components/SidebarMenu.vue'
import { 
  Menu, 
  ArrowDown, 
  Setting, 
  Switch, 
  Check, 
  Plus,
  ArrowRight 
} from '@element-plus/icons-vue'

export default {
  name: 'App',
  components: {
    SidebarMenu,
    Login
  },
  setup() {
    const router = useRouter()
    const supabase = inject('supabase')
    const user = ref(null)
    const showLogin = ref(false)
    const isSupabaseConfigured = ref(true)
    
    // 新布局相关状态
    const sidebarVisible = ref(false)
    const showPetSwitcher = ref(false)
    const pets = ref([])
    const currentPetId = ref(localStorage.getItem('currentPetId') || '')
    
    // 计算当前宠物信息
    const currentPet = computed(() => {
      if (!currentPetId.value || !pets.value.length) return null
      return pets.value.find(pet => pet.id.toString() === currentPetId.value)
    })

    // 检查Supabase是否正确配置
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
        await fetchPets()
      }
    }
    
    // 获取宠物列表
    const fetchPets = async () => {
      if (!isSupabaseConfigured.value || !user.value) {
        return
      }
      
      try {
        const { data, error } = await supabase
          .from('pets')
          .select('*')
          .eq('user_id', user.value.id)
          .order('created_at', { ascending: true })
        
        if (error) throw error
        pets.value = data || []
        
        // 如果没有选中的宠物且有宠物列表，选择第一个
        if (!currentPetId.value && pets.value.length > 0) {
          currentPetId.value = pets.value[0].id.toString()
          localStorage.setItem('currentPetId', currentPetId.value)
        }
        
        // 触发宠物数据更新事件，通知其他组件
        window.dispatchEvent(new CustomEvent('petsUpdated'))
      } catch (error) {
        console.error('获取宠物列表失败:', error)
      }
    }

    // 切换侧边栏显示状态
    const toggleSidebar = () => {
      sidebarVisible.value = !sidebarVisible.value
    }
    
    // 选择宠物
    const selectPet = (petId) => {
      currentPetId.value = petId.toString()
      localStorage.setItem('currentPetId', currentPetId.value)
      showPetSwitcher.value = false
      // 触发全局事件，通知其他组件宠物已切换
      window.dispatchEvent(new CustomEvent('petChanged', { detail: petId }))
    }
    
    // 处理宠物变更
    const handlePetChanged = (petId) => {
      selectPet(petId)
    }
    
    // 打开添加宠物对话框
    const openAddPetDialog = () => {
      showPetSwitcher.value = false
      // 触发侧边栏的添加宠物功能
      window.dispatchEvent(new CustomEvent('openAddPetDialog'))
      sidebarVisible.value = true
    }

    // 处理登录成功
    const handleLoginSuccess = (loggedInUser) => {
      user.value = loggedInUser
      showLogin.value = false
      fetchPets()
    }

    // 退出登录
    const signOut = async () => {
      await supabase.auth.signOut()
      user.value = null
      pets.value = []
      currentPetId.value = ''
      localStorage.removeItem('currentPetId')
      sidebarVisible.value = false
    }

    // 监听认证状态变化
    supabase.auth.onAuthStateChange((event, session) => {
      user.value = session?.user || null
      if (session?.user) {
        fetchPets()
      } else {
        pets.value = []
        currentPetId.value = ''
        localStorage.removeItem('currentPetId')
      }
    })

    onMounted(() => {
      checkSupabaseConfig()
      checkUser()
      
      // 监听宠物列表更新事件
      window.addEventListener('petsUpdated', fetchPets)
    })
    
    // 刷新页面方法
    const refreshPage = () => {
      window.location.reload()
    }

    return {
      user,
      showLogin,
      isSupabaseConfigured,
      sidebarVisible,
      showPetSwitcher,
      pets,
      currentPetId,
      currentPet,
      toggleSidebar,
      selectPet,
      handlePetChanged,
      openAddPetDialog,
      signOut,
      handleLoginSuccess,
      refreshPage,
      // 图标
      Menu,
      ArrowDown,
      Setting,
      Switch,
      Check,
      Plus
    }
  }
}
</script>

<style scoped>
/* 顶部导航栏样式 */
.top-navigation {
  background: transparent;
  color: #333;
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 0 24px;
  z-index: 1000;
  position: relative;
  overflow: hidden;
}

/* 移除装饰性伪元素 */

.nav-left {
  display: flex;
  align-items: center;
  gap: 16px;
  position: relative;
  z-index: 1;
}

.menu-button {
  background: transparent;
  border: none;
  color: #333;
  transition: all 0.3s ease;
}

.menu-button:hover {
  transform: scale(1.05);
}

.app-title {
  margin: 0;
  font-size: 22px;
  font-weight: 700;
  color: #333;
}

.nav-center {
  flex: 1;
  display: flex;
  justify-content: center;
  position: relative;
  z-index: 1;
}

.current-pet-info {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 8px 12px;
  background: transparent;
  border-radius: 4px;
  cursor: pointer;
  transition: all 0.3s ease;
  border: 1px solid #ddd;
}

.current-pet-info:hover {
  background: rgba(0, 0, 0, 0.05);
  transform: translateY(-1px);
}

.pet-avatar {
  background: #f0f0f0;
  color: #333;
  font-weight: bold;
  border: 1px solid #ddd;
  transition: all 0.3s ease;
}

.current-pet-info:hover .pet-avatar {
  transform: scale(1.05);
}

.pet-name {
  font-weight: 600;
  font-size: 15px;
  color: #333;
}

.dropdown-icon {
  font-size: 14px;
  transition: transform 0.3s ease;
}

.current-pet-info:hover .dropdown-icon {
  transform: rotate(180deg);
}

.nav-right {
  display: flex;
  align-items: center;
  position: relative;
  z-index: 1;
}

.user-dropdown {
  display: flex;
  align-items: center;
  cursor: pointer;
  padding: 8px 12px;
  border-radius: 4px;
  transition: all 0.3s ease;
  color: #333;
}

.user-dropdown:hover {
  background: rgba(0, 0, 0, 0.05);
  transform: translateY(-1px);
}

/* 登录按钮样式简化 */
.nav-right .el-button {
  background: transparent;
  border: 1px solid #333;
  color: #333;
  font-weight: 600;
  padding: 8px 16px;
  border-radius: 4px;
  transition: all 0.3s ease;
}

.nav-right .el-button:hover {
  background: rgba(0, 0, 0, 0.05);
  transform: translateY(-1px);
}

/* 主容器样式 */
.main-container {
  height: calc(100vh - 60px);
  position: relative;
}

/* 侧边栏抽屉样式 */
.sidebar-drawer {
  z-index: 999;
}

.sidebar-drawer :deep(.el-drawer__body) {
  padding: 0;
}

/* 主内容区样式 */
.main-content {
  padding: 0;
  background-color: transparent;
  transition: all 0.3s ease;
  overflow-y: auto;
}

.main-content.full-width {
  width: 100%;
}

/* 简约清新欢迎页面样式 */
.welcome-container {
  min-height: calc(100vh - 60px);
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
  background: linear-gradient(135deg, 
    #f8fafc 0%, 
    #e2e8f0 25%, 
    #cbd5e1 50%, 
    #94a3b8 75%, 
    #64748b 100%);
  background-size: 200% 200%;
  animation: gentleShift 20s ease infinite;
  position: relative;
  overflow: hidden;
}

@keyframes gentleShift {
  0% { background-position: 0% 50%; }
  50% { background-position: 100% 50%; }
  100% { background-position: 0% 50%; }
}

.welcome-card {
  background: rgba(255, 255, 255, 0.9);
  backdrop-filter: blur(10px);
  border-radius: 20px;
  padding: 48px 40px;
  max-width: 480px;
  width: 100%;
  text-align: center;
  box-shadow: 
    0 10px 25px rgba(0, 0, 0, 0.05),
    0 4px 10px rgba(0, 0, 0, 0.03);
  border: 1px solid rgba(255, 255, 255, 0.5);
  position: relative;
  animation: gentleFloat 8s ease-in-out infinite;
  transform-style: preserve-3d;
}

@keyframes gentleFloat {
  0%, 100% { transform: translateY(0px); }
  50% { transform: translateY(-5px); }
}

/* 品牌标识区域 */
.brand-section {
  margin-bottom: 32px;
}

.brand-icon {
  margin-bottom: 16px;
}

.paw-icon {
  font-size: 48px;
  display: inline-block;
  animation: pawBounce 2s ease-in-out infinite;
  filter: drop-shadow(0 4px 8px rgba(0, 0, 0, 0.1));
}

@keyframes pawBounce {
  0%, 100% { transform: scale(1) rotate(0deg); }
  50% { transform: scale(1.1) rotate(5deg); }
}

.brand-title {
  font-size: 36px;
  font-weight: 700;
  background: linear-gradient(135deg, #0ea5e9, #06b6d4);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
  margin: 0 0 8px 0;
  letter-spacing: -0.5px;
}

.brand-subtitle {
  color: #64748b;
  font-size: 16px;
  margin: 0;
  font-weight: 500;
}

/* 欢迎内容区域 */
.welcome-content {
  margin-bottom: 24px;
}

.welcome-title {
  font-size: 28px;
  font-weight: 600;
  color: #374151;
  margin: 0 0 16px 0;
  letter-spacing: -0.3px;
}

.welcome-description {
  color: #64748b;
  font-size: 16px;
  line-height: 1.6;
  margin: 0 0 32px 0;
  font-weight: 400;
}

/* 配置提示样式 */
.config-notice {
  background: linear-gradient(135deg, #fef7ed, #fed7aa);
  border: 1px solid #fb923c;
  border-radius: 12px;
  padding: 20px;
  margin: 24px 0;
  display: flex;
  align-items: flex-start;
  gap: 12px;
  text-align: left;
}

.notice-icon {
  font-size: 20px;
  flex-shrink: 0;
  margin-top: 2px;
}

.notice-content h4 {
  margin: 0 0 8px 0;
  color: #c2410c;
  font-size: 16px;
  font-weight: 600;
}

.notice-content p {
  margin: 0 0 12px 0;
  color: #c2410c;
  font-size: 14px;
}

.config-details {
  margin-top: 8px;
}

.config-details summary {
  color: #c2410c;
  font-size: 14px;
  cursor: pointer;
  font-weight: 500;
  margin-bottom: 8px;
}

.config-details ol {
  margin: 8px 0 0 0;
  padding-left: 20px;
  color: #c2410c;
  font-size: 13px;
}

.config-details code {
  background: rgba(194, 65, 12, 0.1);
  padding: 2px 6px;
  border-radius: 4px;
  font-family: 'Monaco', 'Menlo', monospace;
}

/* 行动按钮区域 */
.action-section {
  margin-top: 32px;
}

.start-button {
  background: linear-gradient(135deg, #0ea5e9, #06b6d4);
  border: none;
  border-radius: 12px;
  padding: 16px 32px;
  font-size: 16px;
  font-weight: 600;
  color: white;
  box-shadow: 
    0 4px 12px rgba(14, 165, 233, 0.2),
    0 2px 6px rgba(14, 165, 233, 0.15);
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  position: relative;
  overflow: hidden;
}

.start-button::before {
  content: '';
  position: absolute;
  top: 0;
  left: -100%;
  width: 100%;
  height: 100%;
  background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.2), transparent);
  transition: left 0.5s;
}

.start-button:hover::before {
  left: 100%;
}

.start-button:hover {
  transform: translateY(-2px) scale(1.02);
  box-shadow: 
    0 6px 16px rgba(14, 165, 233, 0.25),
    0 3px 8px rgba(14, 165, 233, 0.2);
}

.start-button:active {
  transform: translateY(0) scale(0.98);
}

.button-icon {
  margin-left: 8px;
  transition: transform 0.3s ease;
}

.start-button:hover .button-icon {
  transform: translateX(4px);
}

/* Logo样式 */
.logo-container {
  display: flex;
  align-items: center;
  justify-content: center;
}

.logo-image {
  height: 32px;
  width: auto;
  object-fit: contain;
  transition: transform 0.3s ease;
}

.logo-container:hover .logo-image {
  transform: scale(1.05);
}

/* 宠物切换对话框样式 */
.pet-switcher-dialog {
  padding: 10px 0;
}

.pet-option {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  border-radius: 8px;
  cursor: pointer;
  transition: all 0.3s ease;
  margin-bottom: 8px;
}

.pet-option:hover {
  background-color: #f5f7fa;
}

.pet-option.active {
  background-color: #e6f7ff;
  border: 1px solid #91d5ff;
}

.pet-info {
  flex: 1;
}

.pet-name {
  font-weight: 500;
  color: #333;
  margin-bottom: 2px;
}

.pet-type {
  font-size: 12px;
  color: #999;
}

.check-icon {
  color: #1890ff;
  font-size: 16px;
}

.user-info {
  display: flex;
  align-items: center;
  gap: 10px;
}

#app {
  min-height: 100vh;
}

.el-container {
  height: 100vh;
}

.el-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  background-color: #409eff;
  color: white;
  flex-shrink: 0;
}

.el-header h1 {
  margin: 0;
  font-size: 24px;
}

.sidebar {
  border-right: 1px solid #e6e6e6;
  background-color: #f4f6f8;
  display: flex;
  flex-direction: column;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .top-navigation {
    padding: 0 15px;
  }
  
  .nav-center {
    display: none;
  }
  
  .app-title {
    font-size: 18px;
  }
  
  .main-content {
    padding: 15px;
  }
  
  /* 欢迎页面移动端适配 */
  .welcome-container {
    padding: 15px;
    min-height: calc(100vh - 60px);
  }
  
  .welcome-card {
    padding: 32px 24px;
    border-radius: 20px;
    max-width: 100%;
  }
  
  .brand-title {
    font-size: 28px;
  }
  
  .welcome-title {
    font-size: 24px;
  }
  
  .paw-icon {
    font-size: 40px;
  }
  
  .start-button {
    padding: 14px 28px;
    font-size: 15px;
  }
  
  .config-notice {
    padding: 16px;
    margin: 20px 0;
  }
}

@media (max-width: 480px) {
  .nav-left {
    gap: 10px;
  }
  
  .app-title {
    font-size: 16px;
  }
  
  .main-content {
    padding: 10px;
  }
  
  /* 小屏幕欢迎页面优化 */
  .welcome-container {
    padding: 10px;
  }
  
  .welcome-card {
    padding: 24px 20px;
    border-radius: 16px;
  }
  
  .brand-title {
    font-size: 24px;
  }
  
  .welcome-title {
    font-size: 20px;
  }
  
  .welcome-description {
    font-size: 14px;
  }
  
  .brand-subtitle {
    font-size: 14px;
  }
  
  .paw-icon {
    font-size: 36px;
  }
  
  .start-button {
    padding: 12px 24px;
    font-size: 14px;
    width: 100%;
  }
  
  .floating-element {
    font-size: 20px;
  }
}
</style>