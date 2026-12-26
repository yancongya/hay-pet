import { flushPromises, shallowMount } from '@vue/test-utils'
import { createI18n } from 'vue-i18n'
import { ref } from 'vue'
import Antd, { message } from 'ant-design-vue'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import zh from '@/locales/zh-CN'
import RecordForm from './RecordForm.vue'

const mocks = vi.hoisted(() => ({
  update: vi.fn(), create: vi.fn(), photos: vi.fn(),
  weightUpdate: vi.fn(), weightCreate: vi.fn(), weightUnit: 'g' as 'g' | 'kg' | 'lb',
}))
vi.mock('@/stores/weight', () => ({ useWeightStore: () => ({ updateRecord: mocks.weightUpdate, addRecord: mocks.weightCreate }) }))
vi.mock('@/stores/expenses', () => ({ useExpensesStore: () => ({}) }))
vi.mock('@/stores/events', () => ({ useEventsStore: () => ({ updateRecord: mocks.update, addRecord: mocks.create }) }))
vi.mock('@/stores/photos', () => ({ usePhotosStore: () => ({ syncFromRecord: mocks.photos }) }))
vi.mock('@/stores/settings', () => ({ useSettingsStore: () => ({ get weightUnit() { return mocks.weightUnit } }) }))
vi.mock('@/composables/usePetConfig', () => ({ usePetConfig: () => ({
  loadPetConfig: vi.fn().mockResolvedValue(undefined), expenseCategories: ref([]),
  eventTypes: ref([{ id: 'online_lesson', label: 'Lesson', icon: 'Music', color: '#123456' }]),
}) }))
vi.mock('@/composables/useUserTags', () => ({ useUserTags: () => ({ tags: ref([]), load: vi.fn().mockResolvedValue(undefined) }) }))

const record = (event_category: string) => ({
  id: 'event-a', pet_id: 'pet-a', record_type: 'online_lesson', event_category,
  description: 'Playback description', notes: 'Separate note', date: '2026-11-03T10:00:00',
  metadata: { played_seconds: 125, loop_count: 3 }, images: [], tag_ids: ['tag-a'],
  recurrence_type: 'weekly', recurrence_interval: 2, reminder_time: '09:30',
  total_checkins: 7, missed_count: 2, streak: 3, next_due_date: '2026-11-10',
});

async function editor(existing?: any, type: 'weight' | 'expense' | 'event' = 'event') {
  const wrapper = shallowMount(RecordForm, {
    props: { open: false, editType: type, defaultType: type, editRecord: existing },
    global: {
      plugins: [Antd, createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } })],
      renderStubDefaultSlot: true,
      stubs: { teleport: true, ATextarea: {
        props: ['value'], emits: ['update:value'],
        template: '<textarea :value="value" @input="$emit(\'update:value\', $event.target.value)" />',
      }, AInputNumber: {
        props: ['value', 'precision', 'step'], emits: ['update:value'],
        template: '<input class="tx-big-num" :value="value" @input="$emit(\'update:value\', Number($event.target.value))" />',
      } },
    },
  });
  await wrapper.setProps({ open: true });
  await flushPromises();
  return wrapper;
}

beforeEach(() => {
  vi.clearAllMocks();
  vi.spyOn(message, 'warning').mockImplementation(vi.fn());
  vi.spyOn(message, 'success').mockImplementation(vi.fn());
  vi.spyOn(message, 'error').mockImplementation(vi.fn());
  vi.mocked(localStorage.getItem).mockReturnValue(null);
  mocks.update.mockResolvedValue({ id: 'event-a' });
  mocks.create.mockResolvedValue({ id: 'event-new' });
  mocks.weightUpdate.mockResolvedValue({ id: 'weight-a' });
  mocks.weightCreate.mockResolvedValue({ id: 'weight-new' });
  mocks.weightUnit = 'g';
});

