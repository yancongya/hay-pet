import client from './client'

export interface ExpenseRecord {
  id: string
  pet_id: string
  category: string
  amount: number
  date: string
  description?: string
  notes?: string
  images?: string[]
  created_at: string
}

export interface CreateExpenseRequest {
  pet_id: string
  category: string
  amount: number
  date: string
  description?: string
  notes?: string
  images?: string[]
}

export type UpdateExpenseRequest = Partial<Omit<CreateExpenseRequest, 'pet_id'>>

export const expensesApi = {
  list(petId: string): Promise<ExpenseRecord[]> {
    return client.get(`/pets/${petId}/expenses`)
  },

  create(data: CreateExpenseRequest): Promise<ExpenseRecord> {
    const { pet_id, ...payload } = data
    return client.post(`/pets/${pet_id}/expenses`, payload)
  },

  update(petId: string, id: string, data: UpdateExpenseRequest): Promise<ExpenseRecord> {
    return client.put(`/pets/${petId}/expenses/${id}`, data)
  },

  delete(petId: string, id: string): Promise<void> {
    return client.delete(`/pets/${petId}/expenses/${id}`)
  },
}
