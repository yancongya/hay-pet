import type { AnnualReportData } from './types'

export interface Insight {
  textKey: string
  args?: Record<string, any>
}

export function overviewInsight(d: AnnualReportData): Insight {
  if (d.recordingDays >= 300) {
    return {
      textKey: 'report.insight.overview.fullYear',
      args: { records: d.totalRecords, days: d.recordingDays },
    }
  }
  if (d.recordingDays >= 180) {
    return {
      textKey: 'report.insight.overview.halfYear',
      args: { records: d.totalRecords, days: d.recordingDays },
    }
  }
  return {
    textKey: 'report.insight.overview.normal',
    args: { records: d.totalRecords, days: d.recordingDays },
  }
}

export function yoyInsight(d: AnnualReportData): Insight {
  if (d.yoyExpenseChange <= -10) {
    return {
      textKey: 'report.insight.yoy.frugal',
      args: { change: Math.abs(d.yoyExpenseChange).toFixed(1) },
    }
  }
  if (d.yoyExpenseChange >= 20) {
    return {
      textKey: 'report.insight.yoy.increase',
      args: { change: d.yoyExpenseChange.toFixed(1) },
    }
  }
  return {
    textKey: 'report.insight.yoy.stable',
    args: { change: d.yoyExpenseChange.toFixed(1) },
  }
}

export function categoriesInsight(d: AnnualReportData): Insight {
  if (d.topCategories.length > 0 && d.topCategories[0].percent >= 40) {
    return {
      textKey: 'report.insight.categories.dominant',
      args: { category: d.topCategories[0].category, percent: d.topCategories[0].percent.toFixed(0) },
    }
  }
  if (d.topCategories.length > 0) {
    return {
      textKey: 'report.insight.categories.balanced',
      args: { category: d.topCategories[0].category, percent: d.topCategories[0].percent.toFixed(0) },
    }
  }
  return {
    textKey: 'report.insight.categories.noData',
  }
}

export function hoursInsight(d: AnnualReportData): Insight {
  const peak = d.hourBuckets.reduce((max, h) => h.count > max.count ? h : max, d.hourBuckets[0])
  return {
    textKey: 'report.insight.hours.peak',
    args: { time: peak.label, percent: peak.percent.toFixed(0) },
  }
}

export function weekdayInsight(d: AnnualReportData): Insight {
  if (d.weekendBoost >= 1.5) {
    return {
      textKey: 'report.insight.weekday.weekendHigher',
      args: { boost: d.weekendBoost.toFixed(1) },
    }
  }
  if (d.weekendBoost <= 0.8) {
    return {
      textKey: 'report.insight.weekday.weekdayHigher',
    }
  }
  return {
    textKey: 'report.insight.weekday.balanced',
  }
}

export function habitsInsight(d: AnnualReportData): Insight {
  if (d.maxConsecutiveDays >= 100) {
    return {
      textKey: 'report.insight.habits.legendary',
      args: { days: d.maxConsecutiveDays },
    }
  }
  if (d.maxConsecutiveDays >= 30) {
    return {
      textKey: 'report.insight.habits.great',
      args: { days: d.maxConsecutiveDays },
    }
  }
  return {
    textKey: 'report.insight.habits.normal',
    args: { days: d.maxConsecutiveDays },
  }
}

export function achievementsInsight(d: AnnualReportData): Insight {
  const unlocked = d.achievements.filter(a => a.unlocked).length
  const total = d.achievements.length

  if (unlocked >= total * 0.75) {
    return {
      textKey: 'report.insight.achievements.master',
      args: { unlocked, total },
    }
  }
  if (unlocked >= total * 0.5) {
    return {
      textKey: 'report.insight.achievements.good',
      args: { unlocked, total },
    }
  }
  return {
    textKey: 'report.insight.achievements.start',
    args: { unlocked, total },
  }
}
