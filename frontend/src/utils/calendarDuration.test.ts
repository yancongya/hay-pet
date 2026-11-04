import { describe, expect, it } from 'vitest'
import { calendarDuration, formatCalendarDuration } from './calendarDuration'

describe('pet calendar duration', () => {
  it.each([
    ['2024-04-10', new Date(2026, 10, 3), { years: 2, months: 6 }],
    ['2025-12-20', new Date(2026, 0, 19), { years: 0, months: 0 }],
    ['2025-12-20', new Date(2026, 0, 20), { years: 0, months: 1 }],
    ['2025-12-20', new Date(2026, 11, 20), { years: 1, months: 0 }],
    ['2026-01-31', new Date(2026, 1, 28), { years: 0, months: 0 }],
    ['2027-01-01', new Date(2026, 10, 3), { years: 0, months: 0 }],
  ])('counts completed months from %s', (source, now, expected) => {
    expect(calendarDuration(source, now)).toEqual(expected)
  })

  it('handles missing and invalid dates without leaking NaN to the UI', () => {
    expect(calendarDuration(null)).toBeNull()
    expect(calendarDuration('')).toBeNull()
    expect(calendarDuration('not-a-date')).toBeNull()
  })

  it('uses caller-provided localized age and companionship units', () => {
    const now = new Date(2026, 10, 3)
    expect(formatCalendarDuration('2024-04-10', {
      year: '岁', month: '个月', lessThanMonth: '不足1个月',
    }, now)).toBe('2岁6个月')
    expect(formatCalendarDuration('2024-04-10', {
      year: '年', month: '个月', lessThanMonth: '不足1个月',
    }, now)).toBe('2年6个月')
  })
})
