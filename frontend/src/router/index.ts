import { createRouter, createWebHistory } from 'vue-router'

const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/LoginView.vue'),
    meta: { requiresAuth: false, title: '登录' }
  },
  {
    path: '/',
    name: 'Home',
    component: () => import('@/views/HomeView.vue'),
    meta: { requiresAuth: true, title: '首页' }
  },
  {
    path: '/pets',
    name: 'Pets',
    component: () => import('@/views/PetProfileView.vue'),
    meta: { requiresAuth: true, title: '宠物档案' }
  },
  {
    path: '/weight',
    name: 'Weight',
    component: () => import('@/views/WeightTrackingView.vue'),
    meta: { requiresAuth: true, title: '体重追踪' }
  },
  {
    path: '/events',
    name: 'Events',
    component: () => import('@/views/EventRecordsView.vue'),
    meta: { requiresAuth: true, title: '健康事件' }
  },
  {
    path: '/expenses',
    name: 'Expenses',
    component: () => import('@/views/ExpenseTrackingView.vue'),
    meta: { requiresAuth: true, title: '花费记录' }
  },
  {
    path: '/reminders',
    name: 'Reminders',
    component: () => import('@/views/RemindersView.vue'),
    meta: { requiresAuth: true, title: '提醒事项' }
  },
  {
    path: '/photos',
    name: 'Photos',
    component: () => import('@/views/PhotoAlbumView.vue'),
    meta: { requiresAuth: true, title: '照片相册' }
  },
  {
    path: '/settings',
    name: 'Settings',
    component: () => import('@/views/SettingsView.vue'),
    meta: { requiresAuth: true, title: '设置' }
  },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

// 路由守卫
router.beforeEach((to, from, next) => {
  const token = localStorage.getItem('access_token')
  
  if (to.meta.requiresAuth && !token) {
    next('/login')
  } else if (to.path === '/login' && token) {
    next('/')
  } else {
    next()
  }
})

// 路由后置守卫 - 更新页面标题
router.afterEach((to) => {
  const title = to.meta.title as string
  if (title) {
    document.title = `${title} - Hay!Pet`
  }
})

export default router