describe('event editor payload', () => {
  it.each(['normal', 'system', 'checkin_record', 'checkin_task'])(
    'preserves hidden fields and statistics when editing %s', async category => {
      const original = record(category);
      const wrapper = await editor(original);
      try {
        expect((wrapper.get('textarea').element as HTMLTextAreaElement).value).toBe(original.description);
        await wrapper.get('textarea').setValue('Updated description');
        await wrapper.get('.tx-btn.save').trigger('click');
        await flushPromises();
        expect(mocks.update).toHaveBeenCalledOnce();
        const [id, payload] = mocks.update.mock.calls[0]!;
        expect(id).toBe(original.id);
        expect(payload).toMatchObject({ description: 'Updated description', notes: original.notes,
          event_category: category, tag_ids: original.tag_ids });
        for (const key of ['total_checkins', 'missed_count', 'streak', 'next_due_date', 'metadata', 'parent_task_id', 'checkin_date']) {
          expect(payload).not.toHaveProperty(key);
        }
        expect(wrapper.emitted('saved')).toHaveLength(1);
      } finally { wrapper.unmount(); }
    },
  );

  it('disables recurrence without resetting history when changing a task to an event', async () => {
    const wrapper = await editor(record('checkin_task'));
    try {
      await wrapper.get('.tx-toggle-option').trigger('click');
      await wrapper.get('.tx-btn.save').trigger('click');
      await flushPromises();
      expect(mocks.update).toHaveBeenCalledWith('event-a', expect.objectContaining({
        event_category: 'normal', recurrence_type: 'none', recurrence_interval: 1,
        reminder_time: null, next_due_date: null,
      }));
      expect(mocks.update.mock.calls[0]![1]).not.toHaveProperty('total_checkins');
    } finally { wrapper.unmount(); }
  });

  it('initializes counters only for a newly created task', async () => {
    const wrapper = await editor();
    try {
      await wrapper.get('.tx-cat').trigger('click');
      await wrapper.findAll('.tx-toggle-option')[1]!.trigger('click');
      await wrapper.findAll('.tx-recurrence-btn')[1]!.trigger('click');
      await wrapper.get('textarea').setValue('New task');
      await wrapper.get('.tx-btn.save').trigger('click');
      await flushPromises();
      expect(mocks.create).toHaveBeenCalledWith(expect.objectContaining({
        event_category: 'checkin_task', total_checkins: 0, missed_count: 0, streak: 0,
      }));
    } finally { wrapper.unmount(); }
  });
});

describe('weight editor units', () => {
  const weightRecord = (overrides: Record<string, unknown> = {}) => ({
    id: 'weight-a', pet_id: 'pet-a', weight: 2, unit: 'kg', date: '2026-11-03T10:00:00',
    notes: 'Original note', images: [], ...overrides,
  })

  it('converts the saved value to grams when creating a record', async () => {
    mocks.weightUnit = 'kg'
    const wrapper = await editor(undefined, 'weight')
    try {
      await wrapper.get('.tx-big-num').setValue('2.34567')
      await wrapper.get('textarea').setValue('New weight')
      await wrapper.get('.tx-btn.save').trigger('click')
      await flushPromises()
      expect(mocks.weightCreate).toHaveBeenCalledWith(expect.objectContaining({
        weight: 2345.67, unit: 'g', notes: 'New weight',
      }))
    } finally { wrapper.unmount() }
  })

  it('preserves the exact original value and unit when editing only notes', async () => {
    mocks.weightUnit = 'lb'
    const original = weightRecord({ weight: 1.23456789, unit: 'kg' })
    const wrapper = await editor(original, 'weight')
    try {
      const field = wrapper.get('.tx-big-num')
      expect((field.element as HTMLInputElement).value).toBe('2.72176')
      await field.setValue('2.72176') // Ant InputNumber emits the rounded display value on blur.
      await wrapper.get('textarea').setValue('Updated note')
      await wrapper.get('.tx-btn.save').trigger('click')
      await flushPromises()
      expect(mocks.weightUpdate).toHaveBeenCalledWith('weight-a', expect.objectContaining({
        weight: original.weight, unit: original.unit, notes: 'Updated note',
      }))
    } finally { wrapper.unmount() }
  })

  it('uses the unit captured when editing began and stores an edited value in grams', async () => {
    mocks.weightUnit = 'lb'
    const wrapper = await editor(weightRecord(), 'weight')
    try {
      const input = wrapper.get('.tx-big-num')
      expect(wrapper.get('.tx-unit-label').text()).toBe('lb')
      await input.setValue('5.5')
      mocks.weightUnit = 'kg'
      await wrapper.get('textarea').setValue('Changed weight')
      await wrapper.get('.tx-btn.save').trigger('click')
      await flushPromises()
      const payload = mocks.weightUpdate.mock.calls[0]![1]
      expect(payload.unit).toBe('g')
      expect(payload.weight).toBeCloseTo(2494.758035, 6)
    } finally { wrapper.unmount() }
  })
})
