<script setup lang="ts">
import { onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { usePetStore } from '@/stores/pet'
import {
  UserOutlined,
  LineChartOutlined,
  CalendarOutlined,
  DollarOutlined,
  BellOutlined,
  PictureOutlined,
} from '@ant-design/icons-vue'

const router = useRouter()
const petStore = usePetStore()

onMounted(() => {
  petStore.fetchPets()
})

const quickLinks = [
  { title: '宠物档案', icon: UserOutlined, path: '/pets', color: '#1677ff' },
  { title: '体重追踪', icon: LineChartOutlined, path: '/weight', color: '#52c41a' },
  { title: '健康事件', icon: CalendarOutlined, path: '/events', color: '#faad14' },
  { title: '花费记录', icon: DollarOutlined, path: '/expenses', color: '#ff4d4f' },
  { title: '提醒事项', icon: BellOutlined, path: '/reminders', color: '#722ed1' },
  { title: '照片相册', icon: PictureOutlined, path: '/photos', color: '#13c2c2' },
]
</script>

<template>
  <div>
    <a-page-header title="首页" sub-title="欢迎使用 Hay!Pet 宠物管理平台" />

    <a-row :gutter="[16, 16]">
      <a-col :span="24">
        <a-card>
          <a-statistic title="我的宠物" :value="petStore.pets.length" suffix="只" />
          <template #extra>
            <a-button type="primary" @click="router.push('/pets')">
              管理宠物
            </a-button>
          </template>
        </a-card>
      </a-col>
    </a-row>

    <a-row :gutter="[16, 16]" style="margin-top: 16px">
      <a-col v-for="link in quickLinks" :key="link.path" :xs="12" :sm="8" :md="4">
        <a-card hoverable @click="router.push(link.path)" style="text-align: center">
          <component :is="link.icon" :style="{ fontSize: '32px', color: link.color }" />
          <p style="margin-top: 8px; margin-bottom: 0">{{ link.title }}</p>
        </a-card>
      </a-col>
    </a-row>
  </div>
</template>
