import { flushPromises, mount } from '@vue/test-utils'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import PetConfigManagementView from './PetConfigManagementView.vue'

const mocks = vi.hoisted(() => ({
  api: { get: vi.fn(), history: vi.fn(), catalogUpgradePreview: vi.fn(), applyCatalogUpgrade: vi.fn(), patchAccountAvatar: vi.fn(), update: vi.fn() },
  confirm: vi.fn(),
  refreshEffective: vi.fn(),
  effectiveConfig: { value: null as any },
  warning: vi.fn(),
  info: vi.fn(),
  success: vi.fn(),
  error: vi.fn(),
  auth: { isAdmin: true },
}))
vi.mock('@/api/petConfig', () => ({ petConfigApi: mocks.api }))
vi.mock('@/api/client', () => ({ isDemoMode: () => false }))
vi.mock('@/stores/auth', () => ({ useAuthStore: () => mocks.auth }))
vi.mock('@/composables/usePetConfig', () => ({ usePetConfig: () => ({ loadPetConfig: mocks.refreshEffective, config: mocks.effectiveConfig }) }))
vi.mock('ant-design-vue', () => ({ Modal: { confirm: mocks.confirm },
  message: { warning: mocks.warning, info: mocks.info, success: mocks.success, error: mocks.error } }))
vi.mock('@/components/common/MediaDisplay.vue', () => ({ default: { template: '<span />' } }))
vi.mock('@/components/settings/HealthMetricGuidance.vue', () => ({ default: { template: '<span />' } }))
vi.mock('@/components/layout/SettingsPageLayout.vue', () => ({ default: { template: '<main><slot name="actions"/><slot/></main>' } }))

const config = {
  schema_version: '1.0.0', version: 7, catalog_revision: 1,
  updated_at: '2026-12-27T00:00:00Z', units: { weight: 'g' },
  types: [{ id: 'cat', label: '猫', icon: 'Cat', enabled: true }],
  age_stages: [], breeds: [], colors: [], avatar_presets: [],
  record_categories: { expense: [], event: [], photo_tags: [] },
}
const plan = { current_version: 7, from_catalog_revision: 1, to_catalog_revision: 2,
  available: true, added: { breeds: ['ragdoll'], colors: ['silver'] }, skipped: [] }

async function mounted() {
  const wrapper = mount(PetConfigManagementView)
  await flushPromises()
  return wrapper
}

function button(wrapper: Awaited<ReturnType<typeof mounted>>) {
  const match = wrapper.findAll('button').find(item => item.text().includes('预设升级'))
  expect(match).toBeDefined()
  return match!
}

describe('admin catalog upgrade preview and apply', () => {
  beforeEach(() => {
    vi.resetAllMocks()
    mocks.auth.isAdmin = true
    mocks.effectiveConfig.value = { account_override_version: 3, account_avatar_presets: [{ id: 'mine', name: '私有头像', asset: '/uploads/defaults/accounts/example/avatar.png', sort: 10, enabled: true }] }
    mocks.api.get.mockResolvedValue(structuredClone(config))
    mocks.api.history.mockResolvedValue([])
    mocks.api.catalogUpgradePreview.mockResolvedValue(plan)
    mocks.api.applyCatalogUpgrade.mockResolvedValue({ config: { ...config, version: 8, catalog_revision: 2 }, summary: plan })
    mocks.api.patchAccountAvatar.mockResolvedValue({ ...config, account_override_version: 4 })
  })

  it('does not apply until the administrator confirms the exact preview', async () => {
    const wrapper = await mounted()
    try {
      await button(wrapper).trigger('click')
      await flushPromises()
      expect(mocks.api.catalogUpgradePreview).toHaveBeenCalledTimes(1)
      expect(mocks.api.applyCatalogUpgrade).not.toHaveBeenCalled()
      const pending = mocks.confirm.mock.calls[0]?.[0]
      expect(pending).toBeDefined()
      await pending.onOk()
      await flushPromises()
      expect(mocks.api.applyCatalogUpgrade).toHaveBeenCalledExactlyOnceWith(plan)
      expect(wrapper.text()).toContain('v8')
      expect(mocks.refreshEffective).toHaveBeenCalledWith(true)
    } finally { wrapper.unmount() }
  })

  it('refuses to overwrite an unsaved draft', async () => {
    const wrapper = await mounted()
    try {
      await wrapper.findAll('.type-grid input')[1]!.setValue('猫（草稿）')
      await button(wrapper).trigger('click')
      await flushPromises()
      expect(mocks.warning).toHaveBeenCalled()
      expect(mocks.api.catalogUpgradePreview).not.toHaveBeenCalled()
      expect(mocks.api.applyCatalogUpgrade).not.toHaveBeenCalled()
    } finally { wrapper.unmount() }
  })

  it('ordinary accounts can rename and retire only their private avatar through the versioned endpoint', async () => {
    mocks.auth.isAdmin = false
    const wrapper = await mounted()
    const prompt = vi.spyOn(window, 'prompt').mockReturnValue('新头像')
    try {
      const tab = wrapper.findAll('button').find(item => item.text().includes('默认头像'))!
      await tab.trigger('click')
      await flushPromises()
      expect(wrapper.text()).toContain('我的头像预设')
      expect(wrapper.text()).toContain('私有头像')
      await wrapper.findAll('button').find(item => item.text() === '改名')!.trigger('click')
      await flushPromises()
      expect(mocks.api.patchAccountAvatar).toHaveBeenCalledWith('mine', { expected_version: 3, name: '新头像' })
      await wrapper.findAll('button').find(item => item.text() === '停用')!.trigger('click')
      await flushPromises()
      expect(mocks.api.patchAccountAvatar).toHaveBeenCalledTimes(1)
      await mocks.confirm.mock.calls.at(-1)![0].onOk()
      expect(mocks.api.patchAccountAvatar).toHaveBeenLastCalledWith('mine', { expected_version: 3, enabled: false })
    } finally { prompt.mockRestore(); wrapper.unmount() }
  })

  it('hides upgrade controls from ordinary accounts', async () => {
    mocks.auth.isAdmin = false
    const wrapper = await mounted()
    try { expect(wrapper.findAll('button').some(item => item.text().includes('预设升级'))).toBe(false) }
    finally { wrapper.unmount() }
  })
})
