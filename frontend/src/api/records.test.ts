import { beforeEach, describe, expect, it, vi } from 'vitest'

const client = vi.hoisted(() => ({
  get: vi.fn(),
  post: vi.fn(),
  delete: vi.fn(),
}))

vi.mock('./client', () => ({ default: client }))

import { expensesApi } from './expenses'
import { weightApi } from './weight'

beforeEach(() => vi.clearAllMocks())

describe('pet-scoped record APIs', () => {
  it('uses the backend pet-scoped weight contract', async () => {
    await weightApi.list('pet-1')
    await weightApi.create({ pet_id: 'pet-1', weight: 43, date: '2026-07-13' })
    await weightApi.delete('pet-1', 'weight-1')

    expect(client.get).toHaveBeenCalledWith('/pets/pet-1/weights')
    expect(client.post).toHaveBeenCalledWith('/pets/pet-1/weights', {
      weight: 43,
      date: '2026-07-13',
    })
    expect(client.delete).toHaveBeenCalledWith('/pets/pet-1/weights/weight-1')
  })

  it('uses the backend pet-scoped expense contract', async () => {
    await expensesApi.list('pet-1')
    await expensesApi.create({
      pet_id: 'pet-1', category: 'food', amount: 98, date: '2026-07-13',
    })
    await expensesApi.delete('pet-1', 'expense-1')

    expect(client.get).toHaveBeenCalledWith('/pets/pet-1/expenses')
    expect(client.post).toHaveBeenCalledWith('/pets/pet-1/expenses', {
      category: 'food',
      amount: 98,
      date: '2026-07-13',
    })
    expect(client.delete).toHaveBeenCalledWith('/pets/pet-1/expenses/expense-1')
  })
})
