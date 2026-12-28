import { aggregate } from './report/aggregate'
import type { Pet } from '@/api/pets'
import { describe, it, expect } from 'vitest'
import { acquisitionExpense } from './acquisitionExpense'
const july = {start: new Date(2026,6,1), end: new Date(2026,7,1)}
describe('profile acquisition expense', () => {
  it('matches only valid contract dates and includes undated amount in lifetime', () => {
    expect(acquisitionExpense({acquisition_price: 123.4, contract_date:'2026-07-01'}, july)).toBe(123.4)
    expect(acquisitionExpense({acquisition_price: 123.4, contract_date:'2026-08-01'}, july)).toBeNull()
    expect(acquisitionExpense({acquisition_price: 123.4}, july)).toBeNull()
    expect(acquisitionExpense({acquisition_price: 123.4})).toBe(123.4)
    expect(acquisitionExpense({acquisition_price: 0})).toBe(0)
    expect(acquisitionExpense({acquisition_price: -1})).toBeNull()
    expect(acquisitionExpense({acquisition_price: 125, contract_date:'2026-06-31'}, july)).toBeNull()
  })
})

it('annual report assigns acquisition to one month without synthetic count', () => {
 const expenses = [{date:'2026-07-02', category:'food', amount:10}]
 const weights = Array.from({length:20}, (_,i)=>({date:`2026-07-${String(i+1).padStart(2,'0')}`, weight:20}))
 const pet: Pet = {id:'p',name:'QA',type:'parrot',gender:'unknown',created_at:'',updated_at:'',contract_date:'2026-07-01',acquisition_price:125.5}
 const result = aggregate(2026,'p','QA','',weights,expenses,[],[],[],[],pet)
 expect(result.totalExpenses).toBe(1)
 expect(result.monthlyData[6].expenses).toBe(135.5)
 expect(result.monthlyData.reduce((s,m)=>s+m.expenses,0)).toBe(135.5)
 expect(result.topCategories.find(c=>c.category==='acquisition_price')?.count).toBe(0)
 expect(result.prevYear.totalExpenses).toBe(0)
 const next = aggregate(2027,'p','QA','',weights.map(w=>({...w,date:w.date.replace('2026','2027')})),[],[],[],expenses,[],pet)
 expect(next.monthlyData.reduce((s,m)=>s+m.expenses,0)).toBe(0)
 expect(next.prevYear.totalExpenses).toBe(135.5)
})
