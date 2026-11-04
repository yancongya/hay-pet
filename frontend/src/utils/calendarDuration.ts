import dayjs from 'dayjs'

export function calendarDuration(dateText: string | null | undefined, now = new Date()) {
  if (!dateText) return null
  const start = dayjs(dateText)
  const end = dayjs(now)
  if (!start.isValid() || !end.isValid()) return null
  // Count completed calendar months, matching Flutter's pet duration helpers.
  const totalMonths = Math.max(0,
    (end.year() - start.year()) * 12 + end.month() - start.month()
      - (end.date() < start.date() ? 1 : 0))
  return { years: Math.floor(totalMonths / 12), months: totalMonths % 12 }
}

export function formatCalendarDuration(
  dateText: string | null | undefined,
  labels: { year: string; month: string; lessThanMonth: string },
  now = new Date(),
) {
  const duration = calendarDuration(dateText, now)
  if (!duration) return null
  const { years, months } = duration
  if (years === 0 && months === 0) return labels.lessThanMonth
  return `${years ? years + labels.year : ''}${months ? months + labels.month : ''}`
}
