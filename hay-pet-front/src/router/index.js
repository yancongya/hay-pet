import { createRouter, createWebHistory } from 'vue-router';
import HomeView from '../views/HomeView.vue';
import PetProfileView from '../views/PetProfileView.vue';
import HealthRecordsView from '../views/HealthRecordsView.vue';
import PhotoAlbumView from '../views/PhotoAlbumView.vue';
import RemindersView from '../views/RemindersView.vue';
import WeightTrackingView from '../views/WeightTrackingView.vue'; // 新增
// import ExpenseTrackingView from '../views/ExpenseTrackingView.vue'; // 暂时移除
// import SettingsView from '../views/SettingsView.vue'; // 暂时移除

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
  // {
  //   path: '/expense-tracking',
  //   name: 'ExpenseTracking',
  //   component: ExpenseTrackingView,
  // },
  // {
  //   path: '/settings',
  //   name: 'Settings',
  //   component: SettingsView,
  // },
];

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes,
});

export default router;