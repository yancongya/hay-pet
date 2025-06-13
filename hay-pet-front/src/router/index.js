import { createRouter, createWebHistory } from 'vue-router';
import HomeView from '../views/HomeView.vue';
import PetProfileView from '../views/PetProfileView.vue';
import HealthRecordsView from '../views/HealthRecordsView.vue';
import PhotoAlbumView from '../views/PhotoAlbumView.vue';
import RemindersView from '../views/RemindersView.vue';
import WeightTrackingView from '../views/WeightTrackingView.vue'; // 新增
// import ExpenseTrackingView from '../views/ExpenseTrackingView.vue'; // 暂时移除
import SettingsView from '../views/SettingsView.vue';

const routes = [
  {
    path: '/',
    name: 'Home',
    component: HomeView,
  },
  {
    path: '/pet-profile/:petId',
    name: 'PetProfile',
    component: PetProfileView,
  },
  {
    path: '/health-records',
    name: 'HealthRecords',
    component: HealthRecordsView,
  },
  {
    path: '/photo-album',
    name: 'PhotoAlbum',
    component: PhotoAlbumView,
  },
  {
    path: '/reminders',
    name: 'Reminders',
    component: RemindersView,
  },
  {
    path: '/weight-tracking', // 新增路由
    name: 'WeightTracking',
    component: WeightTrackingView,
  },
  {
    path: '/expense-tracking',
    name: 'ExpenseTracking',
    component: () => import('../views/ExpenseTrackingView.vue')
  },
  {
    path: '/settings',
    name: 'Settings',
    component: SettingsView,
  },
];

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes,
  // 确保URL参数正确编码
  parseQuery(query) {
    const result = {}
    for (const [key, value] of new URLSearchParams(query)) {
      try {
        // 尝试解码URL编码的中文字符
        result[key] = decodeURIComponent(value)
      } catch (e) {
        // 如果解码失败，使用原始值
        result[key] = value
      }
    }
    return result
  },
  stringifyQuery(query) {
    const params = new URLSearchParams()
    for (const [key, value] of Object.entries(query)) {
      if (value != null) {
        // 确保中文字符正确编码
        params.append(key, encodeURIComponent(String(value)))
      }
    }
    return params.toString()
  }
});

// 路由守卫：处理路径参数中的中文字符
router.beforeEach((to, from, next) => {
  // 对于宠物档案路由，现在支持名称参数，不需要强制重定向
  if (to.params.petId && to.name === 'PetProfile') {
    try {
      const decoded = decodeURIComponent(to.params.petId);
      console.log('路由守卫检查宠物参数:', {
        原始参数: to.params.petId,
        解码后: decoded,
        路由名称: to.name
      });
    } catch (error) {
      console.error('路由参数解码失败:', error);
    }
  }
  next();
});

export default router;