import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createPinia, setActivePinia } from 'pinia'
import { useRecordStore } from '@/composables/useRecordStore'
import { usePetStore } from '@/stores/pet'
import { useWeightStore, type WeightRecord } from '@/stores/weight'
import { useExpensesStore, type ExpenseRecord } from '@/stores/expenses'
import { useEventsStore, type EventRecord } from '@/stores/events'
import { MOCK_WEIGHTS, MOCK_EXPENSES, MOCK_EVENTS } from '@/mock/data'

const client = vi.hoisted(() => ({
  get: vi.fn(), post: vi.fn(), put: vi.fn(), delete: vi.fn(),
}))

vi.mock('@/api/client', () => ({ default: client }))
vi.mock('@/composables/usePetConfig', () => ({
  usePetConfig: () => ({ loadPetConfig: async () => {}, eventTypes: { value: [] } }),
}))

type FixtureRecord = WeightRecord & ExpenseRecord & EventRecord

function record(overrides: Partial<FixtureRecord> = {}): FixtureRecord {
  return {
    id: 'record-1', pet_id: 'pet-current', date: '2026-11-03T09:30',
    created_at: '2026-11-03T01:30:00.123456', notes: 'Original', images: ['old.png'],
    weight: 42, unit: 'g', amount: 10, category: 'food',
    record_type: 'checkup', description: 'Original', tag_ids: [],
    ...overrides,
  }
}

function deferred<T>() {
  let resolve!: (value: T) => void
  const promise = new Promise<T>(resolvePromise => { resolve = resolvePromise })
  return { promise, resolve }
}

let token: string | null

beforeEach(() => {
  vi.resetAllMocks()
  token = 'unit-test-token'
  vi.mocked(localStorage.getItem).mockImplementation(key => key === 'access_token' ? token : null)
  setActivePinia(createPinia())
  usePetStore().setActivePet('pet-current')
})

const cases = [
  { name: 'weight', path: 'weights', useStore: useWeightStore, mockData: MOCK_WEIGHTS, fields: { weight: 44, unit: 'g' as const } },
  { name: 'expense', path: 'expenses', useStore: useExpensesStore, mockData: MOCK_EXPENSES, fields: { amount: 12, category: 'medical' } },
  {
    name: 'event', path: 'events', useStore: useEventsStore, mockData: MOCK_EVENTS,
    fields: {
      record_type: 'checkup', description: 'Edited', tag_ids: ['tag-1'],
      event_category: 'checkin_task' as const, recurrence_type: 'weekly' as const,
      recurrence_interval: 2, reminder_time: '08:30', next_due_date: '2026-11-04',
    },
  },
]

