<script setup lang="ts">
import { computed, ref } from 'vue'
import { useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { AudioLines, ChevronRight } from 'lucide-vue-next'
import { message } from 'ant-design-vue'
import { usePetStore } from '@/stores/pet'
import { useAuthStore } from '@/stores/auth'

const props = defineProps<{ placement: 'home' | 'profile' }>()
const router = useRouter()
const { t } = useI18n()
const petStore = usePetStore()
const auth = useAuthStore()
const revision = ref(0)
const pet = computed(() => petStore.currentPet)
const storageKey = computed(() => {
  if (!auth.isReal || !auth.user?.id || !pet.value?.id) return null
  return 'heypet.ui.lesson-shortcut.v1.' + JSON.stringify([auth.user.id, pet.value.id])
})
const visible = computed(() => {
  void revision.value
  const key = storageKey.value
  if (key) {
    try {
      const value = localStorage.getItem(key)
      if (value === 'true' || value === 'false') return value === 'true'
    } catch { /* storage unavailable; use species default */ }
  }
  return pet.value?.type === 'parrot'
})
function setVisible(value: boolean | string | number) {
  if (!storageKey.value || typeof value !== 'boolean') return
  try {
    localStorage.setItem(storageKey.value, String(value))
    revision.value++
  } catch {
    message.error(t('lessonShortcut.saveFailed'))
  }
}
</script>

<template>
  <section v-if="pet && (props.placement === 'profile' || visible)" class="lesson-tool">
    <button type="button" class="lesson-tool-link" data-testid="pet-lesson-open" @click="router.push('/online-lessons')">
      <span class="lesson-tool-icon"><AudioLines :size="22" /></span>
      <span class="lesson-tool-copy">
        <strong>{{ t('lessonShortcut.title') }}</strong>
        <small>{{ t('lessonShortcut.description') }}</small>
      </span>
      <ChevronRight :size="20" />
    </button>
    <div v-if="props.placement === 'profile'" class="shortcut-setting" data-testid="pet-lesson-toggle">
      <div class="lesson-tool-copy">
        <strong>{{ t('lessonShortcut.showOnHome') }}</strong>
        <small>{{ t('lessonShortcut.hint') }}</small>
      </div>
      <a-switch :checked="visible" :disabled="!storageKey" :aria-label="t('lessonShortcut.showOnHome')" @change="setVisible" />
    </div>
  </section>
</template>

<style scoped>
.lesson-tool { background: var(--color-bg-elevated); border: 1px solid var(--color-border); border-radius: 16px; margin-bottom: 16px; overflow: hidden; }
.lesson-tool-link, .shortcut-setting { width: 100%; display: flex; align-items: center; gap: 12px; text-align: start; padding: 14px 16px; color: var(--color-text-primary); }
.lesson-tool-link { background: transparent; border: 0; cursor: pointer; }
.lesson-tool-link:hover { background: var(--color-primary-bg); }
.lesson-tool-icon { display: grid; place-items: center; flex: 0 0 42px; height: 42px; border-radius: 12px; background: var(--color-primary-bg); color: var(--color-primary); }
.lesson-tool-copy { min-width: 0; flex: 1; display: grid; gap: 4px; }
.lesson-tool-copy strong { font-size: 14px; }
.lesson-tool-copy small { color: var(--color-text-secondary); font-size: 12px; overflow-wrap: anywhere; }
.shortcut-setting { border-top: 1px solid var(--color-border); }
</style>
