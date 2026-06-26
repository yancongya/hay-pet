/**
 * 通用宠物健康评估算法
 * 不依赖固定品种数据，基于统计学方法评估健康状态
 * 使用自身历史基线 + 趋势分析
 */

export interface HealthAssessment {
  status: 'underweight' | 'normal' | 'overweight' | 'unknown'
  score: number  // 0-100
  trend: 'gaining' | 'losing' | 'stable'
  trendRate: number  // 变化率 %
  stability: 'stable' | 'moderate' | 'volatile'
  cv: number  // 变异系数 %
  recommendation: string
}

export interface WeightRecord {
  weight: number
  date: string
  unit?: string
}

/**
 * 基于历史数据评估体重健康状态
 * 使用自身历史基线 + 统计偏差，而非固定品种标准
 */
export function assessWeightHealth(records: WeightRecord[]): HealthAssessment {
  if (records.length < 2) {
    return {
      status: 'unknown',
      score: 50,
      trend: 'stable',
      trendRate: 0,
      stability: 'stable',
      cv: 0,
      recommendation: '需要更多数据才能评估',
    }
  }

  // 按日期排序
  const sorted = [...records].sort((a, b) => a.date.localeCompare(b.date))
  const weights = sorted.map(r => r.weight)

  // 基础统计
  const mean = weights.reduce((a, b) => a + b, 0) / weights.length
  const stdDev = Math.sqrt(weights.reduce((acc, w) => acc + Math.pow(w - mean, 2), 0) / weights.length)
  const cv = (stdDev / mean) * 100

  // 趋势分析（线性回归）
  const n = weights.length
  const xMean = (n - 1) / 2
  const yMean = mean

  let numerator = 0
  let denominator = 0
  for (let i = 0; i < n; i++) {
    numerator += (i - xMean) * (weights[i] - yMean)
    denominator += (i - xMean) * (i - xMean)
  }
  const slope = denominator !== 0 ? numerator / denominator : 0

  // 变化率（相对于均值）
  const trendRate = (slope / mean) * 100

  // 趋势判定
  let trend: 'gaining' | 'losing' | 'stable'
  if (Math.abs(trendRate) < 0.5) {
    trend = 'stable'
  } else if (trendRate > 0) {
    trend = 'gaining'
  } else {
    trend = 'losing'
  }

  // 稳定性判定
  let stability: 'stable' | 'moderate' | 'volatile'
  if (cv < 3) {
    stability = 'stable'
  } else if (cv < 8) {
    stability = 'moderate'
  } else {
    stability = 'volatile'
  }

  // 健康评分（基于稳定性 + 趋势）
  let score = 80

  // 稳定性加分/减分
  if (stability === 'stable') score += 10
  else if (stability === 'volatile') score -= 20

  // 趋势加分/减分
  if (trend === 'stable') score += 10
  else if (Math.abs(trendRate) > 2) score -= 15

  // 短期波动（最近3次）
  if (weights.length >= 3) {
    const recent = weights.slice(-3)
    const recentChange = Math.abs((recent[2] - recent[0]) / recent[0]) * 100
    if (recentChange > 10) score -= 10
  }

  score = Math.max(0, Math.min(100, score))

  // 状态判定
  let status: 'underweight' | 'normal' | 'overweight' | 'unknown'
  if (trend === 'gaining' && trendRate > 2) {
    status = 'overweight'
  } else if (trend === 'losing' && trendRate < -2) {
    status = 'underweight'
  } else {
    status = 'normal'
  }

  // 建议
  const recommendation = generateRecommendation(status, trend, stability, trendRate)

  return {
    status,
    score,
    trend,
    trendRate,
    stability,
    cv,
    recommendation,
  }
}

function generateRecommendation(
  status: string,
  trend: string,
  stability: string,
  trendRate: number
): string {
  if (status === 'overweight') {
    return '体重增长偏快，建议适当控制饮食，增加运动量'
  }
  if (status === 'underweight') {
    return '体重下降明显，建议检查饮食是否充足，必要时就医'
  }
  if (stability === 'volatile') {
    return '体重波动较大，建议保持规律的喂食习惯'
  }
  if (trend === 'stable') {
    return '体重保持稳定，继续保持良好的喂养习惯'
  }
  return '整体状况良好，建议定期记录体重'
}

/**
 * 计算安全体重范围（基于自身历史数据）
 * 使用 mean ± 1.5 * stdDev
 */
export function calculateSafetyRange(records: WeightRecord[]): {
  min: number
  max: number
  current: number
  isWithinRange: boolean
} | null {
  if (records.length < 5) return null

  const sorted = [...records].sort((a, b) => a.date.localeCompare(b.date))
  const weights = sorted.map(r => r.weight)

  const mean = weights.reduce((a, b) => a + b, 0) / weights.length
  const stdDev = Math.sqrt(weights.reduce((acc, w) => acc + Math.pow(w - mean, 2), 0) / weights.length)

  const min = mean - 1.5 * stdDev
  const max = mean + 1.5 * stdDev
  const current = weights[weights.length - 1]

  return {
    min: Math.max(0, min),
    max,
    current,
    isWithinRange: current >= min && current <= max,
  }
}
