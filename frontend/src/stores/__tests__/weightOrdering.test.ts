import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, setActivePinia } from 'pinia'
import { weightApi, type WeightRecord } from '@/api/weight'
import { usePetStore } from '@/stores/pet'
import { useWeightStore } from '@/stores/weight'

vi.mock('@/api/weight', () => ({
  weightApi: { list: vi.fn(), create: vi.fn(), update: vi.fn(), delete: vi.fn() },
}))

const petId = 'ordering-pet'
const tiedDate = '2026-11-03T09:30'

function record(id: string, overrides: Partial<WeightRecord> = {}): WeightRecord {
  return {
    id,
    pet_id: petId,
    date: tiedDate,
    weight: 42,
    created_at: '2026-11-03T01:30:00.123456',
    ...overrides,
  }
}

describe('latest weight ordering', () => {
  beforeEach(() => {
    vi.resetAllMocks()
    vi.mocked(localStorage.getItem).mockImplementation(key =>
      key === 'access_token' ? 'unit-test-token' : null,
    )
    setActivePinia(createPinia())
    usePetStore().setActivePet(petId)
    useWeightStore().records.value = []
  })

  it('compares mixed units in grams without rewriting original records on refresh', async () => {
    const original = record('old', { weight: 2, unit: 'kg', date: '2026-11-01' })
    const latest = record('new', { weight: 1, unit: 'lb' })
    vi.mocked(weightApi.list).mockResolvedValue([original, latest])
    const store = useWeightStore()
    for (let i = 0; i < 2; i++) {
      await store.fetchRecords()
      expect(store.latestWeight.value).toBeCloseTo(453.59237, 5)
      expect(store.weightChange.value?.value).toBeCloseTo(-1546.40763, 5)
      expect(store.averageWeight.value).toBe(1226.8)
      expect(store.sortedRecords.value[1]).toMatchObject({ weight: 2000, unit: 'g' })
      expect(store.getById('old')).toMatchObject({ weight: 2, unit: 'kg' })
    }
  })

  it('keeps the newer creation latest after adding, updating and reloading tied dates', async () => {
    const older = record('z-older')
    const newer = record('a-newer', { weight: 44, created_at: '2026-11-03T01:30:10' })
    vi.mocked(weightApi.list).mockResolvedValue([older])
    vi.mocked(weightApi.create).mockResolvedValue(newer)
    const store = useWeightStore()
    await store.fetchRecords()
    await store.addRecord({ date: tiedDate, weight: 44 })
    expect(store.latestWeight.value).toBe(44)

    vi.mocked(weightApi.list).mockResolvedValue([older, newer])
    await store.fetchRecords()
    expect(store.latest.value?.id).toBe(newer.id)
    expect(store.latestWeight.value).toBe(44)
    expect(store.weightChange.value?.value).toBe(2)
    expect(store.records.value.map(item => item.id)).toEqual([older.id, newer.id])

    vi.mocked(weightApi.update).mockResolvedValueOnce({ ...older, weight: 99 })
    const updatedOlder = await store.updateRecord(older.id, { weight: 99 })
    expect(updatedOlder?.created_at).toBe(older.created_at)
    expect(store.latestWeight.value).toBe(44)
    vi.mocked(weightApi.update).mockResolvedValueOnce({ ...newer, weight: 45 })
    const updatedNewer = await store.updateRecord(newer.id, { weight: 45 })
    expect(updatedNewer?.created_at).toBe(newer.created_at)
    expect(store.latestWeight.value).toBe(45)

    vi.mocked(weightApi.list).mockResolvedValue([
      { ...older, weight: 99 }, { ...newer, weight: 45 },
    ])
    const reloadedStore = useWeightStore()
    await reloadedStore.fetchRecords()
    expect(reloadedStore.latest.value?.id).toBe(newer.id)
    expect(reloadedStore.latestWeight.value).toBe(45)
    expect(reloadedStore.weightChange.value?.value).toBe(-54)
  })

  it('preserves backend microseconds when creation times differ within one millisecond', async () => {
    const older = record('z-older')
    const newer = record('a-newer', { weight: 44, created_at: '2026-11-03T01:30:00.123457' })
    vi.mocked(weightApi.list).mockResolvedValue([older, newer])
    const store = useWeightStore()
    await store.fetchRecords()
    expect(store.latest.value?.id).toBe(newer.id)
    expect(store.latestWeight.value).toBe(44)
  })

  it('breaks exact timestamp ties by descending ID regardless of reload order', async () => {
    const lower = record('A-weight', { weight: 42 })
    const higher = record('a-weight', { weight: 44 })
    const store = useWeightStore()
    for (const records of [[lower, higher], [higher, lower]]) {
      vi.mocked(weightApi.list).mockResolvedValue(records)
      await store.fetchRecords()
      expect(store.sortedRecords.value.map(item => item.id)).toEqual([higher.id, lower.id])
      expect(store.latestWeight.value).toBe(44)
      vi.mocked(weightApi.update).mockResolvedValueOnce({ ...lower, weight: 99 })
      await store.updateRecord(lower.id, { weight: 99 })
      expect(store.latest.value?.id).toBe(higher.id)
    }
  })

  it('prioritizes date and reorders an update into a tied date before and after reload', async () => {
    const current = record('a-current')
    const backdated = record('z-backdated', {
      date: '2026-11-03T09:29', weight: 44, created_at: '2026-11-03T01:31:00',
    })
    vi.mocked(weightApi.list).mockResolvedValue([backdated, current])
    const store = useWeightStore()
    await store.fetchRecords()
    expect(store.latest.value?.id).toBe(current.id)

    vi.mocked(weightApi.update).mockResolvedValueOnce({ ...backdated, date: tiedDate })
    await store.updateRecord(backdated.id, { date: tiedDate })
    expect(store.latestWeight.value).toBe(44)
    vi.mocked(weightApi.list).mockResolvedValue([
      current, { ...backdated, date: tiedDate },
    ])
    await store.fetchRecords()
    expect(store.latest.value?.id).toBe(backdated.id)
  })

  it('falls back to ID for legacy records without created_at and keeps dated creations first', () => {
    const store = useWeightStore()
    store.records.value = [
      { ...record('legacy-a'), created_at: undefined },
      { ...record('legacy-z'), created_at: undefined },
      record('created'),
    ]
    expect(store.sortedRecords.value.map(item => item.id)).toEqual([
      'created', 'legacy-z', 'legacy-a',
    ])
  })

  it('keeps empty and active-pet latest projections isolated', () => {
    const store = useWeightStore()
    expect(store.latestWeight.value).toBeNull()
    store.records.value = [
      record('other-pet', { pet_id: 'other', date: '2026-11-04T09:30', weight: 99 }),
      record('current'),
    ]
    expect(store.latest.value?.id).toBe('current')
    usePetStore().setActivePet('empty')
    expect(store.latestWeight.value).toBeNull()
  })
})
