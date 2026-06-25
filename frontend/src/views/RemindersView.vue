<script setup lang="ts">
import { useI18n } from 'vue-i18n'
import { useRemindersStore } from '@/stores/reminders'
import { usePetStore } from '@/stores/pet'
import { PlusOutlined, CheckOutlined, ClockCircleOutlined } from '@ant-design/icons-vue'

const { t } = useI18n()
const remindersStore = useRemindersStore()
const petStore = usePetStore()
</script>

<template>
  <div class="page">
    <div class="page-header">
      <div>
        <h1>{{ t('reminders.title') }}</h1>
        <p>{{ petStore.currentPet?.name || t('common.pet.default') }}{{ t('reminders.subtitle') }}</p>
      </div>
      <a-button type="primary"><PlusOutlined /> {{ t('reminders.action.add') }}</a-button>
    </div>

    <!-- 待办提醒 -->
    <a-card :title="t('reminders.section.pending')">
      <a-empty v-if="remindersStore.pendingReminders.length === 0" :description="t('reminders.empty.noPending')" />
      <div v-else class="reminder-list">
        <div v-for="reminder in remindersStore.pendingReminders" :key="reminder.id" class="reminder-item">
          <a-button type="text" size="small" @click="remindersStore.toggleComplete(reminder.id)">
            <ClockCircleOutlined style="color: var(--color-warning)" />
          </a-button>
          <div class="reminder-content">
            <span class="reminder-title">{{ reminder.title }}</span>
            <span class="reminder-date">{{ reminder.due_date }}</span>
          </div>
          <a-tag :color="reminder.priority === 'high' ? 'red' : reminder.priority === 'medium' ? 'orange' : 'green'">
            {{ reminder.priority === 'high' ? t('common.priority.urgent') : reminder.priority === 'medium' ? t('common.priority.normal') : t('common.priority.low') }}
          </a-tag>
        </div>
      </div>
    </a-card>

    <!-- 已完成提醒 -->
    <a-card :title="t('reminders.section.completed')">
      <a-empty v-if="remindersStore.completedReminders.length === 0" :description="t('reminders.empty.noCompleted')" />
      <div v-else class="reminder-list">
        <div v-for="reminder in remindersStore.completedReminders" :key="reminder.id" class="reminder-item completed">
          <CheckOutlined style="color: var(--color-success)" />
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
.page-header h1 { font-size: 24px; font-weight: 600; color: var(--color-text); margin: 0 0 4px 0; }
.page-header p { font-size: 14px; color: var(--color-text-secondary); margin: 0; }
.reminder-list { display: flex; flex-direction: column; gap: 12px; }
.reminder-item { display: flex; align-items: center; gap: 12px; padding: 12px; background: var(--color-bg); border-radius: 8px; }
.reminder-item.completed { opacity: 0.6; }
.reminder-content { flex: 1; display: flex; flex-direction: column; }
.reminder-title { font-size: 14px; font-weight: 500; color: var(--color-text); }
.reminder-date { font-size: 12px; color: var(--color-text-secondary); }
</style>
