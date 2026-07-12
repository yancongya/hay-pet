import client from './client'

export interface WeightRecord {
  id: string
  pet_id: string
  weight: number
  date: string
  notes?: string
  created_at: string
}

export interface CreateWeightRequest {
  pet_id: string
  weight: number
  date: string
  notes?: string
}

export const weightApi = {
  list(petId: string): Promise<WeightRecord[]> {
    return client.get(`/pets/${petId}/weights`)
  },

  create(data: CreateWeightRequest): Promise<WeightRecord> {
    const { pet_id, ...payload } = data
    return client.post(`/pets/${pet_id}/weights`, payload)
  },

  delete(petId: string, id: string): Promise<void> {
    return client.delete(`/pets/${petId}/weights/${id}`)
  },
}
