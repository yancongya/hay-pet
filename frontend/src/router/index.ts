import { createRouter, createWebHistory } from 'vue-router'

const routes = [
  {
    path: '/',
    name: 'Home',
    component: () => import('@/views/HomeView.vue'),
    meta: { title: '首页' }
  },
  {
    path: '/pet/:id',
    name: 'PetDashboard',
    component: () => import('@/views/PetDashboard.vue'),
    meta: { title: '宠物详情' }
  },
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/LoginView.vue'),
    meta: { title: '登录' }
  },
  {
    path: '/settings',
    name: 'Settings',
    component: () => import('@/views/SettingsView.vue'),
    meta: { title: '设置' }
  },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

// 路由守卫 - 暂时关闭认证检查
router.beforeEach((to, from, next) => {
  next()
})

// 路由后置守卫 - 更新页面标题
router.afterEach((to) => {
  const title = to.meta.title as string
  if (title) {
    document.title = `${title} - Hay!Pet`
  }
})

export default router
