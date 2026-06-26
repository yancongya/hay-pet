import { createRouter, createWebHistory } from 'vue-router'

const routes = [
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/LoginView.vue'),
    meta: { titleKey: 'nav.settings', standalone: true }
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
      { path: 'photos', name: 'Photos', component: () => import('@/views/PhotosView.vue'), meta: { titleKey: 'nav.photos' } },
      { path: 'settings', name: 'Settings', component: () => import('@/views/SettingsView.vue'), meta: { titleKey: 'nav.settings' } },
      { path: 'settings/developer', name: 'DeveloperSettings', component: () => import('@/views/DeveloperSettingsView.vue'), meta: { titleKey: 'nav.developer' } },
      { path: 'settings/devices', name: 'DeviceManagement', component: () => import('@/views/DeviceManagementView.vue'), meta: { titleKey: 'nav.devices' } },
    ]
  },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
})

router.beforeEach((_to, _from, next) => {
  next()
})

router.afterEach((to) => {
  // Title is set by App.vue using i18n
  const titleKey = to.meta.titleKey as string
  if (!titleKey) {
    document.title = 'Hay!Pet'
  }
})

export default router
