import { defineStore } from 'pinia'
import { computed } from 'vue'
import { usePetStore } from './pet'
import { useRecordStore } from '@/composables/useRecordStore'
import type { BaseRecord } from '@/composables/useRecordStore'
import { MOCK_REMINDERS } from '@/mock/data'

export interface Reminder extends BaseRecord {
  title: string
  due_date: string
  priority: 'low' | 'medium' | 'high'
  is_completed: boolean
  category?: string
  repeat_type?: 'none' | 'daily' | 'weekly' | 'monthly' | 'yearly'
}

export const useRemindersStore = defineStore('reminders', () => {
  const store = useRecordStore<Reminder>({
    type: 'reminder',
    mockData: MOCK_REMINDERS as any,
    idPrefix: 'r',
  })

  // 待办提醒
  const pendingReminders = computed(() =>
    store.currentRecords.value.filter(r => !r.is_completed)
  )

  // 已完成提醒
  const completedReminders = computed(() =>
    store.currentRecords.value.filter(r => r.is_completed)
  )

  // 紧急提醒 (24小时内到期)
  const urgentReminders = computed(() => {
    const now = new Date()
    const tomorrow = new Date(now.getTime() + 24 * 60 * 60 * 1000)
    return pendingReminders.value.filter(r => {
      const due = new Date(r.due_date)
      return due <= tomorrow && due >= now
    })
  })

  // 完成率
  const completionRate = computed(() => {
    const total = store.count.value
    if (total === 0) return 0
    return Math.round((completedReminders.value.length / total) * 100)
  })

  // 切换完成状态
  async function toggleComplete(id: string) {
    const reminder = store.getById(id)
    if (reminder) {
      await store.updateRecord(id, {
        is_completed: !reminder.is_completed,
      } as any)
    }
  }

  return {
    ...store,
    pendingReminders,
    completedReminders,
    urgentReminders,
    completionRate,
    toggleComplete,
  }
})
