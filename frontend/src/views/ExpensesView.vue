<script setup lang="ts">
import { useExpensesStore } from '@/stores/expenses'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined, DeleteOutlined } from '@ant-design/icons-vue'

const expensesStore = useExpensesStore()
const petStore = usePetStore()
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div>
        <h1>花费记录</h1>
        <p>{{ petStore.currentPet?.name || '宠物' }}的花费记录</p>
      </div>
      <a-button type="primary"><PlusOutlined /> 记花费</a-button>
    </div>

    <!-- 统计 -->
    <div class="stats-grid">
      <div class="stat-card">
        <div class="stat-icon stat-icon-expenses">💰</div>
        <div class="stat-content">
          <span class="stat-value">¥{{ expensesStore.totalAmount }}</span>
          <span class="stat-label">总花费</span>
        </div>
      </div>
      <div class="stat-card" v-for="cat in expensesStore.byCategory.value.slice(0, 3)" :key="cat.category">
        <div class="stat-content">
          <span class="stat-value">¥{{ cat.amount }}</span>
          <span class="stat-label">{{ cat.category }}</span>
        </div>
      </div>
    </div>

    <!-- 花费列表 -->
    <a-card title="花费记录">
      <a-table :dataSource="expensesStore.currentRecords" :pagination="{ pageSize: 10 }">
        <a-table-column title="日期" dataIndex="date" key="date" />
        <a-table-column title="分类" dataIndex="category" key="category">
          <template #default="{ record }">
            <a-tag>{{ record.category }}</a-tag>
          </template>
        </a-table-column>
        <a-table-column title="金额" dataIndex="amount" key="amount">
          <template #default="{ record }">
            <span style="font-weight: 600; color: var(--color-error)">¥{{ record.amount }}</span>
          </template>
        </a-table-column>
        <a-table-column title="描述" dataIndex="description" key="description" />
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
.stats-grid { display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px; }
.stat-card { display: flex; align-items: center; gap: 12px; padding: 16px; background: var(--color-bg-elevated); border-radius: 12px; border: 1px solid var(--color-border); }
.stat-icon { width: 44px; height: 44px; border-radius: 12px; display: flex; align-items: center; justify-content: center; font-size: 20px; }
.stat-icon-expenses { background: var(--color-accent-purple-bg); color: var(--color-accent-purple); }
.stat-content { flex: 1; display: flex; flex-direction: column; }
.stat-value { font-size: 18px; font-weight: 600; color: var(--color-text); }
.stat-label { font-size: 12px; color: var(--color-text-secondary); }
@media (max-width: 768px) { .stats-grid { grid-template-columns: repeat(2, 1fr); } }
</style>
