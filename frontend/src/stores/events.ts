import { computed } from 'vue'
import { useRecordStore } from '@/composables/useRecordStore'
import type { BaseRecord } from '@/composables/useRecordStore'
import { MOCK_EVENTS } from '@/mock/data'
import { eventsApi } from '@/api/events'
import { usePetStore } from '@/stores/pet'
import { usePetConfig } from '@/composables/usePetConfig'

// 事件分类
export type EventCategory = 'normal' | 'system' | 'checkin_task' | 'checkin_record'

// 循环类型
export type RecurrenceType = 'none' | 'daily' | 'weekly' | 'monthly' | 'yearly'

export interface EventRecord extends BaseRecord {
  record_type: string
  description: string
  next_due_date?: string
  tag_ids?: string[]
  
  // 事件分类
  event_category?: EventCategory
  
  // 打卡任务字段（仅 checkin_task）
  recurrence_type?: RecurrenceType
  recurrence_interval?: number
  reminder_time?: string
  total_checkins?: number
  missed_count?: number
  streak?: number
  last_checkin_date?: string
  
  // 打卡记录字段（仅 checkin_record）
  parent_task_id?: string
  checkin_date?: string
}

export interface EventType {
  value: string
  label: string
  color: string
  icon: string
  is_system: boolean
}

export const useEventsStore = () => {
  const petStore = usePetStore()
  const petConfig = usePetConfig()
  void petConfig.loadPetConfig()

  const store = useRecordStore<EventRecord>({
    type: 'event',
    mockData: MOCK_EVENTS as any,
    idPrefix: 'e',
    api: {
      list: async (petId: string) => await eventsApi.list(petId) as EventRecord[],
      create: async (data: any) => await eventsApi.create(data) as EventRecord,
      delete: (id: string) => {
        const petId = petStore.activePetId
        if (!petId) return Promise.resolve()
        return eventsApi.delete(petId, id)
      },
    },
  })

  // 事件类型列表
  const eventTypes = computed<EventType[]>(() => {
    const items = petConfig.eventTypes.value
    if (!items.length) {
      return [{
        value: 'online_lesson',
        label: '网课',
        color: '#ff9f68',
        icon: 'GraduationCap',
        is_system: true,
      }]
    }
    return items.map(t => ({
      value: t.id,
      label: t.label,
      color: t.color || '#909399',
      icon: t.icon || 'NotebookTabs',
      is_system: t.system === true,
    }))
  })

  // 获取类型标签
  function getTypeLabel(value: string): string {
    return petConfig.getEventTypeLabel(value) || value
  }

  // 获取类型颜色
  function getTypeColor(value: string): string {
    return petConfig.getEventTypeColor(value) || '#909399'
  }

  // 获取类型图标
  function getTypeIcon(value: string): string {
    return petConfig.getEventTypeIcon(value) || 'NotebookTabs'
  }

  // 按类型统计
  const byType = computed(() => {
    const map: Record<string, number> = {}
    store.currentRecords.value.forEach(r => {
      map[r.record_type] = (map[r.record_type] || 0) + 1
    })
    return Object.entries(map)
      .map(([type, count]) => ({ type, count, label: getTypeLabel(type) }))
      .sort((a, b) => b.count - a.count)
  })

  // === 打卡任务相关 ===

  // 打卡任务列表（非记录）
  const checkinTasks = computed(() =>
    store.currentRecords.value.filter(r => r.event_category === 'checkin_task')
  )

  // 待办任务（今天及之前到期）
  const pendingTasks = computed(() => {
    const today = new Date().toISOString().slice(0, 10)
    return checkinTasks.value.filter(t =>
      t.next_due_date && t.next_due_date <= today
    ).sort((a, b) => (a.next_due_date || '').localeCompare(b.next_due_date || ''))
  })

  // 即将到期任务（7天内）
  const upcomingTasks = computed(() => {
    const today = new Date()
    const todayStr = today.toISOString().slice(0, 10)
    const weekLater = new Date(today.getTime() + 7 * 86400000).toISOString().slice(0, 10)
    return checkinTasks.value.filter(t =>
      t.next_due_date && t.next_due_date > todayStr && t.next_due_date <= weekLater
    ).sort((a, b) => (a.next_due_date || '').localeCompare(b.next_due_date || ''))
  })

  // 计算下次执行日期
  function calculateNextDue(task: EventRecord): string {
    const last = task.next_due_date || new Date().toISOString().slice(0, 10)
    const date = new Date(last)
    const interval = task.recurrence_interval || 1
    
    switch (task.recurrence_type) {
      case 'daily': date.setDate(date.getDate() + interval); break
      case 'weekly': date.setDate(date.getDate() + 7 * interval); break
      case 'monthly': date.setMonth(date.getMonth() + interval); break
      case 'yearly': date.setFullYear(date.getFullYear() + interval); break
      default: date.setDate(date.getDate() + 1); break
    }
    return date.toISOString().slice(0, 10)
  }

  // 获取倒计时天数
  function getCountdown(task: EventRecord): number {
    if (!task.next_due_date) return 0
    const today = new Date()
    today.setHours(0, 0, 0, 0)
    const due = new Date(task.next_due_date)
    due.setHours(0, 0, 0, 0)
    return Math.ceil((due.getTime() - today.getTime()) / 86400000)
  }

  // 完成打卡
  async function completeCheckin(taskId: string): Promise<boolean> {
    const task = store.getById(taskId)
    if (!task || task.event_category !== 'checkin_task') return false
    
    const now = new Date()
    const today = now.toISOString().slice(0, 10)
    const checkinNum = (task.total_checkins || 0) + 1
    
    // 1. 创建打卡记录
    await store.addRecord({
      record_type: task.record_type,
      description: `${task.description} - 第${checkinNum}次打卡`,
      date: now.toISOString(),
      event_category: 'checkin_record',
      parent_task_id: taskId,
      checkin_date: today,
      pet_id: task.pet_id,
    } as any)
    
    // 2. 判断是否补卡（today > next_due_date）
    const wasMissed = task.next_due_date ? task.next_due_date < today : false
    
    // 3. 更新任务统计
    await store.updateRecord(taskId, {
      total_checkins: checkinNum,
      missed_count: Math.max(0, (task.missed_count || 0) - (wasMissed ? 1 : 0)),
      streak: (task.streak || 0) + 1,
      last_checkin_date: today,
      next_due_date: calculateNextDue(task),
    })
    
    return true
  }

  // 创建打卡任务
  async function createCheckinTask(data: {
    record_type: string
    description: string
    recurrence_type: RecurrenceType
    recurrence_interval?: number
    reminder_time?: string
    notes?: string
    images?: string[]
  }): Promise<EventRecord | null> {
    const today = new Date().toISOString().slice(0, 10)
    return store.addRecord({
      ...data,
      event_category: 'checkin_task',
      date: today,
      total_checkins: 0,
      missed_count: 0,
      streak: 0,
      next_due_date: today,
      recurrence_interval: data.recurrence_interval || 1,
    } as any)
  }

  return {
    ...store,
    eventTypes,
    byType,
    getTypeLabel,
    getTypeColor,
    getTypeIcon,
    // 打卡任务
    checkinTasks,
    pendingTasks,
    upcomingTasks,
    getCountdown,
    completeCheckin,
    createCheckinTask,
  }
}
