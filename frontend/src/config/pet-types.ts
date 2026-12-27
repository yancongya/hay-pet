/** Compatibility adapters for the generated public catalog, not another source. */
import catalog from './pet-config.generated.json'

export interface PetTypeOption { value: string; labelKey: string; icon: string }
export interface ParrotBreedOption { value: string; labelKey: string; size: 'small' | 'medium' | 'large' }
const camel = (id: string) => id.replace(/_([a-z])/g, (_, c: string) => c.toUpperCase())
export const DEFAULT_PET_TYPE = 'parrot'
export const PET_TYPES: PetTypeOption[] = catalog.types.filter(item => item.enabled !== false)
  .map(item => ({ value: item.id, labelKey: `pet.type.${item.id}`, icon: item.icon }))
export const PARROT_BREEDS: ParrotBreedOption[] = catalog.breeds
  .filter(item => item.type === 'parrot' && item.enabled !== false)
  .map(item => ({ value: item.id, labelKey: `parrot.breed.${camel(item.id)}`, size: (item.size || 'small') as ParrotBreedOption['size'] }))
export const PARROT_BREEDS_BY_SIZE = {
  small: PARROT_BREEDS.filter(b => b.size === 'small'),
  medium: PARROT_BREEDS.filter(b => b.size === 'medium'),
  large: PARROT_BREEDS.filter(b => b.size === 'large'),
}
export const OTHER_PET_BREEDS: Record<string, string[]> = Object.fromEntries(
  catalog.types.filter(type => type.id !== 'parrot').map(type => [type.id,
    catalog.breeds.filter(b => b.type === type.id && b.enabled !== false).map(b => b.label)]),
)
export function getBreedsForType(type: string): Array<{ value: string; label: string }> {
  return catalog.breeds.filter(b => b.type === type && b.enabled !== false)
    .map(b => ({ value: b.id, label: b.label }))
}
export function isParrotType(type: string): boolean { return type === 'parrot' }
