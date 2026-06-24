import { computed } from 'vue'
import { useRecordStore } from '@/composables/useRecordStore'
import type { BaseRecord } from '@/composables/useRecordStore'
import { MOCK_EVENTS, EVENT_TYPES } from '@/mock/data'

export interface EventRecord extends BaseRecord {
  record_type: string
  description: string
  next_due_date?: string
}

export interface EventType {
  value: string
  label: string
  color: string
  icon: string
  is_system: boolean
}

export const useEventsStore = () => {
  const store = useRecordStore<EventRecord>({
    type: 'event',
    mockData: MOCK_EVENTS as any,
    idPrefix: 'e',
  })

  // 事件类型列表
  const eventTypes = computed<EventType[]>(() => {
    return EVENT_TYPES.map(t => ({
      ...t,
      is_system: true,
    }))
  })

  // 获取类型标签
  function getTypeLabel(value: string): string {
    return EVENT_TYPES.find(t => t.value === value)?.label || value
  }

  // 获取类型颜色
  function getTypeColor(value: string): string {
    return EVENT_TYPES.find(t => t.value === value)?.color || '#909399'
  }

  // 获取类型图标
  function getTypeIcon(value: string): string {
    return EVENT_TYPES.find(t => t.value === value)?.icon || '📋'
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

  return {
    ...store,
    eventTypes,
    byType,
    getTypeLabel,
    getTypeColor,
    getTypeIcon,
  }
}
