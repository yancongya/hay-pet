<script setup lang="ts">
import { computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import {
  HomeOutlined,
  UserOutlined,
  LineChartOutlined,
  CalendarOutlined,
  DollarOutlined,
  BellOutlined,
  PictureOutlined,
  SettingOutlined,
} from '@ant-design/icons-vue'

const route = useRoute()
const router = useRouter()

const menuItems = [
  { key: '/', icon: HomeOutlined, label: '首页' },
  { key: '/pets', icon: UserOutlined, label: '宠物档案' },
  { key: '/weight', icon: LineChartOutlined, label: '体重追踪' },
  { key: '/events', icon: CalendarOutlined, label: '健康事件' },
  { key: '/expenses', icon: DollarOutlined, label: '花费记录' },
  { key: '/reminders', icon: BellOutlined, label: '提醒事项' },
  { key: '/photos', icon: PictureOutlined, label: '照片相册' },
  { key: '/settings', icon: SettingOutlined, label: '设置' },
]

const selectedKeys = computed(() => [route.path])

function handleMenuClick({ key }: { key: string }) {
  router.push(key)
}
</script>

<template>
  <a-layout-sider
    :width="240"
    theme="light"
    :style="{
      overflow: 'auto',
      height: '100vh',
      position: 'fixed',
      left: 0,
      top: 0,
      bottom: 0,
      borderRight: '1px solid #f0f0f0',
    }"
  >
    <div class="logo">
      <h2>🐾 Hay!Pet</h2>
    </div>
    <a-menu
      mode="inline"
      :selected-keys="selectedKeys"
      @click="handleMenuClick"
      :style="{ borderRight: 'none' }"
    >
      <a-menu-item v-for="item in menuItems" :key="item.key">
        <component :is="item.icon" />
        <span>{{ item.label }}</span>
      </a-menu-item>
    </a-menu>
  </a-layout-sider>
</template>

<style scoped>
.logo {
  height: 64px;
  display: flex;
  align-items: center;
  justify-content: center;
  border-bottom: 1px solid #f0f0f0;
}

.logo h2 {
  margin: 0;
  font-size: 20px;
  color: var(--color-primary);
}
</style>
