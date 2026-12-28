import { acquisitionExpense, acquisitionDate } from '@/utils/acquisitionExpense'
import type { Pet } from '@/api/pets'
import type {
  AnnualReportData,
  MonthBucket,
  CategoryStat,
  HourBucket,
  DayStat,
  TagStat,
  ExpenseRecord,
  Achievement,
} from './types'
import { mean, standardDeviation } from '@/utils/stats'

const MIN_RECORDS_FOR_REPORT = 20

const HOUR_BUCKETS: Array<{ bucket: HourBucket['bucket']; label: string; range: string; start: number; end: number }> = [
  { bucket: 'night', label: '深夜', range: '0:00-6:00', start: 0, end: 6 },
  { bucket: 'morning', label: '早晨', range: '6:00-12:00', start: 6, end: 12 },
  { bucket: 'afternoon', label: '下午', range: '12:00-18:00', start: 12, end: 18 },
  { bucket: 'evening', label: '傍晚', range: '18:00-24:00', start: 18, end: 24 },
]

const CATEGORY_COLORS: Record<string, string> = {
  food: '#ff8c42',
  medical: '#ff6b9d',
  grooming: '#7ec8a0',
  toys: '#ffb347',
  supplies: '#9b59b6',
  other: '#636e72',
}

const CATEGORY_ICONS: Record<string, string> = {
  food: 'UtensilsCrossed',
  medical: 'Stethoscope',
  grooming: 'Scissors',
  toys: 'ToyBrick',
  supplies: 'Package',
  other: 'MoreHorizontal',
}

export function aggregate(
  year: number,
  petId: string,
  petName: string,
  petAvatar: string,
  weights: any[],
  expenses: any[],
  events: any[],
  photos: any[],
  prevYearExpenses: any[],
  prevYearEvents: any[],
  pet?: Pet | null,
): AnnualReportData {
  const allRecords = [...weights, ...expenses, ...events]
  const totalRecords = allRecords.length

  if (totalRecords < MIN_RECORDS_FOR_REPORT) {
    return createEmptyReport(year, petId, petName, petAvatar)
  }

  const recordingDays = new Set(allRecords.map(r => r.date?.slice(0, 10))).size
  const totalDays = getDaysInYear(year)

  const currentAcquisition = acquisitionExpense(pet, {start: new Date(year, 0, 1), end: new Date(year + 1, 0, 1)})
  const previousAcquisition = acquisitionExpense(pet, {start: new Date(year - 1, 0, 1), end: new Date(year, 0, 1)})
  const monthlyData = computeMonthlyData(weights, expenses, events)
  const date = acquisitionDate(pet)
  if (date && currentAcquisition !== null) monthlyData[date.getMonth()].expenses += currentAcquisition
  const { peakMonth, troughMonth } = findPeakTrough(monthlyData)

  const topCategories = computeTopCategories(expenses, currentAcquisition)

  const hourBuckets = computeHourBuckets(expenses)

  const { weekdayAvg, weekendAvg, boost } = computeWeekdayWeekend(expenses)

  const largestExpense = findLargestExpense(expenses)
  const mostExpensiveDay = findMostExpensiveDay(expenses)
  const firstRecord = findFirstRecord(allRecords)

  const maxConsecutiveDays = computeMaxConsecutiveDays(allRecords)
  const avgDailyExpense = (expenses.reduce((s, e) => s + (e.amount || 0), 0) + (currentAcquisition ?? 0)) / Math.max(1, recordingDays)
  const recordsPerWeekAvg = totalRecords / (totalDays / 7)

  const prevYearTotalRecords = prevYearExpenses.length + prevYearEvents.length
  const yoyRecordChange = prevYearTotalRecords > 0
    ? ((totalRecords - prevYearTotalRecords) / prevYearTotalRecords) * 100
    : 0

  const currentYearExpenseTotal = expenses.reduce((s, e) => s + (e.amount || 0), 0) + (currentAcquisition ?? 0)
  const prevYearExpenseTotal = prevYearExpenses.reduce((s, e) => s + (e.amount || 0), 0) + (previousAcquisition ?? 0)
  const yoyExpenseChange = prevYearExpenseTotal > 0
    ? ((currentYearExpenseTotal - prevYearExpenseTotal) / prevYearExpenseTotal) * 100
    : 0

  const topTags = computeTopTags(events)

  const achievements = computeAchievements({
    totalRecords,
    recordingDays,
    maxConsecutiveDays,
    totalWeights: weights.length,
    totalExpenses: expenses.length,
    totalEvents: events.length,
    totalPhotos: photos.length,
    favoritePhotos: photos.filter(p => p.is_favorite).length,
    daysSinceFirstRecord: firstRecord
      ? Math.floor((Date.now() - new Date(firstRecord.date).getTime()) / 86400000)
      : 0,
    weightChangePercent: 0,
    expenseTotal: currentYearExpenseTotal,
  })

  return {
    year,
    petId,
    petName,
    petAvatar,
    hasSufficientData: true,
    totalRecords,
    totalWeights: weights.length,
    totalExpenses: expenses.length,
    totalEvents: events.length,
    totalPhotos: photos.length,
    totalDays,
    recordingDays,
    prevYear: {
      totalRecords: prevYearTotalRecords,
      totalExpenses: prevYearExpenseTotal,
      totalEvents: prevYearEvents.length,
    },
    yoyRecordChange,
    yoyExpenseChange,
    monthlyData,
    peakMonth,
    troughMonth,
    topCategories,
    hourBuckets,
    weekdayAvgExpense: weekdayAvg,
    weekendAvgExpense: weekendAvg,
    weekendBoost: boost,
    largestExpense,
    mostExpensiveDay,
    firstRecord,
    maxConsecutiveDays,
    avgDailyExpense,
    recordsPerWeekAvg,
    topTags,
    achievements,
  }
}

