import client from './client'

export interface EventRecord {
  id: string
  pet_id: string
  date: string
  record_type: string
  description?: string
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
  next_due_date?: string
  tag_ids?: string[]
}

export const eventsApi = {
  list(petId: string): Promise<EventRecord[]> {
    return client.get(`/pets/${petId}/events`)
  },

  create(data: CreateEventRequest): Promise<EventRecord> {
    const { pet_id, ...payload } = data
    return client.post(`/pets/${pet_id}/events`, payload)
  },

  delete(petId: string, id: string): Promise<void> {
    return client.delete(`/pets/${petId}/events/${id}`)
  },

  getTypes(): Promise<RecordType[]> {
    return client.get('/record-types')
  },
}
