import { flushPromises, mount } from '@vue/test-utils'
import { createI18n } from 'vue-i18n'
import Antd from 'ant-design-vue'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import zh from '@/locales/zh-CN'
import MemberManagementView from './MemberManagementView.vue'

const mocks = vi.hoisted(() => ({
  get: vi.fn(), post: vi.fn(), replace: vi.fn(),
  auth: { isLoggedIn: true, isAdmin: true, user: { id: 'operator' }, logout: vi.fn() },
}))
vi.mock('@/api/client', () => ({ default: { get: mocks.get, post: mocks.post } }))
vi.mock('@/stores/auth', () => ({ useAuthStore: () => mocks.auth }))
vi.mock('vue-router', () => ({ useRouter: () => ({ replace: mocks.replace }) }))

const members = ['operator', 'target', 'unrelated'].map(id => ({
  id, username: id, email: `${id}@example.com`, is_admin: id === 'operator',
  is_enabled: true, is_active: true, created_at: '2026-11-03T00:00:00Z',
}))
const render = () => mount(MemberManagementView, { global: {
  plugins: [Antd, createI18n({ legacy: false, locale: 'zh-CN', messages: { 'zh-CN': zh } })],
  stubs: { teleport: true },
} })

beforeEach(() => {
  vi.clearAllMocks()
  mocks.auth.isAdmin = true
  mocks.get.mockImplementation((path: string) => Promise.resolve(
    path === '/auth/members' ? members : { items: [] },
  ))
  mocks.post.mockResolvedValue({ message: '密码已修改' })
})

describe('member password actions', () => {
  it('sends the selected member ID, never the operator password endpoint', async () => {
    const wrapper = render()
    await flushPromises()
    await wrapper.findAll('.member-row')[1].get('button[title="修改密码"]').trigger('click')
    expect(wrapper.get('.dialog-hint').text()).toContain('target')
    await wrapper.get('input[placeholder="输入新密码（至少6位）"]').setValue('replacement123')
    await wrapper.get('input[placeholder="再次输入新密码"]').setValue('replacement123')
    await wrapper.get('.dialog-footer .ant-btn-primary').trigger('click')
    await flushPromises()
    expect(mocks.post.mock.calls).toEqual([
      ['/auth/members/target/password', { new_password: 'replacement123' }],
    ])
    expect(wrapper.find('.dialog-overlay').exists()).toBe(false)
    wrapper.unmount()
  })

  it('reuses the own-password dialog and sends the required old password', async () => {
    const wrapper = render()
    await flushPromises()
    await wrapper.findAll('.member-row')[0].get('button[title="修改密码"]').trigger('click')
    await wrapper.get('.dialog-footer .ant-btn-primary').trigger('click')
    expect(mocks.post).not.toHaveBeenCalled()
    expect(wrapper.get('.error-text').text()).toContain('当前密码')
    await wrapper.get('input[placeholder="输入当前密码"]').setValue('original123')
    await wrapper.get('input[placeholder="输入新密码（至少6位）"]').setValue('replacement123')
    await wrapper.get('input[placeholder="再次输入新密码"]').setValue('replacement123')
    await wrapper.get('.dialog-footer .ant-btn-primary').trigger('click')
    await flushPromises()
    expect(mocks.post.mock.calls).toEqual([
      ['/auth/change-password', { old_password: 'original123', new_password: 'replacement123' }],
    ])
    expect(mocks.auth.logout).toHaveBeenCalledOnce()
    expect(mocks.replace).toHaveBeenCalledWith('/login')
    wrapper.unmount()
  })

  it('keeps failed reset input and prevents mismatched confirmation', async () => {
    mocks.post.mockRejectedValue(new Error('offline'))
    const wrapper = render()
    await flushPromises()
    await wrapper.findAll('.member-row')[2].get('button[title="修改密码"]').trigger('click')
    await wrapper.get('input[placeholder="输入新密码（至少6位）"]').setValue('replacement123')
    await wrapper.get('.dialog-footer .ant-btn-primary').trigger('click')
    expect(mocks.post).not.toHaveBeenCalled()
    await wrapper.get('input[placeholder="再次输入新密码"]').setValue('replacement123')
    await wrapper.get('.dialog-footer .ant-btn-primary').trigger('click')
    await flushPromises()
    expect(wrapper.get('.dialog-hint').text()).toContain('unrelated')
    expect((wrapper.get('input').element as HTMLInputElement).value).toBe('replacement123')
    wrapper.unmount()
  })

  it('does not load administrator data for a regular member', async () => {
    mocks.auth.isAdmin = false
    const wrapper = render()
    await flushPromises()
    expect(mocks.replace).toHaveBeenCalledWith('/settings')
    expect(mocks.get).not.toHaveBeenCalled()
    expect(wrapper.find('.member-list').exists()).toBe(false)
    wrapper.unmount()
  })

  it('does not switch target while a previous member reset is pending', async () => {
    let finish!: (value: { message: string }) => void
    mocks.post.mockReturnValue(new Promise(resolve => { finish = resolve }))
    const wrapper = render()
    await flushPromises()
    await wrapper.findAll('.member-row')[1].get('button[title="修改密码"]').trigger('click')
    await wrapper.get('input[placeholder="输入新密码（至少6位）"]').setValue('replacement123')
    const confirmation = wrapper.get('input[placeholder="再次输入新密码"]')
    await confirmation.setValue('replacement123')
    await confirmation.trigger('keyup', { key: 'Enter' })
    await confirmation.trigger('keyup', { key: 'Enter' })
    expect(mocks.post).toHaveBeenCalledTimes(1)
    await wrapper.get('.dialog-footer .cancel-btn').trigger('click')
    await wrapper.findAll('.member-row')[2].get('button[title="修改密码"]').trigger('click')
    expect(wrapper.find('.dialog-hint').exists()).toBe(false)
    finish({ message: '密码已修改' })
    await flushPromises()
    await wrapper.findAll('.member-row')[2].get('button[title="修改密码"]').trigger('click')
    expect(wrapper.get('.dialog-hint').text()).toContain('unrelated')
    expect((wrapper.get('input').element as HTMLInputElement).value).toBe('')
    wrapper.unmount()
  })

  it('prevents repeated Enter and closing the self-change dialog while pending', async () => {
    let finish!: (value: { message: string }) => void
    mocks.post.mockReturnValue(new Promise(resolve => { finish = resolve }))
    const wrapper = render()
    await flushPromises()
    await wrapper.findAll('.member-row')[0].get('button[title="修改密码"]').trigger('click')
    await wrapper.get('input[placeholder="输入当前密码"]').setValue('original123')
    await wrapper.get('input[placeholder="输入新密码（至少6位）"]').setValue('replacement123')
    const confirmation = wrapper.get('input[placeholder="再次输入新密码"]')
    await confirmation.setValue('replacement123')
    await confirmation.trigger('keyup', { key: 'Enter' })
    await confirmation.trigger('keyup', { key: 'Enter' })
    expect(mocks.post).toHaveBeenCalledTimes(1)
    expect(wrapper.findAll('input').every(input => (input.element as HTMLInputElement).disabled)).toBe(true)
    await wrapper.get('.dialog-overlay').trigger('click')
    expect(wrapper.find('.dialog-overlay').exists()).toBe(true)
    finish({ message: '密码已修改' })
    await flushPromises()
    expect(wrapper.find('.dialog-overlay').exists()).toBe(false)
    wrapper.unmount()
  })
})
