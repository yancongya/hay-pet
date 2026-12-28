import type { Pet } from '@/api/pets'

type AcquisitionPet = Pick<Pet, 'acquisition_price' | 'contract_date'>
export function acquisitionDate(pet?: AcquisitionPet | null): Date | null {
  const text = pet?.contract_date
  if (!text || !/^\d{4}-\d{2}-\d{2}$/.test(text)) return null
  const [year, month, day] = text.split('-').map(Number)
  const date = new Date(year, month - 1, day)
  return date.getFullYear() === year && date.getMonth() === month - 1 && date.getDate() === day ? date : null
}
export function acquisitionExpense(pet?: AcquisitionPet | null, period?: {start: Date; end: Date}): number | null {
  const value = pet?.acquisition_price
  if (typeof value !== 'number' || !Number.isFinite(value) || value < 0 || value > 999999999 || Math.abs(value*100 - Math.round(value*100)) > 0.0001) return null
  if (!period) return value
  const date = acquisitionDate(pet)
  return date && date >= period.start && date < period.end ? value : null
}
