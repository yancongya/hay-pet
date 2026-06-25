export interface Achievement {
  id: string
  nameKey: string  // i18n key
  descKey: string  // i18n key
  icon: string     // Lucide icon name
  category: 'attendance' | 'streak' | 'records' | 'health' | 'photos' | 'special'
  rare: boolean
  condition: (stats: PetStats) => boolean
}

export interface PetStats {
  totalRecords: number
  recordingDays: number
  maxConsecutiveDays: number
  totalWeightRecords: number
  totalExpenseRecords: number
  totalEventRecords: number
  totalPhotos: number
  favoritePhotos: number
  daysSinceFirstRecord: number
  weightChangePercent: number
  expenseTotal: number
}

export const ACHIEVEMENTS: Achievement[] = [
  // Attendance
  {
    id: 'first-record',
    nameKey: 'achievement.firstRecord.name',
    descKey: 'achievement.firstRecord.desc',
    icon: 'FileText',
    category: 'attendance',
    rare: false,
    condition: (s) => s.totalRecords >= 1,
  },
  {
    id: 'ten-records',
    nameKey: 'achievement.tenRecords.name',
    descKey: 'achievement.tenRecords.desc',
    icon: 'FileText',
    category: 'attendance',
    rare: false,
    condition: (s) => s.totalRecords >= 10,
  },
  {
    id: 'hundred-records',
    nameKey: 'achievement.hundredRecords.name',
    descKey: 'achievement.hundredRecords.desc',
    icon: 'FileText',
    category: 'attendance',
    rare: true,
    condition: (s) => s.totalRecords >= 100,
  },
  // Streak
  {
    id: 'streak-7',
    nameKey: 'achievement.streak7.name',
    descKey: 'achievement.streak7.desc',
    icon: 'Flame',
    category: 'streak',
    rare: false,
    condition: (s) => s.maxConsecutiveDays >= 7,
  },
  {
    id: 'streak-30',
    nameKey: 'achievement.streak30.name',
    descKey: 'achievement.streak30.desc',
    icon: 'Flame',
    category: 'streak',
    rare: false,
    condition: (s) => s.maxConsecutiveDays >= 30,
  },
  {
    id: 'streak-100',
    nameKey: 'achievement.streak100.name',
    descKey: 'achievement.streak100.desc',
    icon: 'Flame',
    category: 'streak',
    rare: true,
    condition: (s) => s.maxConsecutiveDays >= 100,
  },
  // Records
  {
    id: 'weight-tracker',
    nameKey: 'achievement.weightTracker.name',
    descKey: 'achievement.weightTracker.desc',
    icon: 'Scale',
    category: 'records',
    rare: false,
    condition: (s) => s.totalWeightRecords >= 10,
  },
  {
    id: 'expense-tracker',
    nameKey: 'achievement.expenseTracker.name',
    descKey: 'achievement.expenseTracker.desc',
    icon: 'Wallet',
    category: 'records',
    rare: false,
    condition: (s) => s.totalExpenseRecords >= 10,
  },
  {
    id: 'event-tracker',
    nameKey: 'achievement.eventTracker.name',
    descKey: 'achievement.eventTracker.desc',
    icon: 'Calendar',
    category: 'records',
    rare: false,
    condition: (s) => s.totalEventRecords >= 10,
  },
  // Health
  {
    id: 'weight-stable',
    nameKey: 'achievement.weightStable.name',
    descKey: 'achievement.weightStable.desc',
    icon: 'Heart',
    category: 'health',
    rare: false,
    condition: (s) => s.totalWeightRecords >= 5 && Math.abs(s.weightChangePercent) < 5,
  },
  // Photos
  {
    id: 'photographer',
    nameKey: 'achievement.photographer.name',
    descKey: 'achievement.photographer.desc',
    icon: 'Camera',
    category: 'photos',
    rare: false,
    condition: (s) => s.totalPhotos >= 10,
  },
  {
    id: 'photo-lover',
    nameKey: 'achievement.photoLover.name',
    descKey: 'achievement.photoLover.desc',
    icon: 'Heart',
    category: 'photos',
    rare: false,
    condition: (s) => s.favoritePhotos >= 5,
  },
  // Special
  {
    id: 'one-year',
    nameKey: 'achievement.oneYear.name',
    descKey: 'achievement.oneYear.desc',
    icon: 'Award',
    category: 'special',
    rare: true,
    condition: (s) => s.daysSinceFirstRecord >= 365,
  },
]

export function getUnlockedAchievements(stats: PetStats): Achievement[] {
  return ACHIEVEMENTS.filter(a => a.condition(stats))
}

export function getLockedAchievements(stats: PetStats): Achievement[] {
  return ACHIEVEMENTS.filter(a => !a.condition(stats))
}

export function getAchievementProgress(achievement: Achievement, stats: PetStats): number {
  // Simple progress estimation based on category
  switch (achievement.id) {
    case 'first-record': return Math.min(stats.totalRecords, 1)
    case 'ten-records': return Math.min(stats.totalRecords / 10, 1)
    case 'hundred-records': return Math.min(stats.totalRecords / 100, 1)
    case 'streak-7': return Math.min(stats.maxConsecutiveDays / 7, 1)
    case 'streak-30': return Math.min(stats.maxConsecutiveDays / 30, 1)
    case 'streak-100': return Math.min(stats.maxConsecutiveDays / 100, 1)
    case 'weight-tracker': return Math.min(stats.totalWeightRecords / 10, 1)
    case 'expense-tracker': return Math.min(stats.totalExpenseRecords / 10, 1)
    case 'event-tracker': return Math.min(stats.totalEventRecords / 10, 1)
    case 'weight-stable': return stats.totalWeightRecords >= 5 ? (Math.abs(stats.weightChangePercent) < 5 ? 1 : 0) : 0
    case 'photographer': return Math.min(stats.totalPhotos / 10, 1)
    case 'photo-lover': return Math.min(stats.favoritePhotos / 5, 1)
    case 'one-year': return Math.min(stats.daysSinceFirstRecord / 365, 1)
    default: return 0
  }
}
