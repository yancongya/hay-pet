import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { shallowMount } from '@vue/test-utils'
import { nextTick, reactive, ref } from 'vue'
import { createI18n } from 'vue-i18n'
import { parse } from 'vue/compiler-sfc'
import { Tooltip } from 'ant-design-vue'
import type { EventRecord } from '@/api/events'
import type { PetConfig, TaxonomyItem } from '@/api/petConfig'
import { taxonomyLabel } from '@/utils/taxonomyLookup'
import zh from '@/locales/zh-CN'
import en from '@/locales/en'
import DetailsView from './DetailsView.vue'
import source from './DetailsView.vue?raw'

const push = vi.hoisted(() => vi.fn())
const query = vi.hoisted(() => ({} as { type?: string | string[] }))
vi.mock('vue-router', () => ({ useRoute: () => ({ query }), useRouter: () => ({ push }) }))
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
  const date = new Date()
  const currentMonth = `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-06T12:00:00`
  return {
    id: 'event-a', pet_id: 'pet-a', date: currentMonth,
    created_at: currentMonth, description: 'Recorded event',
    record_type: 'checkin', event_category: 'normal', tag_ids: [], ...overrides,
  }
}

function render(locale = 'zh-CN') {
  const i18n = createI18n({ legacy: false, locale, messages: { 'zh-CN': zh, en } })
  const wrapper = shallowMount(DetailsView, { global: {
    plugins: [i18n], renderStubDefaultSlot: true,
    stubs: {
      RecordList: false, RecordRow: false, TimeScopeSelector: false,
      ASpin: { template: '<div><slot /></div>' },
      Tooltip: { props: ['title', 'trigger'], template: '<span><slot /></span>' },
    },
  } })
  wrappers.push(wrapper)
  return { wrapper, i18n }
}

beforeEach(() => {
  vi.clearAllMocks()
  delete query.type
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

describe.each(['zh-CN', 'en'])('details action copy in %s', locale => {
  const expected = locale === 'en' ? {
    disabled: 'Select Weight, Expenses, or Diary first',
    reports: ['Open weight quality report', 'Open expense report', 'Open diary report'],
    latest: 'Go to Latest',
  } : {
    disabled: '请先选择体重秤、口粮钱或小日记',
    reports: ['打开体重质检报告', '打开口粮财务报告', '打开笔记事件画报'],
    latest: '定位到最新',
  }

  it('exposes a localized disabled reason to pointer, touch and keyboard users', async () => {
    const { wrapper } = render(locale)
    const button = wrapper.get<HTMLButtonElement>('.report-entry-btn')
    expect(button.element.disabled).toBe(true)
    expect(button.attributes('aria-label')).toBe(expected.disabled)
    expect(wrapper.get('.report-entry-trigger').attributes('tabindex')).toBe('0')
    expect(wrapper.getComponent(Tooltip).props('title')).toBe(expected.disabled)
    expect(wrapper.getComponent(Tooltip).props('trigger')).toEqual(['hover', 'focus', 'click'])
    await button.trigger('click')
    await wrapper.get('.report-entry-trigger').trigger('click')
    expect(push).not.toHaveBeenCalled()
  })

  it.each(['weight', 'expense', 'event'])('localizes the %s report and preserves its route', async type => {
    const { wrapper } = render(locale)
    const index = ['weight', 'expense', 'event'].indexOf(type)
    await wrapper.findAll('.tf-tab')[index]!.trigger('click')
    const button = wrapper.get<HTMLButtonElement>('.report-entry-btn')
    expect(button.element.disabled).toBe(false)
    expect(button.attributes('aria-label')).toBe(expected.reports[index])
    expect(wrapper.getComponent(Tooltip).props('title')).toBe(expected.reports[index])
    expect(wrapper.find('.report-entry-trigger').exists()).toBe(false)
    await button.trigger('click')
    expect(push).toHaveBeenCalledWith({
      name: 'ReportDetail', params: { type }, query: {
        scope: 'month', year: String(new Date().getFullYear()), month: String(new Date().getMonth() + 1),
      },
    })
    await wrapper.findAll('.tf-tab')[index]!.trigger('click')
    const disabled = wrapper.get<HTMLButtonElement>('.report-entry-btn')
    expect(disabled.element.disabled).toBe(true)
    expect(disabled.attributes('aria-label')).toBe(expected.disabled)
  })

  it('uses domain-neutral latest copy in the actual shared time selector', () => {
    const { wrapper } = render(locale)
    expect(wrapper.get('.scope-latest').attributes('title')).toBe(expected.latest)
  })
})

it('updates both disabled and enabled report copy when the language changes', async () => {
  const { wrapper, i18n } = render()
  i18n.global.locale.value = 'en'
  await nextTick()
  expect(wrapper.get('.report-entry-btn').attributes('aria-label')).toBe('Select Weight, Expenses, or Diary first')
  await wrapper.findAll('.tf-tab')[0]!.trigger('click')
  expect(wrapper.get('.report-entry-btn').attributes('aria-label')).toBe('Open weight quality report')
  i18n.global.locale.value = 'zh-CN'
  await nextTick()
  expect(wrapper.get('.report-entry-btn').attributes('aria-label')).toBe('打开体重质检报告')
  expect(wrapper.get('.scope-latest').attributes('title')).toBe('定位到最新')
})

it('uses the existing secondary text token for detail-page supporting copy', () => {
  // This guards scoped CSS, not computed browser colors or visual acceptance.
  const style = document.createElement('style')
  style.textContent = parse(source).descriptor.styles.map(block => block.content).join('\n')
  document.head.append(style)
  try {
    const rules = Array.from(style.sheet!.cssRules).filter((rule): rule is CSSStyleRule => rule instanceof CSSStyleRule)
    for (const selector of [
      '.record-group :deep(.record-subtitle)', '.record-group :deep(.image-more)',
      '.search-input::placeholder', '.empty-hint', '.loading-indicator', '.no-more', '.log-toggle-btn', '.task-meta',
    ]) {
      const rule = rules.find(rule => rule.selectorText.split(',').map(part => part.trim()).includes(selector))
      expect(rule?.style.getPropertyValue('color'), selector).toBe('var(--color-text-secondary)')
    }
  } finally {
    style.remove()
  }
})

it.each([{ type: 'other' }, { type: ['weight', 'event'] }, { type: 'constructor' }])(
  'ignores unsupported or repeated type filters ($type)', ({ type }) => {
    query.type = type
    records.value = [event()]
    const { wrapper } = render()
    expect(wrapper.findAll('.record-row')).toHaveLength(1)
    expect(wrapper.get<HTMLButtonElement>('.report-entry-btn').element.disabled).toBe(true)
  },
)

it('keeps a valid report filter from the URL', () => {
  query.type = 'expense'
  records.value = [event()]
  const { wrapper } = render()
  expect(wrapper.findAll('.record-row')).toHaveLength(0)
  expect(wrapper.get('.report-entry-btn').attributes('aria-label')).toBe(zh.details.report.expense)
})