describe.each(cases)('$name configured record mutations', ({ useStore, path, mockData, fields }) => {
  beforeEach(() => { useStore().records.value = [] })

  it('PUTs the nested endpoint and applies only the successful server response', async () => {
    const store = useStore()
    const original = record()
    store.records.value = [original]
    const changes = { ...fields, notes: 'Edited', images: ['new.png'], date: '2026-11-03T09:31' }
    const response = record({ ...changes, notes: 'Server normalized', created_at: original.created_at })
    const pending = deferred<FixtureRecord>()
    client.put.mockReturnValueOnce(pending.promise)

    const update = store.updateRecord(original.id, {
      ...changes, id: 'wrong-id', pet_id: 'wrong-pet', created_at: 'wrong-time', updated_at: 'wrong-time',
    })
    expect(client.put).toHaveBeenCalledExactlyOnceWith(`/pets/pet-current/${path}/record-1`, changes)
    expect(store.loading.value).toBe(true)
    expect(store.records.value).toEqual([original])
    pending.resolve(response)
    expect(await update).toEqual(response)
    expect(store.records.value).toEqual([response])
    expect(store.loading.value).toBe(false)
    expect(store.error.value).toBeNull()

    client.get.mockResolvedValueOnce([response])
    await store.fetchRecords()
    expect(client.get).toHaveBeenCalledWith(`/pets/pet-current/${path}`)
    expect(store.getById(original.id)).toEqual(response)
  })

  it('retains data and reports update failure without local fallback', async () => {
    const store = useStore()
    const original = record()
    store.records.value = [original]
    client.put.mockRejectedValueOnce(new Error('Update failed'))

    expect(await store.updateRecord(original.id, { notes: 'Unsaved' })).toBeNull()
    expect(client.put).toHaveBeenCalledExactlyOnceWith(`/pets/pet-current/${path}/record-1`, { notes: 'Unsaved' })
    expect(store.records.value).toEqual([original])
    expect(store.loading.value).toBe(false)
    expect(store.error.value).toBe('Update failed')

    client.put.mockResolvedValueOnce(record({ notes: 'Saved' }))
    expect(await store.updateRecord(original.id, { notes: 'Saved' })).not.toBeNull()
    expect(store.error.value).toBeNull()
  })

  it('DELETEs the nested endpoint and retains data until success', async () => {
    const store = useStore()
    const original = record()
    const otherPet = record({ pet_id: 'pet-other', notes: 'Other pet' })
    store.records.value = [otherPet, original]
    const pending = deferred<void>()
    client.delete.mockReturnValueOnce(pending.promise)

    const deletion = store.deleteRecord(original.id)
    expect(client.delete).toHaveBeenCalledExactlyOnceWith(`/pets/pet-current/${path}/record-1`)
    expect(store.records.value).toEqual([otherPet, original])
    expect(store.loading.value).toBe(true)
    usePetStore().setActivePet('pet-other')
    pending.resolve()
    expect(await deletion).toBe(true)
    expect(store.records.value).toEqual([otherPet])
    expect(store.loading.value).toBe(false)
  })

  it('returns false and retains data when DELETE fails', async () => {
    const store = useStore()
    const original = record()
    store.records.value = [original]
    client.delete.mockRejectedValueOnce(new Error('Delete failed'))

    expect(await store.deleteRecord(original.id)).toBe(false)
    expect(client.delete).toHaveBeenCalledExactlyOnceWith(`/pets/pet-current/${path}/record-1`)
    expect(store.records.value).toEqual([original])
    expect(store.error.value).toBe('Delete failed')
    expect(store.loading.value).toBe(false)

    client.delete.mockResolvedValueOnce(undefined)
    expect(await store.deleteRecord(original.id)).toBe(true)
    expect(store.error.value).toBeNull()
    expect(store.records.value).toEqual([])
  })

  it('never uses a matching mock record while authenticated', async () => {
    const demoPet = Object.keys(mockData)[0]!
    const demoRecord = mockData[demoPet]![0]!
    usePetStore().setActivePet(demoPet)
    const store = useStore()
    client.put.mockRejectedValueOnce(new Error('Record not found'))
    client.delete.mockRejectedValueOnce(new Error('Record not found'))

    expect(await store.updateRecord(demoRecord.id, { notes: 'Do not fabricate' })).toBeNull()
    expect(client.put).toHaveBeenCalledWith(`/pets/${demoPet}/${path}/${demoRecord.id}`, { notes: 'Do not fabricate' })
    expect(await store.deleteRecord(demoRecord.id)).toBe(false)
    expect(store.records.value).toEqual([])
    expect(store.currentRecords.value).toEqual([])
  })

  it('updates only the requested pet after switching pets and replacing the cache in flight', async () => {
    const store = useStore()
    const original = record()
    const otherPet = record({ pet_id: 'pet-other', notes: 'Other pet' })
    store.records.value = [original, otherPet]
    const pending = deferred<FixtureRecord>()
    client.put.mockReturnValueOnce(pending.promise)
    const update = store.updateRecord(original.id, { notes: 'Saved' })

    usePetStore().setActivePet('pet-other')
    store.records.value = [otherPet, original]
    const response = record({ notes: 'Saved' })
    pending.resolve(response)
    expect(await update).toEqual(response)
    expect(store.records.value).toEqual([otherPet, response])
    expect(store.currentRecords.value).toEqual([otherPet])
    expect(client.put).toHaveBeenCalledWith(`/pets/pet-current/${path}/record-1`, { notes: 'Saved' })
  })

  it.each([{ id: 'wrong-id' }, { pet_id: 'pet-other' }])('rejects mismatched response identity %j', async identity => {
    const store = useStore()
    const original = record()
    store.records.value = [original]
    client.put.mockResolvedValueOnce(record({ ...identity, notes: 'Wrong response' }))

    expect(await store.updateRecord(original.id, { notes: 'Requested' })).toBeNull()
    expect(store.records.value).toEqual([original])
    expect(store.error.value).toBeTruthy()
  })

  it.each(['demo-token', null])('preserves local update/delete behavior with token %s', async localToken => {
    token = localToken
    const store = useStore()
    const original = record()
    const otherPet = record({ pet_id: 'pet-other', notes: 'Other pet' })
    store.records.value = [otherPet, original]

    const updated = await store.updateRecord(original.id, { notes: 'Local', pet_id: 'wrong-pet' })
    expect(updated).toMatchObject({ id: original.id, pet_id: original.pet_id, notes: 'Local' })
    expect(store.records.value[0]).toEqual(otherPet)
    expect(await store.deleteRecord(original.id)).toBe(true)
    expect(store.records.value).toEqual([otherPet])
    expect(client.put).not.toHaveBeenCalled()
    expect(client.delete).not.toHaveBeenCalled()
  })

  it('still edits seeded mock records locally in demo mode', async () => {
    token = 'demo-token'
    const demoPet = Object.keys(mockData)[0]!
    const demoRecord = mockData[demoPet]![0]!
    usePetStore().setActivePet(demoPet)
    const store = useStore()

    expect(await store.updateRecord(demoRecord.id, { notes: 'Demo edit' })).toMatchObject({
      id: demoRecord.id, pet_id: demoPet, notes: 'Demo edit',
    })
    expect(client.put).not.toHaveBeenCalled()
  })
})

it('does not mutate local or mock records without a configured API when authenticated', async () => {
  const original = record()
  const store = useRecordStore<FixtureRecord>({
    type: 'no-api-mutations', idPrefix: 'test', mockData: { 'pet-current': [record({ id: 'mock-only' })] },
  })
  store.records.value = [original]

  expect(await store.updateRecord(original.id, { notes: 'Unsaved' })).toBeNull()
  expect(await store.updateRecord('mock-only', { notes: 'Unsaved' })).toBeNull()
  expect(await store.deleteRecord(original.id)).toBe(false)
  expect(store.records.value).toEqual([original])
})
