import { mount, flushPromises } from '@vue/test-utils'
import { createPinia } from 'pinia'
import { createRouter, createMemoryHistory } from 'vue-router'
import { createI18n } from 'vue-i18n'
import Antd, { Switch } from 'ant-design-vue'
import { beforeEach, afterEach, describe, expect, it, vi } from 'vitest'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'
import zh from '@/locales/zh-CN'
import PetLessonTool from './PetLessonTool.vue'
import MobileBottomNav from '@/components/layout/MobileBottomNav.vue'

const blank = { template: '<div />' }
function fixturePet(id: string, type: string) {
  return { id, name: id, type, species: '', gender: 'unknown' as const, created_at: '', updated_at: '' }
}
async function setup() {
  const pinia = createPinia()
  const router = createRouter({ history: createMemoryHistory(), routes: ['/home','/details','/insights','/photos','/online-lessons'].map(path => ({ path, component: blank })) })
  await router.push('/home')
  const auth = useAuthStore(pinia)
  localStorage.setItem('access_token', 'qa-token')
  auth.token = 'qa-token'
  auth.authMode = 'real'
  auth.user = {id:'qa-user',username:'qa',email:'qa@example.test',is_active:true,is_admin:false,is_enabled:true,created_at:''}
  const pets = usePetStore(pinia)
  pets.pets = [fixturePet('parrot','parrot'), fixturePet('cat','cat')]
  pets.setActivePet('parrot')
  const plugins = [pinia, router, Antd, createI18n({ legacy: false, locale: 'zh-CN', messages: {'zh-CN':zh} })]
  return {router,pets,auth,plugins}
}
const values=new Map<string,string>()
beforeEach(() => {
  values.clear()
  vi.mocked(localStorage.getItem).mockImplementation(key=>values.get(key)??null)
  vi.mocked(localStorage.setItem).mockImplementation((key,value)=>{values.set(key,String(value))})
  vi.mocked(localStorage.removeItem).mockImplementation(key=>{values.delete(key)})
  vi.mocked(localStorage.clear).mockImplementation(()=>values.clear())
})
afterEach(()=> {
  vi.mocked(localStorage.getItem).mockReset()
  vi.mocked(localStorage.setItem).mockReset()
  vi.mocked(localStorage.removeItem).mockReset()
  vi.mocked(localStorage.clear).mockReset()
})
describe('pet lesson tool and centred navigation', () => {
  it('has exactly five mobile items with the add action third and no lesson item', async () => {
    const {plugins} = await setup()
    const nav = mount(MobileBottomNav,{global:{plugins}})
    const buttons=nav.findAll('button.tab-item')
    expect(buttons).toHaveLength(5)
    expect(buttons[2].classes()).toContain('is-record')
    expect(nav.text()).not.toContain(zh.nav.onlineLessons)
    nav.unmount()
  })
  it('shows a parrot shortcut and lets other pets opt in from profile', async () => {
    const {router,pets,auth,plugins} = await setup()
    let home = mount(PetLessonTool,{props:{placement:'home'},global:{plugins}})
    expect(home.find('[data-testid="pet-lesson-open"]').exists()).toBe(true)
    await home.get('[data-testid="pet-lesson-open"]').trigger('click')
    await flushPromises()
    expect(router.currentRoute.value.path).toBe('/online-lessons')
    pets.setActivePet('cat')
    await flushPromises()
    expect(home.find('[data-testid="pet-lesson-open"]').exists()).toBe(false)
    home.unmount()
    const profile = mount(PetLessonTool,{props:{placement:'profile'},global:{plugins}})
    expect(profile.find('[data-testid="pet-lesson-open"]').exists()).toBe(true)
    expect(auth.isReal).toBe(true)
    expect(profile.getComponent(Switch).props('disabled')).toBe(false)
    await profile.get('[role="switch"]').trigger('click')
    await flushPromises()
    expect(localStorage.getItem('heypet.ui.lesson-shortcut.v1.' + JSON.stringify(['qa-user','cat']))).toBe('true')
    home = mount(PetLessonTool,{props:{placement:'home'},global:{plugins}})
    expect(home.find('[data-testid="pet-lesson-open"]').exists()).toBe(true)
    home.unmount()
    profile.unmount()
  })
})
