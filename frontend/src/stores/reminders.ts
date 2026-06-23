import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { usePetStore } from './pet'
import { MOCK_REMINDERS } from '@/mock/data'

export interface Reminder {
  id: string
  pet_id: string
  title: string
  notes?: string
  due_date: string
  priority: 'low' | 'medium' | 'high'
  is_completed: boolean
}

function isDemoMode(): boolean {
  return !localStorage.getItem('access_token') || localStorage.getItem('access_token') === 'demo-token'
}

export const useRemindersStore = defineStore('reminders', () => {
  const reminders = ref<Reminder[]>([])
  const loading = ref(false)
  const petStore = usePetStore()

  const currentReminders = computed(() => {
    const petId = petStore.activePetId
    if (!petId) return []
    const demoData = (MOCK_REMINDERS[petId] || []).map(r => ({ ...r, pet_id: petId }))
    return isDemoMode() ? demoData : reminders.value.filter(r => r.pet_id === petId)
  })

  const pendingReminders = computed(() => currentReminders.value.filter(r => !r.is_completed))
  const completedReminders = computed(() => currentReminders.value.filter(r => r.is_completed))

  async function toggleComplete(id: string) {
    if (isDemoMode()) {
      const reminder = currentReminders.value.find(r => r.id === id)
      if (reminder) reminder.is_completed = !reminder.is_completed
      return
    }
  }

  return { reminders, currentReminders, pendingReminders, completedReminders, loading, toggleComplete }
})
