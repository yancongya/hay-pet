import { createRouter, createWebHistory } from 'vue-router'

const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/LoginView.vue'),
    meta: { title: '登录', standalone: true }
  },
  {
    path: '/',
    component: () => import('@/components/layout/AppShell.vue'),
    children: [
      { path: '', redirect: '/home' },
      { path: 'home', name: 'Home', component: () => import('@/views/HomeView.vue'), meta: { title: '概览' } },
      { path: 'profile', name: 'Profile', component: () => import('@/views/PetProfileView.vue'), meta: { title: '档案' } },
      { path: 'weight', name: 'Weight', component: () => import('@/views/WeightView.vue'), meta: { title: '体重' } },
      { path: 'events', name: 'Events', component: () => import('@/views/EventsView.vue'), meta: { title: '事件' } },
      { path: 'expenses', name: 'Expenses', component: () => import('@/views/ExpensesView.vue'), meta: { title: '花费' } },
      { path: 'reminders', name: 'Reminders', component: () => import('@/views/RemindersView.vue'), meta: { title: '提醒' } },
      { path: 'photos', name: 'Photos', component: () => import('@/views/PhotosView.vue'), meta: { title: '相册' } },
      { path: 'settings', name: 'Settings', component: () => import('@/views/SettingsView.vue'), meta: { title: '设置' } },
    ]
  },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

router.beforeEach((to, from, next) => {
  next()
})

router.afterEach((to) => {
  const title = to.meta.title as string
  if (title) {
    document.title = `${title} - Hay!Pet`
  }
})

export default router
