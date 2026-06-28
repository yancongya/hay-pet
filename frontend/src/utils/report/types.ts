export interface MonthBucket {
  month: number
  records: number
  expenses: number
  events: number
  weights: number
}

export interface CategoryStat {
  category: string
  amount: number
  count: number
  percent: number
  color?: string
  icon?: string
}

export interface HourBucket {
  bucket: 'night' | 'morning' | 'afternoon' | 'evening'
  label: string
  count: number
  percent: number
  range: string
}

export interface DayStat {
  date: string
  totalExpense: number
  count: number
}

export interface TagStat {
  name: string
  count: number
}

export interface Achievement {
  id: string
  nameKey: string
  descKey: string
  icon: string
  rare: boolean
  unlocked: boolean
  progress?: number
}

export interface AnnualReportData {
  year: number
  petId: string
  petName: string
  petAvatar: string
  hasSufficientData: boolean

  totalRecords: number
  totalWeights: number
  totalExpenses: number
  totalEvents: number
  totalPhotos: number
  totalDays: number
  recordingDays: number

  prevYear: {
    totalRecords: number
    totalExpenses: number
    totalEvents: number
  }
  yoyRecordChange: number
  yoyExpenseChange: number

  monthlyData: MonthBucket[]
  peakMonth: number
  troughMonth: number

  topCategories: CategoryStat[]

  hourBuckets: HourBucket[]

  weekdayAvgExpense: number
  weekendAvgExpense: number
  weekendBoost: number

  largestExpense: ExpenseRecord | null
  mostExpensiveDay: DayStat | null
  firstRecord: any | null

  maxConsecutiveDays: number
  avgDailyExpense: number
  recordsPerWeekAvg: number

  topTags: TagStat[]

  achievements: Achievement[]
}

export interface ExpenseRecord {
  id: string
  pet_id: string
  date: string
  amount: number
  category: string
  description?: string
}

export interface WeightRecord {
  id: string
  pet_id: string
  date: string
  weight: number
  unit: string
}

export interface EventRecord {
  id: string
  pet_id: string
  date: string
  record_type: string
  description: string
  event_category?: string
}