function createEmptyReport(year: number, petId: string, petName: string, petAvatar: string): AnnualReportData {
  return {
    year,
    petId,
    petName,
    petAvatar,
    hasSufficientData: false,
    totalRecords: 0,
    totalWeights: 0,
    totalExpenses: 0,
    totalEvents: 0,
    totalPhotos: 0,
    totalDays: getDaysInYear(year),
    recordingDays: 0,
    prevYear: { totalRecords: 0, totalExpenses: 0, totalEvents: 0 },
    yoyRecordChange: 0,
    yoyExpenseChange: 0,
    monthlyData: Array.from({ length: 12 }, (_, i) => ({
      month: i + 1, records: 0, expenses: 0, events: 0, weights: 0,
    })),
    peakMonth: 1,
    troughMonth: 1,
    topCategories: [],
    hourBuckets: HOUR_BUCKETS.map(h => ({
      bucket: h.bucket, label: h.label, range: h.range, count: 0, percent: 0,
    })),
    weekdayAvgExpense: 0,
    weekendAvgExpense: 0,
    weekendBoost: 0,
    largestExpense: null,
    mostExpensiveDay: null,
    firstRecord: null,
    maxConsecutiveDays: 0,
    avgDailyExpense: 0,
    recordsPerWeekAvg: 0,
    topTags: [],
    achievements: [],
  }
}

