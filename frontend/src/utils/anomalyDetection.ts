export interface AnomalyResult {
  isAnomaly: boolean
  baseline: number
  deviation: number
  threshold: number
  attribution: CategoryAttribution[]
}

export interface CategoryAttribution {
  category: string
  amount: number
  diff: number
  percent: number
}

export interface MonthlyData {
  month: string  // YYYY-MM
  amount: number
  categories: Record<string, number>
}

/**
 * Detect anomaly months using median + deviation threshold
 * Based on BeeCount's algorithm:
 * - Baseline = median of all months with amount > 0
 * - Anomaly if: amount > baseline * 1.2 AND amount - baseline > 200
 * - Attribution: for each category, compute diff = month_cat_amount - median(other_months)
 */
export function detectAnomalyMonths(
  monthlyData: MonthlyData[],
  options: {
    multiplier?: number  // default 1.2
    minDiff?: number     // default 200
  } = {}
): Map<string, AnomalyResult> {
  const { multiplier = 1.2, minDiff = 200 } = options
  const results = new Map<string, AnomalyResult>()
  
  // Filter months with amount > 0
  const validMonths = monthlyData.filter(m => m.amount > 0)
  if (validMonths.length < 3) return results
  
  // Calculate median
  const sortedAmounts = validMonths.map(m => m.amount).sort((a, b) => a - b)
  const median = sortedAmounts[Math.floor(sortedAmounts.length / 2)]
  
  // Calculate threshold
  const threshold = median * multiplier
  
  // Check each month
  for (const month of monthlyData) {
    if (month.amount <= threshold || month.amount - median < minDiff) {
      results.set(month.month, {
        isAnomaly: false,
        baseline: median,
        deviation: month.amount - median,
        threshold,
        attribution: [],
      })
      continue
    }
    
    // Anomaly detected - find attribution
    const attribution = findCategoryAttribution(
      month.categories,
      validMonths.filter(m => m.month !== month.month),
      month.amount - median
    )
    
    results.set(month.month, {
      isAnomaly: true,
      baseline: median,
      deviation: month.amount - median,
      threshold,
      attribution,
    })
  }
  
  return results
}

/**
 * Find top contributing categories to the anomaly
 */
function findCategoryAttribution(
  monthCategories: Record<string, number>,
  otherMonths: MonthlyData[],
  totalDiff: number
): CategoryAttribution[] {
  // Calculate median per category from other months
  const categoryMedians = new Map<string, number>()
  const allCategories = new Set<string>()
  
  for (const month of otherMonths) {
    for (const [cat, amount] of Object.entries(month.categories)) {
      allCategories.add(cat)
    }
  }
  
  for (const cat of allCategories) {
    const amounts = otherMonths
      .map(m => m.categories[cat] || 0)
      .filter(a => a > 0)
      .sort((a, b) => a - b)
    
    if (amounts.length > 0) {
      categoryMedians.set(cat, amounts[Math.floor(amounts.length / 2)])
    }
  }
  
  // Calculate diff per category
  const attributions: CategoryAttribution[] = []
  
  for (const [cat, amount] of Object.entries(monthCategories)) {
    const median = categoryMedians.get(cat) || 0
    const diff = amount - median
    
    if (diff > 0) {
      attributions.push({
        category: cat,
        amount,
        diff,
        percent: totalDiff > 0 ? (diff / totalDiff) * 100 : 0,
      })
    }
  }
  
  // Sort by diff descending, return top 2
  return attributions.sort((a, b) => b.diff - a.diff).slice(0, 2)
}

/**
 * Calculate statistics for a set of values
 */
export function calculateStats(values: number[]): {
  mean: number
  median: number
  stdDev: number
  min: number
  max: number
} {
  if (values.length === 0) {
    return { mean: 0, median: 0, stdDev: 0, min: 0, max: 0 }
  }
  
  const sorted = [...values].sort((a, b) => a - b)
  const sum = sorted.reduce((a, b) => a + b, 0)
  const mean = sum / sorted.length
  const median = sorted.length % 2 === 0
    ? (sorted[sorted.length / 2 - 1] + sorted[sorted.length / 2]) / 2
    : sorted[Math.floor(sorted.length / 2)]
  
  const variance = sorted.reduce((acc, val) => acc + Math.pow(val - mean, 2), 0) / sorted.length
  const stdDev = Math.sqrt(variance)
  
  return {
    mean,
    median,
    stdDev,
    min: sorted[0],
    max: sorted[sorted.length - 1],
  }
}
