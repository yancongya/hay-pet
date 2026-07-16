import client from './client'

export interface Pet {
  id: string
  name: string
  type: string
  species?: string
  color?: string
  gender: 'male' | 'female' | 'unknown'
  birth_date?: string
  contract_date?: string
  band_number?: string
  birthplace?: string
  breeder?: string
  avatar_url?: string
  cover_url?: string
  notes?: string
  personality_tags?: string[]
  habit_tags?: string[]
  neutered?: boolean | null
  allergies?: string
  medical_history?: string
  created_at: string
  updated_at: string
}

export interface CreatePetRequest {
  name: string
  type: string
  species?: string
  color?: string
  gender?: 'male' | 'female' | 'unknown'
  birth_date?: string
  contract_date?: string
  band_number?: string
  birthplace?: string
  breeder?: string
  avatar_url?: string
  cover_url?: string
  notes?: string
  personality_tags?: string[]
  habit_tags?: string[]
  neutered?: boolean | null
  allergies?: string
  medical_history?: string
}

export interface UpdatePetRequest {
  name?: string
  type?: string
  species?: string
  color?: string
  gender?: 'male' | 'female' | 'unknown'
  birth_date?: string
  contract_date?: string
  band_number?: string
  birthplace?: string
  breeder?: string
  avatar_url?: string
  cover_url?: string
  notes?: string
  personality_tags?: string[]
  habit_tags?: string[]
  neutered?: boolean | null
  allergies?: string
  medical_history?: string
}

export const petsApi = {
  list(): Promise<Pet[]> {
    return client.get('/pets')
  },

  get(id: string): Promise<Pet> {
    return client.get(`/pets/${id}`)
  },

  create(data: CreatePetRequest): Promise<Pet> {
    return client.post('/pets', data)
  },

  update(id: string, data: UpdatePetRequest): Promise<Pet> {
    return client.patch(`/pets/${id}`, data)
  },

  delete(id: string): Promise<void> {
    return client.delete(`/pets/${id}`)
  },
}