function getDaysInYear(year: number): number {
  return (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0 ? 366 : 365
}

function computeMonthlyData(weights: any[], expenses: any[], events: any[]): MonthBucket[] {
  const buckets: MonthBucket[] = Array.from({ length: 12 }, (_, i) => ({
    month: i + 1, records: 0, expenses: 0, events: 0, weights: 0,
  }))

  weights.forEach(w => {
    const m = new Date(w.date).getMonth()
    if (m >= 0 && m < 12) {
      buckets[m].weights++
      buckets[m].records++
    }
  })

  expenses.forEach(e => {
    const m = new Date(e.date).getMonth()
    if (m >= 0 && m < 12) {
      buckets[m].expenses += e.amount || 0
      buckets[m].records++
    }
  })

  events.forEach(e => {
    const m = new Date(e.date).getMonth()
    if (m >= 0 && m < 12) {
      buckets[m].events++
      buckets[m].records++
    }
  })

  return buckets
}

function findPeakTrough(monthlyData: MonthBucket[]): { peakMonth: number; troughMonth: number } {
  let peakMonth = 1
  let troughMonth = 1
  let maxExpense = -Infinity
  let minExpense = Infinity

  monthlyData.forEach(m => {
    if (m.expenses > maxExpense) {
      maxExpense = m.expenses
      peakMonth = m.month
    }
    if (m.expenses < minExpense && m.expenses > 0) {
      minExpense = m.expenses
      troughMonth = m.month
    }
  })

  return { peakMonth, troughMonth }
}

function computeTopCategories(expenses: any[], acquisition: number | null = null): CategoryStat[] {
  const map: Record<string, { amount: number; count: number }> = {}

  expenses.forEach(e => {
    const cat = e.category || 'other'
    if (!map[cat]) map[cat] = { amount: 0, count: 0 }
    map[cat].amount += e.amount || 0
    map[cat].count++
  })

  if (acquisition !== null) map.acquisition_price = { amount: acquisition, count: 0 }
  const totalExpense = expenses.reduce((s, e) => s + (e.amount || 0), 0) + (acquisition ?? 0)

  return Object.entries(map)
    .map(([category, data]) => ({
      category,
      amount: data.amount,
      count: data.count,
      percent: totalExpense > 0 ? (data.amount / totalExpense) * 100 : 0,
      color: CATEGORY_COLORS[category] || CATEGORY_COLORS.other,
      icon: CATEGORY_ICONS[category] || CATEGORY_ICONS.other,
    }))
    .sort((a, b) => b.amount - a.amount)
    .slice(0, 5)
}

function computeHourBuckets(expenses: any[]): HourBucket[] {
  const counts = [0, 0, 0, 0]

  expenses.forEach(e => {
    const hour = new Date(e.date).getHours()
    if (hour < 6) counts[0]++
    else if (hour < 12) counts[1]++
    else if (hour < 18) counts[2]++
    else counts[3]++
  })

  const total = counts.reduce((s, c) => s + c, 0)

  return HOUR_BUCKETS.map((h, i) => ({
    bucket: h.bucket,
    label: h.label,
    range: h.range,
    count: counts[i],
    percent: total > 0 ? (counts[i] / total) * 100 : 0,
  }))
}

function computeWeekdayWeekend(expenses: any[]): { weekdayAvg: number; weekendAvg: number; boost: number } {
  let weekdayTotal = 0
  let weekendTotal = 0
  let weekdayCount = 0
  let weekendCount = 0

  expenses.forEach(e => {
    const day = new Date(e.date).getDay()
    if (day === 0 || day === 6) {
      weekendTotal += e.amount || 0
      weekendCount++
    } else {
      weekdayTotal += e.amount || 0
      weekdayCount++
    }
  })

  const weekdayAvg = weekdayCount > 0 ? weekdayTotal / weekdayCount : 0
  const weekendAvg = weekendCount > 0 ? weekendTotal / weekendCount : 0
  const boost = weekdayAvg > 0 ? weekendAvg / weekdayAvg : 0

  return { weekdayAvg, weekendAvg, boost }
}

function findLargestExpense(expenses: any[]): ExpenseRecord | null {
  if (expenses.length === 0) return null
  return expenses.reduce((max, e) => (e.amount > (max?.amount || 0) ? e : max), null)
}

function findMostExpensiveDay(expenses: any[]): DayStat | null {
  if (expenses.length === 0) return null

  const dayMap: Record<string, { totalExpense: number; count: number }> = {}
  expenses.forEach(e => {
    const date = e.date?.slice(0, 10)
    if (!date) return
    if (!dayMap[date]) dayMap[date] = { totalExpense: 0, count: 0 }
    dayMap[date].totalExpense += e.amount || 0
    dayMap[date].count++
  })

  let maxDay: DayStat | null = null
  Object.entries(dayMap).forEach(([date, data]) => {
    if (!maxDay || data.totalExpense > maxDay.totalExpense) {
      maxDay = { date, ...data }
    }
  })

  return maxDay
}

function findFirstRecord(records: any[]): any | null {
  if (records.length === 0) return null
  return records.reduce((earliest, r) => {
    if (!r.date) return earliest
    if (!earliest || r.date < earliest.date) return r
    return earliest
  }, null)
}

function computeMaxConsecutiveDays(records: any[]): number {
  if (records.length === 0) return 0

  const dates = [...new Set(records.map(r => r.date?.slice(0, 10)).filter(Boolean))].sort()
  if (dates.length === 0) return 0

  let maxStreak = 1
  let currentStreak = 1

  for (let i = 1; i < dates.length; i++) {
    const prev = new Date(dates[i - 1])
    const curr = new Date(dates[i])
    const diff = (curr.getTime() - prev.getTime()) / 86400000

    if (diff === 1) {
      currentStreak++
      maxStreak = Math.max(maxStreak, currentStreak)
    } else {
      currentStreak = 1
    }
  }

  return maxStreak
}

function computeTopTags(events: any[]): TagStat[] {
  const tagMap: Record<string, number> = {}

  events.forEach(e => {
    const type = e.record_type || e.description
    if (type) {
      tagMap[type] = (tagMap[type] || 0) + 1
    }
  })

  return Object.entries(tagMap)
    .map(([name, count]) => ({ name, count }))
    .sort((a, b) => b.count - a.count)
    .slice(0, 10)
}

function computeAchievements(stats: {
  totalRecords: number
  recordingDays: number
  maxConsecutiveDays: number
  totalWeights: number
  totalExpenses: number
  totalEvents: number
  totalPhotos: number
  favoritePhotos: number
  daysSinceFirstRecord: number
  weightChangePercent: number
  expenseTotal: number
}): Achievement[] {
  const achievements: Achievement[] = [
    {
      id: 'first-record',
      nameKey: 'achievement.firstRecord.name',
      descKey: 'achievement.firstRecord.desc',
      icon: 'FileText',
      rare: false,
      unlocked: stats.totalRecords >= 1,
    },
    {
      id: 'ten-records',
      nameKey: 'achievement.tenRecords.name',
      descKey: 'achievement.tenRecords.desc',
      icon: 'FileText',
      rare: false,
      unlocked: stats.totalRecords >= 10,
    },
    {
      id: 'hundred-records',
      nameKey: 'achievement.hundredRecords.name',
      descKey: 'achievement.hundredRecords.desc',
      icon: 'FileText',
      rare: true,
      unlocked: stats.totalRecords >= 100,
    },
    {
      id: 'streak-7',
      nameKey: 'achievement.streak7.name',
      descKey: 'achievement.streak7.desc',
      icon: 'Flame',
      rare: false,
      unlocked: stats.maxConsecutiveDays >= 7,
    },
    {
      id: 'streak-30',
      nameKey: 'achievement.streak30.name',
      descKey: 'achievement.streak30.desc',
      icon: 'Flame',
      rare: false,
      unlocked: stats.maxConsecutiveDays >= 30,
    },
    {
      id: 'streak-100',
      nameKey: 'achievement.streak100.name',
      descKey: 'achievement.streak100.desc',
      icon: 'Flame',
      rare: true,
      unlocked: stats.maxConsecutiveDays >= 100,
    },
    {
      id: 'weight-tracker',
      nameKey: 'achievement.weightTracker.name',
      descKey: 'achievement.weightTracker.desc',
      icon: 'Scale',
      rare: false,
      unlocked: stats.totalWeights >= 10,
    },
    {
      id: 'expense-tracker',
      nameKey: 'achievement.expenseTracker.name',
      descKey: 'achievement.expenseTracker.desc',
      icon: 'Wallet',
      rare: false,
      unlocked: stats.totalExpenses >= 10,
    },
    {
      id: 'event-tracker',
      nameKey: 'achievement.eventTracker.name',
      descKey: 'achievement.eventTracker.desc',
      icon: 'Calendar',
      rare: false,
      unlocked: stats.totalEvents >= 10,
    },
    {
      id: 'photographer',
      nameKey: 'achievement.photographer.name',
      descKey: 'achievement.photographer.desc',
      icon: 'Camera',
      rare: false,
      unlocked: stats.totalPhotos >= 10,
    },
    {
      id: 'photo-lover',
      nameKey: 'achievement.photoLover.name',
      descKey: 'achievement.photoLover.desc',
      icon: 'Heart',
      rare: false,
      unlocked: stats.favoritePhotos >= 5,
    },
    {
      id: 'one-year',
      nameKey: 'achievement.oneYear.name',
      descKey: 'achievement.oneYear.desc',
      icon: 'Award',
      rare: true,
      unlocked: stats.daysSinceFirstRecord >= 365,
    },
  ]

  return achievements
}
