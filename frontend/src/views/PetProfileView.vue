<script setup lang="ts">
import { onMounted } from 'vue'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined } from '@ant-design/icons-vue'

const petStore = usePetStore()

onMounted(() => {
  petStore.fetchPets()
})
</script>

<template>
  <div>
    <a-page-header title="宠物档案" sub-title="管理您的宠物信息">
      <template #extra>
        <a-button type="primary">
          <PlusOutlined /> 添加宠物
        </a-button>
      </template>
    </a-page-header>

    <a-spin :spinning="petStore.loading">
      <a-empty v-if="!petStore.hasPets" description="暂无宠物">
        <a-button type="primary">添加第一只宠物</a-button>
      </a-empty>

      <a-row v-else :gutter="[16, 16]">
        <a-col v-for="pet in petStore.pets" :key="pet.id" :xs="24" :sm="12" :md="8" :lg="6">
          <a-card hoverable>
            <template #cover>
              <div style="height: 200px; background: #f0f0f0; display: flex; align-items: center; justify-content: center">
                <img v-if="pet.avatar_url" :src="pet.avatar_url" :alt="pet.name" style="max-height: 100%; max-width: 100%" />
                <UserOutlined v-else style="font-size: 64px; color: #bfbfbf" />
              </div>
            </template>
            <a-card-meta :title="pet.name" :description="pet.species || pet.type" />
            <template #actions>
              <span>编辑</span>
              <span>删除</span>
            </template>
          </a-card>
        </a-col>
      </a-row>
    </a-spin>
  </div>
</template>
