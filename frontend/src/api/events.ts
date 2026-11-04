import client from './client'

export interface EventRecord {
  id: string
  pet_id: string
  date: string
  record_type: string
  description: string
  notes?: string
  images?: string[] | string
  metadata?: Record<string, unknown> | string
  event_category?: string
  next_due_date?: string
  tag_ids: string[]
  created_at: string
}

export interface RecordType {
  id: string
  value: string
  label: string
  color: string
  is_system: boolean
}

export interface CreateEventRequest {
  pet_id: string
  date: string
  record_type: string
  description?: string
  notes?: string
  images?: string[]
  metadata?: Record<string, unknown>
  event_category?: string
  recurrence_type?: string
  recurrence_interval?: number
  reminder_time?: string | null
  next_due_date?: string | null
  total_checkins?: number | null
  missed_count?: number | null
  streak?: number | null
  last_checkin_date?: string | null
  parent_task_id?: string | null
  checkin_date?: string | null
  tag_ids?: string[]
}

export type UpdateEventRequest = Partial<Omit<CreateEventRequest, 'pet_id'>>

export const eventsApi = {
  list(petId: string): Promise<EventRecord[]> {
    return client.get(`/pets/${petId}/events`)
  },

  create(data: CreateEventRequest): Promise<EventRecord> {
    const { pet_id, ...payload } = data
    return client.post(`/pets/${pet_id}/events`, payload)
  },

  update(petId: string, id: string, data: UpdateEventRequest): Promise<EventRecord> {
    return client.put(`/pets/${petId}/events/${id}`, data)
  },

  delete(petId: string, id: string): Promise<void> {
    return client.delete(`/pets/${petId}/events/${id}`)
  },

  getTypes(): Promise<RecordType[]> {
    return client.get('/record-types')
  },
}
