/** Compatibility view of the authoritative generated catalog. */
import catalog from './pet-config.generated.json'
export interface ParrotColorOption { value: string; labelKey: string }
export const PARROT_COLORS: Record<string, ParrotColorOption[]> = Object.fromEntries(
  catalog.breeds.filter(b => b.type === 'parrot').map(b => [b.id,
    b.colors.map(value => ({ value, labelKey: `parrot.color.${value}` }))]),
)
export function getColorsForBreed(breed: string): ParrotColorOption[] { return PARROT_COLORS[breed] || [] }
