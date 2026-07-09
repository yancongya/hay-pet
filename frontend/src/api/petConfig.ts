import client from './client'

export interface PetConfig {
  schema_version: string
  version: number
  updated_at: string
  units: Record<string, unknown>
  types: Array<Record<string, any>>
  age_stages: Array<Record<string, any>>
  breeds: Array<Record<string, any>>
  colors: Array<Record<string, any>>
  avatar_presets: Array<Record<string, any>>
}

export const petConfigApi = {
  get(): Promise<PetConfig> {
    return client.get('/pet-config')
  },

  update(config: PetConfig): Promise<PetConfig> {
    return client.put('/pet-config', { config })
  },
}
