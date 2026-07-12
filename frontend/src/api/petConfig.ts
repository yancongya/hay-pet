import client from './client'

export interface PetConfig {
  schema_version: string
  version: number
  updated_at: string
  units: { weight?: string; length?: string; currency?: string }
  types: Array<Record<string, any>>
  age_stages: Array<Record<string, any>>
  breeds: Array<Record<string, any>>
  colors: Array<Record<string, any>>
  record_categories?: Record<string, TaxonomyItem[]>
  avatar_presets: Array<Record<string, any>>
}

export interface TaxonomyItem {
  id: string
  label: string
  icon: string
  color: string
  sort: number
  enabled?: boolean
  aliases?: string[]
  system?: boolean
  fixed?: boolean
}

export const petConfigApi = {
  get(): Promise<PetConfig> {
    return client.get('/pet-config')
  },

  getEffective(): Promise<PetConfig> {
    return client.get('/pet-config/effective')
  },

  history(): Promise<Array<Record<string, any>>> {
    return client.get('/pet-config/history')
  },

  rollback(version: number): Promise<PetConfig> {
    return client.post(`/pet-config/history/${version}/rollback`)
  },

  uploadAvatar(file: File, name: string): Promise<PetConfig> {
    const form = new FormData()
    form.append('file', file)
    form.append('name', name)
    return client.post('/pet-config/avatars', form)
  },

  uploadAccountAvatar(file: File, name: string): Promise<PetConfig> {
    const form = new FormData()
    form.append('file', file)
    form.append('name', name)
    return client.post('/pet-config/me/avatars', form)
  },

  update(config: PetConfig): Promise<PetConfig> {
    return client.put('/pet-config', { config })
  },
}
