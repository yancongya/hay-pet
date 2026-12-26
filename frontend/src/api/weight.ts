import client from './client'

export interface WeightRecord {
  id: string
  pet_id: string
  weight: number
  unit?: 'kg' | 'g' | 'lb'
  date: string
  notes?: string
  images?: string[]
  created_at: string
}

export interface CreateWeightRequest {
  pet_id: string
  weight: number
  unit?: 'kg' | 'g' | 'lb'
  date: string
  notes?: string
  images?: string[]
}

export type UpdateWeightRequest = Partial<Omit<CreateWeightRequest, 'pet_id'>>

export const weightApi = {
  list(petId: string): Promise<WeightRecord[]> {
    return client.get(`/pets/${petId}/weights`)
  },

  create(data: CreateWeightRequest): Promise<WeightRecord> {
    const { pet_id, ...payload } = data
    return client.post(`/pets/${pet_id}/weights`, payload)
  },

  update(petId: string, id: string, data: UpdateWeightRequest): Promise<WeightRecord> {
    return client.put(`/pets/${petId}/weights/${id}`, data)
  },

  delete(petId: string, id: string): Promise<void> {
    return client.delete(`/pets/${petId}/weights/${id}`)
  },
}
