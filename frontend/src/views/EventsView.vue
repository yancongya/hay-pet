<script setup lang="ts">
import { computed } from 'vue'
import { useEventsStore } from '@/stores/events'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined, DeleteOutlined } from '@ant-design/icons-vue'
import TagChips from '@/components/tags/TagChips.vue'
import { useUserTags } from '@/composables/useUserTags'

const eventsStore = useEventsStore()
const petStore = usePetStore()
const userTags = useUserTags('event')
const eventTypes = computed(() => eventsStore.eventTypes.value)
void userTags.load()
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div>
        <h1>健康事件</h1>
        <p>{{ petStore.currentPet?.name || '宠物' }}的健康记录</p>
      </div>
      <a-button type="primary"><PlusOutlined /> 添加事件</a-button>
    </div>

    <!-- 事件类型统计 -->
    <div class="type-tags">
      <a-tag v-for="type in eventTypes" :key="type.value" :color="type.color">
        {{ type.label }}
      </a-tag>
    </div>

    <!-- 事件列表 -->
    <a-card title="健康事件">
      <a-table :dataSource="eventsStore.currentRecords" :pagination="{ pageSize: 10 }">
        <a-table-column title="日期" dataIndex="date" key="date" />
        <a-table-column title="类型" dataIndex="record_type" key="type">
          <template #default="{ record }">
            <a-tag :color="eventsStore.getTypeColor(record.record_type)">
              {{ eventsStore.getTypeLabel(record.record_type) }}
            </a-tag>
          </template>
        </a-table-column>
        <a-table-column title="标签" key="tags">
          <template #default="{ record }"><TagChips :tags="(record.tag_ids || []).map(userTags.resolve)" /></template>
        </a-table-column>
        <a-table-column title="描述" dataIndex="description" key="description" />
        <a-table-column title="下次到期" dataIndex="next_due_date" key="next_due_date" />
        <a-table-column title="操作" key="action">
          <template #default>
            <a-button type="link" danger size="small"><DeleteOutlined /></a-button>
          </template>
        </a-table-column>
      </a-table>
    </a-card>
  </div>
</template>

<style scoped>
.page { display: flex; flex-direction: column; gap: 24px; }
.page-header { display: flex; align-items: center; justify-content: space-between; }
.page-header h1 { font-size: 24px; font-weight: 600; color: var(--color-text); margin: 0 0 4px 0; }
.page-header p { font-size: 14px; color: var(--color-text-secondary); margin: 0; }
.type-tags { display: flex; flex-wrap: wrap; gap: 8px; }
</style>
