import type { AnnualReportData } from './types'
import { aggregate } from './aggregate'
import { usePetStore } from '@/stores/pet'
import { useWeightStore } from '@/stores/weight'
import { useExpensesStore } from '@/stores/expenses'
import { useEventsStore } from '@/stores/events'
import { usePhotosStore } from '@/stores/photos'

export async function fetchAnnualReportData(year: number): Promise<AnnualReportData> {
  const petStore = usePetStore()
  const currentPet = petStore.currentPet

  if (!currentPet) {
    throw new Error('No pet selected')
  }

  const petId = currentPet.id
  const petName = currentPet.name
  const petAvatar = currentPet.avatar_url || ''

  const yearStart = `${year}-01-01`
  const yearEnd = `${year}-12-31`
  const prevYearStart = `${year - 1}-01-01`
  const prevYearEnd = `${year - 1}-12-31`

  const weightStore = useWeightStore()
  const expensesStore = useExpensesStore()
  const eventsStore = useEventsStore()
  const photosStore = usePhotosStore()

  await Promise.all([
    weightStore.fetchRecords?.(),
    expensesStore.fetchRecords?.(),
    eventsStore.fetchRecords?.(),
    photosStore.fetchPhotos?.(),
  ].filter(Boolean))

  const filterByDateRange = (records: any[], start: string, end: string) => {
    return records.filter(r => {
      const date = r.date?.slice(0, 10)
      return date && date >= start && date <= end
    })
  }

  const allWeights = weightStore.currentRecords?.value || []
  const allExpenses = expensesStore.currentRecords?.value || []
  const allEvents = eventsStore.currentRecords?.value || []
  const allPhotos = photosStore.currentPhotos || []

  const yearWeights = filterByDateRange(allWeights, yearStart, yearEnd)
  const yearExpenses = filterByDateRange(allExpenses, yearStart, yearEnd)
  const yearEvents = filterByDateRange(allEvents, yearStart, yearEnd)
  const yearPhotos = filterByDateRange(allPhotos, yearStart, yearEnd)

  const prevYearExpenses = filterByDateRange(allExpenses, prevYearStart, prevYearEnd)
  const prevYearEvents = filterByDateRange(allEvents, prevYearStart, prevYearEnd)

  return aggregate(
    year,
    petId,
    petName,
    petAvatar,
    yearWeights,
    yearExpenses,
    yearEvents,
    yearPhotos,
    prevYearExpenses,
    prevYearEvents,
    currentPet,
  )
}

