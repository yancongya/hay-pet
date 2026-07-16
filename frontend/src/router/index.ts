import { createRouter, createWebHistory } from 'vue-router'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'

const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/LoginView.vue'),
    meta: { titleKey: 'nav.settings', standalone: true }
  },
  {
    path: '/annual-report',
    name: 'AnnualReport',
    component: () => import('@/views/AnnualReportView.vue'),
    meta: { titleKey: 'report.title', standalone: true }
  },
  {
    path: '/reports/:type(weight|expense|event)',
    name: 'ReportDetail',
    component: () => import('@/views/ReportDetailView.vue'),
    meta: { titleKey: 'report.title', standalone: true }
  },
  {
    path: '/',
    component: () => import('@/components/layout/AppShell.vue'),
    children: [
      { path: '', redirect: '/home' },
      { path: 'home', name: 'Home', component: () => import('@/views/HomeView.vue'), meta: { titleKey: 'nav.home' } },
      { path: 'profile', name: 'Profile', component: () => import('@/views/PetProfileView.vue'), meta: { titleKey: 'nav.profile' } },
      { path: 'details', name: 'Details', component: () => import('@/views/DetailsView.vue'), meta: { titleKey: 'nav.details' } },
      { path: 'insights', name: 'Insights', component: () => import('@/views/InsightsView.vue'), meta: { titleKey: 'nav.insights' } },
      { path: 'online-lessons', name: 'OnlineLessons', component: () => import('@/views/OnlineLessonsView.vue'), meta: { titleKey: 'nav.onlineLessons' } },
      { path: 'photos', name: 'Photos', component: () => import('@/views/PhotosView.vue'), meta: { titleKey: 'nav.photos' } },
      { path: 'ai', name: 'AiAssistant', component: () => import('@/views/AiAssistantView.vue'), meta: { titleKey: 'ai.title' } },
      { path: 'settings', name: 'Settings', component: () => import('@/views/SettingsView.vue'), meta: { titleKey: 'nav.settings' } },
      { path: 'settings/developer', name: 'DeveloperSettings', component: () => import('@/views/DeveloperSettingsView.vue'), meta: { titleKey: 'nav.developer' } },
      { path: 'settings/data', name: 'DataManagement', component: () => import('@/views/DataManagementView.vue'), meta: { titleKey: 'settings.section.data' } },
      { path: 'settings/backup', name: 'BackupManagement', component: () => import('@/views/BackupView.vue'), meta: { titleKey: 'settings.backup.title' } },
      { path: 'settings/ai', name: 'AISettings', component: () => import('@/views/AISettingsView.vue'), meta: { titleKey: 'settings.section.ai' } },
      { path: 'settings/pet-config', name: 'PetConfigManagement', component: () => import('@/views/PetConfigManagementView.vue'), meta: { titleKey: 'settings.petConfig.title' } },
      { path: 'settings/devices', name: 'DeviceManagement', component: () => import('@/views/DeviceManagementView.vue'), meta: { titleKey: 'nav.devices' } },
      { path: 'settings/logs', name: 'LogCenter', component: () => import('@/views/LogCenterView.vue'), meta: { titleKey: 'nav.settings' } },
      { path: 'settings/members', name: 'MemberManagement', component: () => import('@/views/MemberManagementView.vue'), meta: { titleKey: 'account.memberManagement' } },
    ]
  },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

// 加载数据标记，避免重复加载
let dataLoaded = false

router.beforeEach(async (to, _from, next) => {
  const authStore = useAuthStore()

  // 未登录且非独立页面 → 跳转登录
  if (!authStore.isLoggedIn && !to.meta.standalone) {
    next('/login')
    return
  }

  // 已登录且访问登录页 → 跳转首页
  if (authStore.isLoggedIn && to.name === 'Login') {
    next('/')
    return
  }

  // 已登录且是真实模式 → 加载数据（仅首次）
  if (authStore.isReal && !dataLoaded) {
    dataLoaded = true
    try {
      const petStore = usePetStore()
      await petStore.refreshPets()
      await Promise.all([
        useWeightStore().fetchRecords(),
        useExpensesStore().fetchRecords(),
        useEventsStore().fetchRecords(),
      ])
    } catch (error) {
      dataLoaded = false
      console.error('Failed to initialize real account data', error)
    }
  }

  // 登出后重置标记
  if (!authStore.isLoggedIn) {
    dataLoaded = false
  }

  next()
})

router.afterEach((to) => {
  const titleKey = to.meta.titleKey as string
  if (!titleKey) {
    document.title = 'Hay!Pet'
  }
})

export default router
