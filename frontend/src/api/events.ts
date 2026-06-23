import client from './client'

export interface EventRecord {
  id: string
  pet_id: string
  date: string
  record_type: string
  description?: string
  next_due_date?: string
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
  next_due_date?: string
}

export const eventsApi = {
  list(petId: string): Promise<EventRecord[]> {
    return client.get(`/events?pet_id=${petId}`)
  },

  create(data: CreateEventRequest): Promise<EventRecord> {
    return client.post('/events', data)
  },

  delete(id: string): Promise<void> {
    return client.delete(`/events/${id}`)
  },

  getTypes(): Promise<RecordType[]> {
    return client.get('/record-types')
  },
}
