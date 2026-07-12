import { describe, expect, it } from 'vitest'
import { getAnnualReportLink, getInsightReportLink } from './share'

describe('report share links', () => {
  it('encodes real annual report route instead of repository placeholder', () => {
    const link = getAnnualReportLink('pet/小绿', 2026)
    expect(link).toContain('/annual-report?year=2026')
    expect(link).toContain('pet=pet%2F%E5%B0%8F%E7%BB%BF')
    expect(link).not.toContain('github.com')
  })

  it('encodes insight scope and focus date', () => {
    const link = getInsightReportLink('pet-1', 'quarter', '2026-07')
    expect(link).toContain('/insights?pet=pet-1&scope=quarter&date=2026-07')
  })
})