export function fetchMockAnnualReportData(year: number): AnnualReportData {
  const petStore = usePetStore()
  const currentPet = petStore.currentPet
  const mockData = {
    year,
    petId: currentPet?.id || 'pet-001',
    petName: currentPet?.name || '小绿',
    petAvatar: currentPet?.avatar_url || '/defaults/bird-avatar-green.svg',
    hasSufficientData: true,
    totalRecords: 156,
    totalWeights: 48,
    totalExpenses: 65,
    totalEvents: 43,
    totalPhotos: 24,
    totalDays: 365,
    recordingDays: 89,
    prevYear: {
      totalRecords: 98,
      totalExpenses: 42,
      totalEvents: 35,
    },
    yoyRecordChange: 59.2,
    yoyExpenseChange: 32.5,
    monthlyData: Array.from({ length: 12 }, (_, i) => ({
      month: i + 1,
      records: Math.floor(Math.random() * 20) + 5,
      expenses: Math.floor(Math.random() * 2000) + 500,
      events: Math.floor(Math.random() * 10) + 1,
      weights: Math.floor(Math.random() * 5) + 1,
    })),
    peakMonth: 6,
    troughMonth: 2,
    topCategories: [
      { category: 'food', amount: 3200, count: 25, percent: 42, color: '#F4A82B', icon: '🍖' },
      { category: 'medical', amount: 2100, count: 12, percent: 28, color: '#E58E1A', icon: '💊' },
      { category: 'grooming', amount: 1200, count: 15, percent: 16, color: '#D47A10', icon: '✂️' },
      { category: 'toys', amount: 800, count: 10, percent: 11, color: '#C46606', icon: '🧸' },
      { category: 'supplies', amount: 300, count: 3, percent: 4, color: '#B45200', icon: '📦' },
    ],
    hourBuckets: [
      { bucket: 'night', label: '深夜', range: '0:00-6:00', count: 5, percent: 8 },
      { bucket: 'morning', label: '早晨', range: '6:00-12:00', count: 22, percent: 34 },
      { bucket: 'afternoon', label: '下午', range: '12:00-18:00', count: 25, percent: 38 },
      { bucket: 'evening', label: '傍晚', range: '18:00-24:00', count: 13, percent: 20 },
    ],
    weekdayAvgExpense: 85,
    weekendAvgExpense: 120,
    weekendBoost: 1.41,
    largestExpense: {
      id: 'exp-001',
      pet_id: 'pet-001',
      date: '2026-06-15',
      amount: 1500,
      category: 'medical',
      description: '年度体检',
    },
    mostExpensiveDay: {
      date: '2026-06-15',
      totalExpense: 1850,
      count: 3,
    },
    firstRecord: {
      id: 'weight-001',
      date: '2026-01-05',
    },
    maxConsecutiveDays: 14,
    avgDailyExpense: 82,
    recordsPerWeekAvg: 3,
    topTags: [
      { name: '疫苗接种', count: 8 },
      { name: '日常喂食', count: 25 },
      { name: '洗澡美容', count: 12 },
      { name: '驱虫', count: 6 },
      { name: '体检', count: 4 },
    ],
    achievements: [
      { id: 'first-record', nameKey: 'achievement.firstRecord.name', descKey: 'achievement.firstRecord.desc', icon: 'FileText', rare: false, unlocked: true },
      { id: 'ten-records', nameKey: 'achievement.tenRecords.name', descKey: 'achievement.tenRecords.desc', icon: 'FileText', rare: false, unlocked: true },
      { id: 'hundred-records', nameKey: 'achievement.hundredRecords.name', descKey: 'achievement.hundredRecords.desc', icon: 'FileText', rare: true, unlocked: true },
      { id: 'streak-7', nameKey: 'achievement.streak7.name', descKey: 'achievement.streak7.desc', icon: 'Flame', rare: false, unlocked: true },
      { id: 'streak-30', nameKey: 'achievement.streak30.name', descKey: 'achievement.streak30.desc', icon: 'Flame', rare: false, unlocked: false },
      { id: 'streak-100', nameKey: 'achievement.streak100.name', descKey: 'achievement.streak100.desc', icon: 'Flame', rare: true, unlocked: false },
      { id: 'weight-tracker', nameKey: 'achievement.weightTracker.name', descKey: 'achievement.weightTracker.desc', icon: 'Scale', rare: false, unlocked: true },
      { id: 'expense-tracker', nameKey: 'achievement.expenseTracker.name', descKey: 'achievement.expenseTracker.desc', icon: 'Wallet', rare: false, unlocked: true },
      { id: 'event-tracker', nameKey: 'achievement.eventTracker.name', descKey: 'achievement.eventTracker.desc', icon: 'Calendar', rare: false, unlocked: true },
      { id: 'photographer', nameKey: 'achievement.photographer.name', descKey: 'achievement.photographer.desc', icon: 'Camera', rare: false, unlocked: true },
      { id: 'photo-lover', nameKey: 'achievement.photoLover.name', descKey: 'achievement.photoLover.desc', icon: 'Heart', rare: false, unlocked: false },
      { id: 'one-year', nameKey: 'achievement.oneYear.name', descKey: 'achievement.oneYear.desc', icon: 'Award', rare: true, unlocked: false },
    ],
  }

  return mockData as AnnualReportData
}
