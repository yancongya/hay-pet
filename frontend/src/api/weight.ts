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
    return client.get(`/weight?pet_id=${petId}`)
  },

  create(data: CreateWeightRequest): Promise<WeightRecord> {
    return client.post('/weight', data)
  },

  delete(id: string): Promise<void> {
    return client.delete(`/weight/${id}`)
  },
}
