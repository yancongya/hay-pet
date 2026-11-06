import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { shallowMount } from '@vue/test-utils'
import { nextTick, reactive, ref } from 'vue'
import { createI18n } from 'vue-i18n'
import type { EventRecord } from '@/api/events'
import type { PetConfig, TaxonomyItem } from '@/api/petConfig'
import { taxonomyLabel } from '@/utils/taxonomyLookup'
import zh from '@/locales/zh-CN'
import en from '@/locales/en'
import DetailsView from './DetailsView.vue'

vi.mock('vue-router', () => ({ useRoute: () => ({ query: {} }), useRouter: () => ({ push: vi.fn() }) }))
vi.mock('@/stores/pet', () => ({ usePetStore: () => ({ hasPets: true }) }))
vi.mock('@/stores/weight', () => ({ useWeightStore: () => ({ sortedRecords: { value: [] } }) }))
vi.mock('@/stores/expenses', () => ({ useExpensesStore: () => ({ sortedRecords: { value: [] } }) }))
vi.mock('@/stores/events', () => ({ useEventsStore: () => ({
  sortedRecords: records, pendingTasks: { value: [] },
}) }))
vi.mock('@/stores/settings', () => ({ useSettingsStore: () => settings }))
vi.mock('@/composables/useRecordForm', () => ({ useRecordForm: () => ({ openEdit: vi.fn() }) }))
vi.mock('@/composables/usePetConfig', () => ({ usePetConfig: () => ({
  config, loadPetConfig: vi.fn(),
  getExpenseCategoryLabel: (value: string) => taxonomyLabel(config.value, 'expense', value),
  getEventTypeLabel: (value: string) => taxonomyLabel(config.value, 'event', value),
}) }))
vi.mock('@/composables/useUserTags', () => ({ useUserTags: () => ({
  load: vi.fn(), resolve: (id: string) => ({ label: id === 'tag-a' ? 'Morning routine' : '' }),
}) }))

const records = ref<EventRecord[]>([])
const config = ref<PetConfig | null>(null)
const settings = reactive({
  weightUnit: 'g', showSystemLogs: false,
  setShowSystemLogs(value: boolean) { this.showSystemLogs = value },
})
const wrappers: ReturnType<typeof shallowMount>[] = []

function category(id: string, label: string, extra: Partial<TaxonomyItem> = {}): TaxonomyItem {
  return { id, label, icon: 'NotebookTabs', color: '#123456', sort: 0, enabled: true, ...extra }
}

function configure(items: TaxonomyItem[]) {
  config.value = {
    schema_version: '1.0.0', version: 1, updated_at: '2026-11-06T00:00:00Z',
    units: { weight: 'g', currency: 'CNY' }, types: [], age_stages: [], breeds: [],
    colors: [], avatar_presets: [], record_categories: { event: items },
  }
}

function event(overrides: Partial<EventRecord> = {}): EventRecord {
  return {
    id: 'event-a', pet_id: 'pet-a', date: '2026-11-06T12:00:00',
    created_at: '2026-11-06T12:00:00', description: 'Recorded event',
    record_type: 'checkin', event_category: 'normal', tag_ids: [], ...overrides,
  }
}

function render(locale = 'zh-CN') {
  const i18n = createI18n({ legacy: false, locale, messages: { 'zh-CN': zh, en } })
  const wrapper = shallowMount(DetailsView, { global: {
    plugins: [i18n], renderStubDefaultSlot: true,
    stubs: { RecordList: false, RecordRow: false, ASpin: { template: '<div><slot /></div>' } },
  } })
  wrappers.push(wrapper)
  return { wrapper, i18n }
}

beforeEach(() => {
  vi.clearAllMocks()
  records.value = []
  settings.showSystemLogs = false
  configure([category('custom', 'Custom category')])
})

afterEach(() => wrappers.splice(0).forEach(wrapper => wrapper.unmount()))

