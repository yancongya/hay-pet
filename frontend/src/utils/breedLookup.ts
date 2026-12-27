/**
 * 品种标准查询工具函数
 * 用于查询鹦鹉品种的体重标准、年龄阶段等
 */

import parrotStandards from '@/config/parrot-standards.json'
import type { PetConfig } from '@/api/petConfig'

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

let runtimePetConfig: PetConfig | null = null

export function setBreedLookupConfig(config: PetConfig | null) {
  runtimePetConfig = config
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
  const stages = runtimePetConfig?.age_stages?.length
    ? Object.fromEntries(runtimePetConfig.age_stages.map((stage: any) => [
      stage.id,
      { maxMonths: stage.max_months, labelKey: `parrot.stage.${stage.id}` },
    ])) as Record<AgeStage, { maxMonths: number | null; labelKey: string }>
    : parrotStandards.ageStages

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
  const available = runtimePetConfig?.breeds ?? []
  const runtimeBreed = available.find(item => item.id === breed) || available.find(item =>
    item.label === breed || (Array.isArray(item.aliases) && item.aliases.includes(breed)))
  if (runtimeBreed) {
    const weightRanges = runtimeBreed.weight_ranges || {}
    const adult = weightRanges.adult || { min: 0, max: 0, average: 0 }
    return {
      nameKey: runtimeBreed.label || runtimeBreed.id,
      size: runtimeBreed.size || 'small',
      lifespan: runtimeBreed.lifespan_years || { min: 0, max: 0, average: 0 },
      weight: {
        baby: weightRanges.baby || adult,
        juvenile: weightRanges.juvenile || adult,
        adult,
        senior: weightRanges.senior || adult,
      },
      length: runtimeBreed.length || { min: 0, max: 0, average: 0 },
      dailyFood: runtimeBreed.daily_food || { min: 0, max: 0, unit: runtimePetConfig?.units?.weight || 'g' },
      monthlyExpense: {
        min: runtimeBreed.monthly_expense?.min || 0,
        max: runtimeBreed.monthly_expense?.max || 0,
        average: runtimeBreed.monthly_expense?.average || 0,
        currency: runtimePetConfig?.units?.currency || 'CNY',
      },
      commonEvents: runtimeBreed.common_events || [],
      healthIndicators: runtimeBreed.health_indicators || {
        weightLossAlert: 10,
        weightGainAlert: 15,
        stabilityThreshold: 5,
      },
    }
  }
  const breeds = parrotStandards.breeds as Record<string, any>
  return breeds[breed] || null
}

/**
 * 获取品种的体重标准范围（根据年龄阶段）
 */
export function getWeightRange(breed: string, ageStage: AgeStage): WeightRange | null {
  const breedInfo = getBreedInfo(breed)
  if (!breedInfo) return null
  const range = breedInfo.weight[ageStage]
  if (!range || ![range.min, range.max, range.average].every(Number.isFinite) ||
      range.min <= 0 || range.max < range.min || range.average < range.min ||
      range.average > range.max) return null
  return range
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
  if (!range.average) {
    return {
      deviation: 0,
      status: weight < range.min ? 'underweight' : weight > range.max ? 'overweight' : 'normal',
    }
  }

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

  const { min, max, average } = breedInfo.monthlyExpense
  if (![min, max, average].every(Number.isFinite) || min < 0 || max <= 0 ||
      max < min || average < min || average > max) return null
  return { min, max, average }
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
  if (runtimePetConfig?.breeds?.length) {
    return runtimePetConfig.breeds.map((item: any) => ({
      value: item.id,
      nameKey: item.label || item.id,
      size: item.size || 'small',
    }))
  }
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
  if (runtimePetConfig?.breeds?.length) {
    return runtimePetConfig.breeds
      .filter((item: any) => (item.size || 'small') === size)
      .map((item: any) => ({ value: item.id, nameKey: item.label || item.id }))
  }
  const breeds = parrotStandards.breeds as Record<string, any>
  return Object.entries(breeds)
    .filter(([, info]) => info.size === size)
    .map(([value, info]) => ({ value, nameKey: info.nameKey }))
}
