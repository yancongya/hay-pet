import client from './client'

export interface PetConfig {
  schema_version: string
  version: number
  updated_at: string
  catalog_revision?: number
  account_override_version?: number
  units: { weight?: string; length?: string; currency?: string }
  types: Array<Record<string, any>>
  age_stages: Array<Record<string, any>>
  breeds: Array<Record<string, any>>
  colors: Array<Record<string, any>>
  record_categories?: Record<string, TaxonomyItem[]>
  avatar_presets: Array<Record<string, any>>
  account_avatar_presets?: AccountAvatarPreset[]
}

export interface AccountAvatarPreset {
  id: string
  name: string
  asset: string
  enabled?: boolean
  sort?: number
}

export interface AccountAvatarPatch {
  expected_version: number
  name?: string
  enabled?: boolean
  sort?: number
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

export interface PetCatalogUpgradePreview {
  current_version: number
  from_catalog_revision: number
  to_catalog_revision: number
  available: boolean
  added: { breeds: string[]; colors: string[]; record_categories?: Record<string, string[]> }
  skipped: Array<{ group?: string; id?: string; reason: string }>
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

  catalogUpgradePreview(): Promise<PetCatalogUpgradePreview> {
    return client.get('/pet-config/catalog-upgrade')
  },
  applyCatalogUpgrade(preview: PetCatalogUpgradePreview): Promise<{ config: PetConfig; summary: PetCatalogUpgradePreview }> {
    return client.post('/pet-config/catalog-upgrade', {
      expected_version: preview.current_version,
      target_catalog_revision: preview.to_catalog_revision,
    })
  },
  patchAccountAvatar(presetId: string, patch: AccountAvatarPatch): Promise<PetConfig> {
    return client.patch(`/pet-config/me/avatars/${encodeURIComponent(presetId)}`, patch)
  },
  update(config: PetConfig, expectedVersion?: number): Promise<PetConfig> {
    return client.put('/pet-config', { config, expected_version: expectedVersion })
  },
}
