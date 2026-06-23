import client from './client'

export interface Reminder {
  id: string
  pet_id: string
  title: string
  notes?: string
  due_date: string
  priority: 'low' | 'medium' | 'high'
  is_completed: boolean
  created_at: string
}

export interface CreateReminderRequest {
  pet_id: string
  title: string
  notes?: string
  due_date: string
  priority?: 'low' | 'medium' | 'high'
}

export const remindersApi = {
  list(petId: string): Promise<Reminder[]> {
    return client.get(`/reminders?pet_id=${petId}`)
  },

  create(data: CreateReminderRequest): Promise<Reminder> {
    return client.post('/reminders', data)
  },

  update(id: string, data: Partial<Reminder>): Promise<Reminder> {
    return client.patch(`/reminders/${id}`, data)
  },

  delete(id: string): Promise<void> {
    return client.delete(`/reminders/${id}`)
  },
}
