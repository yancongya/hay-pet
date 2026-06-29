<script setup lang="ts">
import { computed } from 'vue'
import { useWeightStore } from '@/stores/weight'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined, ArrowUpOutlined, ArrowDownOutlined, DeleteOutlined } from '@ant-design/icons-vue'

const weightStore = useWeightStore()
const petStore = usePetStore()

const stats = computed(() => {
  const latest = weightStore.latestWeight.value
  const change = weightStore.weightChange.value
  return {
    latest: latest ?? 0,
    change: change?.value ?? 0,
    isUp: change?.isUp ?? false,
    count: weightStore.currentRecords.value.length,
  }
})
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div>
        <h1>体重追踪</h1>
        <p>{{ petStore.currentPet?.name || '宠物' }}的体重记录</p>
      </div>
      <a-button type="primary"><PlusOutlined /> 记录体重</a-button>
    </div>

    <!-- 统计卡片 -->
    <div class="stats-grid">
      <div class="stat-card">
        <div class="stat-icon stat-icon-weight">⚖️</div>
        <div class="stat-content">
          <span class="stat-value">{{ stats.latest }} kg</span>
          <span class="stat-label">最新体重</span>
        </div>
        <div v-if="stats.change !== 0" class="stat-change" :class="{ up: stats.isUp, down: !stats.isUp }">
          <ArrowUpOutlined v-if="stats.isUp" />
          <ArrowDownOutlined v-else />
          {{ Math.abs(stats.change).toFixed(1) }} kg
        </div>
      </div>
      <div class="stat-card">
        <div class="stat-icon stat-icon-info">📊</div>
        <div class="stat-content">
          <span class="stat-value">{{ stats.count }}</span>
          <span class="stat-label">记录次数</span>
        </div>
      </div>
    </div>

    <!-- 体重记录列表 -->
    <a-card title="体重记录">
      <a-table :dataSource="weightStore.currentRecords" :pagination="{ pageSize: 10 }">
        <a-table-column title="日期" dataIndex="date" key="date" />
        <a-table-column title="体重 (kg)" dataIndex="weight" key="weight">
          <template #default="{ record }">
            <span style="font-weight: 600">{{ record.weight }}</span>
          </template>
        </a-table-column>
        <a-table-column title="备注" dataIndex="notes" key="notes" />
        <a-table-column title="操作" key="action">
          <template #default>
            <a-button type="link" danger size="small">
              <DeleteOutlined />
            </a-button>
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

.stats-grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 16px; }
.stat-card { display: flex; align-items: center; gap: 12px; padding: 16px; background: var(--color-bg-elevated); border-radius: 12px; border: 1px solid var(--color-border); }
.stat-icon { width: 44px; height: 44px; border-radius: 12px; display: flex; align-items: center; justify-content: center; font-size: 20px; }
.stat-icon-weight { background: var(--color-success-bg); color: var(--color-success); }
.stat-icon-info { background: var(--color-info-bg); color: var(--color-info); }
.stat-content { flex: 1; display: flex; flex-direction: column; }
.stat-value { font-size: 18px; font-weight: 600; color: var(--color-text); }
.stat-label { font-size: 12px; color: var(--color-text-secondary); }
.stat-change { font-size: 12px; font-weight: 500; }
.stat-change.up { color: var(--color-error); }
.stat-change.down { color: var(--color-success); }

@media (max-width: 768px) { .stats-grid { grid-template-columns: 1fr; } }
</style>
