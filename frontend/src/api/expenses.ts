import client from './client'

export interface ExpenseRecord {
  id: string
  pet_id: string
  category: string
  amount: number
  date: string
  description?: string
  created_at: string
}

export interface CreateExpenseRequest {
  pet_id: string
  category: string
  amount: number
  date: string
  description?: string
}

export const expensesApi = {
  list(petId: string): Promise<ExpenseRecord[]> {
    return client.get(`/expenses?pet_id=${petId}`)
  },

  create(data: CreateExpenseRequest): Promise<ExpenseRecord> {
    return client.post('/expenses', data)
  },

  delete(id: string): Promise<void> {
    return client.delete(`/expenses/${id}`)
  },
}
