import type { WeightUnit } from '@/stores/settings'

// Keep the exact pound conversion shared with Flutter's weight_units.dart.
function gramsPerUnit(unit: WeightUnit): number {
  return unit === 'kg' ? 1000 : unit === 'lb' ? 453.59237 : 1
}

export function weightToGrams(value: number, unit: WeightUnit): number {
  return value * gramsPerUnit(unit)
}

export function gramsToWeight(grams: number, unit: WeightUnit): number {
  return grams / gramsPerUnit(unit)
}

export function weightLabel(grams: number, unit: WeightUnit): string {
  const value = gramsToWeight(grams, unit)
  return `${Number(value.toFixed(unit === 'g' ? 1 : 5))} ${unit}`
}
