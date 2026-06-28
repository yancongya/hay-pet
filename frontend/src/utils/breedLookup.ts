/**
 * 品种标准查询工具函数
 * 用于查询鹦鹉品种的体重标准、年龄阶段等
 */

import parrotStandards from '@/config/parrot-standards.json'

export type AgeStage = 'baby' | 'juvenile' | 'adult' | 'senior'

export interface WeightRange {
  min: number
  max: number
  average: number
}

export interface BreedInfo {
  nameKey: string
  size: 'small' | 'medium' | 'large'
  lifespan: { min: number; max: number; average: number }
  weight: Record<AgeStage, WeightRange>
  length: { min: number; max: number; average: number }
  dailyFood: { min: number; max: number; unit: string }
  monthlyExpense: { min: number; max: number; average: number; currency: string }
  commonEvents: string[]
  healthIndicators: {
    weightLossAlert: number
    weightGainAlert: number
    stabilityThreshold: number
  }
}

/**
 * 根据出生日期计算年龄（月）
 */
export function getAgeInMonths(birthDate: string): number {
  const birth = new Date(birthDate)
  const now = new Date()
  return (now.getFullYear() - birth.getFullYear()) * 12 +
         (now.getMonth() - birth.getMonth())
}

/**
 * 根据出生日期计算年龄阶段
 */
export function getAgeStage(birthDate: string): AgeStage {
  const months = getAgeInMonths(birthDate)
  const stages = parrotStandards.ageStages

  if (months <= stages.baby.maxMonths!) return 'baby'
  if (months <= stages.juvenile.maxMonths!) return 'juvenile'
  if (months <= stages.adult.maxMonths!) return 'adult'
  return 'senior'
}

/**
 * 获取年龄阶段的 i18n key
 */
export function getAgeStageLabelKey(stage: AgeStage): string {
  return parrotStandards.ageStages[stage].labelKey
}

/**
 * 获取品种信息
 */
export function getBreedInfo(breed: string): BreedInfo | null {
  const breeds = parrotStandards.breeds as Record<string, any>
  return breeds[breed] || null
}

/**
 * 获取品种的体重标准范围（根据年龄阶段）
 */
export function getWeightRange(breed: string, ageStage: AgeStage): WeightRange | null {
  const breedInfo = getBreedInfo(breed)
  if (!breedInfo) return null
  return breedInfo.weight[ageStage] || null
}

/**
 * 判断体重是否在品种标准范围内
 */
export function isWeightInBreedRange(
  weight: number,
  breed: string,
  ageStage: AgeStage
): { inRange: boolean; min: number; max: number; average: number } | null {
  const range = getWeightRange(breed, ageStage)
  if (!range) return null

  return {
    inRange: weight >= range.min && weight <= range.max,
    min: range.min,
    max: range.max,
    average: range.average,
  }
}

/**
 * 计算体重相对于品种标准的偏差百分比
 */
export function getWeightDeviation(
  weight: number,
  breed: string,
  ageStage: AgeStage
): { deviation: number; status: 'underweight' | 'normal' | 'overweight' } | null {
  const range = getWeightRange(breed, ageStage)
  if (!range) return null

  const deviation = ((weight - range.average) / range.average) * 100

  let status: 'underweight' | 'normal' | 'overweight'
  if (weight < range.min) {
    status = 'underweight'
  } else if (weight > range.max) {
    status = 'overweight'
  } else {
    status = 'normal'
  }

  return { deviation, status }
}

/**
 * 获取品种的月均花费标准
 */
export function getMonthlyExpenseRange(breed: string): { min: number; max: number; average: number } | null {
  const breedInfo = getBreedInfo(breed)
  if (!breedInfo) return null

  return {
    min: breedInfo.monthlyExpense.min,
    max: breedInfo.monthlyExpense.max,
    average: breedInfo.monthlyExpense.average,
  }
}

/**
 * 获取品种的常用事件类型
 */
export function getCommonEvents(breed: string): string[] {
  const breedInfo = getBreedInfo(breed)
  return breedInfo?.commonEvents || []
}

/**
 * 获取品种的健康指标
 */
export function getHealthIndicators(breed: string): BreedInfo['healthIndicators'] | null {
  const breedInfo = getBreedInfo(breed)
  return breedInfo?.healthIndicators || null
}

/**
 * 获取所有品种列表
 */
export function getAllBreeds(): Array<{ value: string; nameKey: string; size: string }> {
  const breeds = parrotStandards.breeds as Record<string, any>
  return Object.entries(breeds).map(([value, info]) => ({
    value,
    nameKey: info.nameKey,
    size: info.size,
  }))
}

/**
 * 根据体型获取品种列表
 */
export function getBreedsBySize(size: 'small' | 'medium' | 'large'): Array<{ value: string; nameKey: string }> {
  const breeds = parrotStandards.breeds as Record<string, any>
  return Object.entries(breeds)
    .filter(([, info]) => info.size === size)
    .map(([value, info]) => ({ value, nameKey: info.nameKey }))
}
