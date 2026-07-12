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

  update(config: PetConfig): Promise<PetConfig> {
    return client.put('/pet-config', { config })
  },
}
