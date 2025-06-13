<template>
  <div id="app">
    <el-container style="height: 100vh;">
      <!-- 顶部导航栏 -->
      <el-header class="top-navigation">
        <!-- 左侧：菜单按钮和Logo -->
        <div class="nav-left">
          <el-button 
            v-if="user" 
            :icon="Menu" 
            @click="toggleSidebar" 
            circle 
            class="menu-button"
          />
          <h1 class="app-title">🐾 Hay!Pet</h1>
        </div>
        
        <!-- 中间：当前宠物信息 -->
        <div class="nav-center" v-if="user && currentPet">
          <div class="current-pet-info" @click="showPetSwitcher = true">
            <el-avatar :size="32" class="pet-avatar">
              {{ currentPet.name.charAt(0) }}
            </el-avatar>
            <span class="pet-name">{{ currentPet.name }}</span>
            <el-icon class="dropdown-icon"><ArrowDown /></el-icon>
          </div>
        </div>
        
        <!-- 右侧：用户信息 -->
        <div class="nav-right">
          <div class="user-info" v-if="user">
            <el-dropdown>
              <span class="user-dropdown">
                {{ user.email }}
                <el-icon class="el-icon--right"><ArrowDown /></el-icon>
              </span>
              <template #dropdown>
                <el-dropdown-menu>
                  <el-dropdown-item @click="$router.push('/settings')">
                    <el-icon><Setting /></el-icon>
                    设置
                  </el-dropdown-item>
                  <el-dropdown-item divided @click="signOut">
                    <el-icon><Switch /></el-icon>
                    退出登录
                  </el-dropdown-item>
                </el-dropdown-menu>
              </template>
            </el-dropdown>
          </div>
          <div v-else>
            <el-button @click="showLogin = true" type="primary">登录</el-button>
          </div>
        </div>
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
              </ol>
              <p>当前运行在模拟模式下，数据不会被保存。</p>
            </el-alert>
            
            <el-button @click="showLogin = true" type="primary" size="large">开始使用</el-button>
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
  Plus 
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
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  color: white;
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 0 20px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
  z-index: 1000;
}

.nav-left {
  display: flex;
  align-items: center;
  gap: 15px;
}

.menu-button {
  background: rgba(255, 255, 255, 0.2);
  border: none;
  color: white;
}

.menu-button:hover {
  background: rgba(255, 255, 255, 0.3);
}

.app-title {
  margin: 0;
  font-size: 20px;
  font-weight: 600;
}

.nav-center {
  flex: 1;
  display: flex;
  justify-content: center;
}

.current-pet-info {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 16px;
  background: rgba(255, 255, 255, 0.15);
  border-radius: 20px;
  cursor: pointer;
  transition: all 0.3s ease;
}

.current-pet-info:hover {
  background: rgba(255, 255, 255, 0.25);
}

.pet-avatar {
  background: rgba(255, 255, 255, 0.3);
  color: white;
  font-weight: bold;
}

.pet-name {
  font-weight: 500;
  font-size: 14px;
}

.dropdown-icon {
  font-size: 12px;
  transition: transform 0.3s ease;
}

.nav-right {
  display: flex;
  align-items: center;
}

.user-dropdown {
  display: flex;
  align-items: center;
  cursor: pointer;
  padding: 8px 12px;
  border-radius: 6px;
  transition: background-color 0.3s ease;
}

.user-dropdown:hover {
  background: rgba(255, 255, 255, 0.1);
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
  padding: 20px;
  background-color: #f8f9fa;
  transition: all 0.3s ease;
  overflow-y: auto;
}

.main-content.full-width {
  width: 100%;
}

/* 欢迎页面样式 */
.welcome {
  text-align: center;
  padding: 80px 20px;
  max-width: 600px;
  margin: 0 auto;
}

.welcome h2 {
  color: #409EFF;
  margin-bottom: 15px;
  font-size: 28px;
  font-weight: 600;
}

.welcome p {
  color: #666;
  margin-bottom: 40px;
  font-size: 16px;
  line-height: 1.6;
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
  
  .welcome {
    padding: 40px 15px;
  }
  
  .welcome h2 {
    font-size: 24px;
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
}
</style>