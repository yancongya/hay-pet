<script setup lang="ts">
import { useRemindersStore } from '@/stores/reminders'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined, CheckOutlined, ClockCircleOutlined } from '@ant-design/icons-vue'

const remindersStore = useRemindersStore()
const petStore = usePetStore()
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div>
        <h1>提醒事项</h1>
        <p>{{ petStore.currentPet?.name || '宠物' }}的提醒</p>
      </div>
      <a-button type="primary"><PlusOutlined /> 添加提醒</a-button>
    </div>

    <!-- 待办提醒 -->
    <a-card title="待办提醒">
      <a-empty v-if="remindersStore.pendingReminders.length === 0" description="暂无待办提醒" />
      <div v-else class="reminder-list">
        <div v-for="reminder in remindersStore.pendingReminders" :key="reminder.id" class="reminder-item">
          <a-button type="text" size="small" @click="remindersStore.toggleComplete(reminder.id)">
            <ClockCircleOutlined style="color: #f59e0b" />
          </a-button>
          <div class="reminder-content">
            <span class="reminder-title">{{ reminder.title }}</span>
            <span class="reminder-date">{{ reminder.due_date }}</span>
          </div>
          <a-tag :color="reminder.priority === 'high' ? 'red' : reminder.priority === 'medium' ? 'orange' : 'green'">
            {{ reminder.priority === 'high' ? '紧急' : reminder.priority === 'medium' ? '一般' : '低' }}
          </a-tag>
        </div>
      </div>
    </a-card>

    <!-- 已完成提醒 -->
    <a-card title="已完成">
      <a-empty v-if="remindersStore.completedReminders.length === 0" description="暂无已完成提醒" />
      <div v-else class="reminder-list">
        <div v-for="reminder in remindersStore.completedReminders" :key="reminder.id" class="reminder-item completed">
          <CheckOutlined style="color: #10b981" />
          <span class="reminder-title">{{ reminder.title }}</span>
          <span class="reminder-date">{{ reminder.due_date }}</span>
        </div>
      </div>
    </a-card>
  </div>
</template>

<style scoped>
.page { display: flex; flex-direction: column; gap: 24px; }
.page-header { display: flex; align-items: center; justify-content: space-between; }
.page-header h1 { font-size: 24px; font-weight: 600; color: #1c1917; margin: 0 0 4px 0; }
.page-header p { font-size: 14px; color: #78716c; margin: 0; }
.reminder-list { display: flex; flex-direction: column; gap: 12px; }
.reminder-item { display: flex; align-items: center; gap: 12px; padding: 12px; background: #fafafa; border-radius: 8px; }
.reminder-item.completed { opacity: 0.6; }
.reminder-content { flex: 1; display: flex; flex-direction: column; }
.reminder-title { font-size: 14px; font-weight: 500; color: #1c1917; }
.reminder-date { font-size: 12px; color: #a8a29e; }
</style>
