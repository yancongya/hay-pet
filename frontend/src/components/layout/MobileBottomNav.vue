<script setup lang="ts">
import { computed } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import {
  HomeOutlined,
  LineChartOutlined,
  CalendarOutlined,
  PictureOutlined,
  EllipsisOutlined,
} from '@ant-design/icons-vue'

const router = useRouter()
const route = useRoute()
const currentPath = computed(() => route.path)

const tabs = [
  { path: '/home', label: '概览', icon: HomeOutlined },
  { path: '/weight', label: '体重', icon: LineChartOutlined },
  { path: '/events', label: '事件', icon: CalendarOutlined },
  { path: '/photos', label: '相册', icon: PictureOutlined },
  { path: '/more', label: '更多', icon: EllipsisOutlined },
]

function navigateTo(path: string) {
  if (path === '/more') {
    // TODO: 显示更多菜单
    router.push('/settings')
  } else {
    router.push(path)
  }
}
</script>

<template>
  <nav class="bottom-nav">
    <button
      v-for="tab in tabs"
      :key="tab.path"
      class="tab-item"
      :class="{ active: currentPath === tab.path }"
      @click="navigateTo(tab.path)"
    >
      <component :is="tab.icon" class="tab-icon" />
      <span class="tab-label">{{ tab.label }}</span>
    </button>
  </nav>
</template>

<style scoped>
.bottom-nav {
  display: none;
  position: fixed;
  bottom: 0;
  left: 0;
  right: 0;
  z-index: 100;
  background: #fff;
  border-top: 1px solid #f0f0f0;
  padding-bottom: env(safe-area-inset-bottom);
}

.tab-item {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 2px;
  padding: 8px 0;
  border: none;
  background: none;
  cursor: pointer;
  color: #a8a29e;
  transition: color 0.2s ease;
}

.tab-item:hover,
.tab-item.active {
  color: #f59e0b;
}

.tab-icon {
  font-size: 20px;
}

.tab-label {
  font-size: 10px;
  font-weight: 500;
}

@media (max-width: 768px) {
  .bottom-nav {
    display: flex;
  }
}
</style>