describe.each(['zh-CN', 'en'])('details event subtitles in %s', locale => {
  const checkinLabel = locale === 'en' ? en.details.record.checkin : zh.details.record.checkin

  it.each(['normal', undefined, 'legacy_event'])('localizes checkin with event_category=%s', eventCategory => {
    records.value = [event({ event_category: eventCategory, tag_ids: ['tag-a', 'missing-tag'] })]
    const { wrapper } = render(locale)
    expect(wrapper.get('.record-subtitle').text()).toBe(`${checkinLabel} \u00b7 Morning routine`)
    expect(wrapper.get('.record-title').text()).toBe('Recorded event')
  })

  it('keeps the canonical checkin_record label regardless of its record type', () => {
    records.value = [event({ record_type: 'custom', event_category: 'checkin_record' })]
    const { wrapper } = render(locale)
    expect(wrapper.get('.record-subtitle').text()).toBe(checkinLabel)
  })

  describe.each(['loaded', 'missing', 'empty'])('with %s event config', state => {
    it('localizes known old IDs using the existing event categories', () => {
      if (state === 'missing') config.value = null
      if (state === 'empty') configure([])
      records.value = ['wing_clipping', 'vaccination', 'medication'].map((type, index) =>
        event({ id: `event-${index}`, record_type: type }),
      )
      const { wrapper } = render(locale)
      const labels = locale === 'en' ? en.event.type : zh.event.type
      expect(wrapper.findAll('.record-subtitle').map(row => row.text())).toEqual([
        labels.wingClipping, labels.vaccination, labels.medication,
      ])
    })
  })

  it('preserves configured labels, aliases and disabled historical categories', () => {
    configure([
      category('vaccination', 'Configured vaccine', { aliases: ['vaccine'], enabled: false }),
      category('wing_clipping', 'Custom clipping'),
      category('custom', 'Care session'),
      category('checkin', 'Configured check-in'),
    ])
    records.value = ['vaccine', 'wing_clipping', 'custom', 'checkin'].map((type, index) =>
      event({ id: `event-${index}`, record_type: type }),
    )
    const { wrapper } = render(locale)
    expect(wrapper.findAll('.record-subtitle').map(row => row.text())).toEqual([
      'Configured vaccine', 'Custom clipping', 'Care session', 'Configured check-in',
    ])
  })

  it('preserves unknown values and omits an empty category without a dangling separator', () => {
    records.value = ['legacy_custom_id', 'My custom care', ''].map((type, index) =>
      event({ id: `event-${index}`, record_type: type, tag_ids: ['tag-a'] }),
    )
    const { wrapper } = render(locale)
    expect(wrapper.findAll('.record-subtitle').map(row => row.text())).toEqual([
      'legacy_custom_id \u00b7 Morning routine', 'My custom care \u00b7 Morning routine', 'Morning routine',
    ])
  })
})

it('updates fallback subtitles when the locale or configured label changes', async () => {
  records.value = [event(), event({ id: 'event-b', record_type: 'wing_clipping' })]
  const { wrapper, i18n } = render()
  expect(wrapper.findAll('.record-subtitle').map(row => row.text())).toEqual([
    zh.details.record.checkin, zh.event.type.wingClipping,
  ])
  i18n.global.locale.value = 'en'
  await nextTick()
  expect(wrapper.findAll('.record-subtitle').map(row => row.text())).toEqual([
    en.details.record.checkin, en.event.type.wingClipping,
  ])
  configure([category('wing_clipping', 'Updated clipping')])
  await nextTick()
  expect(wrapper.findAll('.record-subtitle').map(row => row.text())).toEqual([
    en.details.record.checkin, 'Updated clipping',
  ])
})

it('keeps checkin tasks out of the timeline and respects the system-log toggle', async () => {
  records.value = [
    event({ id: 'task', event_category: 'checkin_task' }),
    event({ id: 'system', event_category: 'system' }),
  ]
  const { wrapper } = render()
  expect(wrapper.findAll('.record-row')).toHaveLength(0)
  await wrapper.get('.log-toggle-btn').trigger('click')
  expect(wrapper.findAll('.record-row')).toHaveLength(1)
  expect(wrapper.get('.record-subtitle').text()).toBe(zh.details.record.checkin)
})
