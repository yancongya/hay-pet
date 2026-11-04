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

interface AccountBootstrap {
  token: string | null
  userId: string | undefined
  mode: ReturnType<typeof useAuthStore>['authMode']
  generation: number
  loaded: boolean
  pending: Promise<void> | null
}

const accountBootstraps = new WeakMap<ReturnType<typeof useAuthStore>, AccountBootstrap>()

function getAccountBootstrap(auth: ReturnType<typeof useAuthStore>): AccountBootstrap {
  const existing = accountBootstraps.get(auth)
  if (existing) return existing
  const state: AccountBootstrap = {
    token: auth.token, userId: auth.user?.id, mode: auth.authMode,
    generation: 0, loaded: false, pending: null,
  }
  accountBootstraps.set(auth, state)
  // Subscribe before any guard redirect so even a same-token logout/login invalidates it.
  auth.$subscribe((_mutation, account) => {
    if (state.token === account.token && state.userId === account.user?.id && state.mode === account.authMode) return
    state.token = account.token
    state.userId = account.user?.id
    state.mode = account.authMode
    state.generation++
    state.loaded = false
    state.pending = null
  }, { flush: 'sync', detached: true })
  return state
}

function loadAccountData(auth: ReturnType<typeof useAuthStore>, state: AccountBootstrap): Promise<void> {
  if (state.pending) return state.pending
  const generation = state.generation
  const token = auth.token
  const isCurrent = () => generation === state.generation && auth.isReal &&
    token === auth.token && token === localStorage.getItem('access_token')
  const pending = (async () => {
    const petStore = usePetStore()
    const refreshed = await petStore.refreshPets()
    if (!isCurrent()) return
    if (petStore.error) throw new Error(petStore.error)
    if (!refreshed) return
    if (petStore.activePetId) {
      const stores = [useWeightStore(), useExpensesStore(), useEventsStore()]
      await Promise.all(stores.map(async store => {
        await store.fetchRecords()
        if (isCurrent() && store.error.value) throw new Error(store.error.value)
      }))
    }
    if (isCurrent()) state.loaded = true
  })().catch(error => {
    if (isCurrent()) console.error('Failed to initialize real account data', error)
  }).finally(() => {
    if (state.pending === pending) state.pending = null
  })
  state.pending = pending
  return pending
}

router.beforeEach(async (to, _from, next) => {
  const authStore = useAuthStore()
  const bootstrap = getAccountBootstrap(authStore)

  while (true) {
    if (authStore.isReal && authStore.isLoggedIn && authStore.token !== localStorage.getItem('access_token')) {
      next(false)
      return
    }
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

    if (authStore.isReal && authStore.isLoggedIn && !bootstrap.loaded) {
      const generation = bootstrap.generation
      await loadAccountData(authStore, bootstrap)
      // Re-evaluate access and bootstrap when getMe/login/logout changed the session.
      if (generation !== bootstrap.generation || authStore.token !== localStorage.getItem('access_token')) continue
    }

    next()
    return
  }
})

router.afterEach((to) => {
  const titleKey = to.meta.titleKey as string
  if (!titleKey) {
    document.title = 'Hay!Pet'
  }
})

export default router
