<script setup lang="ts">
import { ref, computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { X, Key, Shield, Clock, Copy, CheckCircle } from 'lucide-vue-next'
import { message } from 'ant-design-vue'

interface PATCreate {
  name: string
  scopes: string[]
  expires_in_days: number | null
}

const { t } = useI18n()
const visible = defineModel<boolean>('visible', { default: false })

const emit = defineEmits<{
  create: [data: PATCreate]
}>()

const form = ref<PATCreate>({
  name: '',
  scopes: ['mcp:read'],
  expires_in_days: 90,
})

const loading = ref(false)
const createdToken = ref<string | null>(null)

const expiresOptions = computed(() => [
  { label: t('developer.pat.expires30'), value: 30 },
  { label: t('developer.pat.expires90'), value: 90 },
  { label: t('developer.pat.expires180'), value: 180 },
  { label: t('developer.pat.expires365'), value: 365 },
  { label: t('developer.pat.expiresNever'), value: null },
])

const scopeOptions = computed(() => [
  { label: t('developer.pat.scopeRead'), value: 'mcp:read', description: t('developer.pat.scopeReadDesc') },
  { label: t('developer.pat.scopeWrite'), value: 'mcp:write', description: t('developer.pat.scopeWriteDesc') },
])

const isValid = computed(() => {
  return form.value.name.trim() && form.value.scopes.length > 0
})

function toggleScope(scope: string) {
  const idx = form.value.scopes.indexOf(scope)
  if (idx >= 0) {
    form.value.scopes.splice(idx, 1)
  } else {
    form.value.scopes.push(scope)
  }
}

async function handleCreate() {
  if (!isValid.value) return
  
  loading.value = true
  try {
    // This will be handled by the parent component
    emit('create', { ...form.value })
  } finally {
    loading.value = false
  }
}

function copyToken() {
  if (createdToken.value) {
    navigator.clipboard.writeText(createdToken.value)
    message.success(t('developer.pat.tokenCopied'))
  }
}

function handleClose() {
  if (createdToken.value) {
    // Reset form after creating
    form.value = { name: '', scopes: ['mcp:read'], expires_in_days: 90 }
    createdToken.value = null
  }
  visible.value = false
}

function setCreatedToken(token: string) {
  createdToken.value = token
}

defineExpose({ setCreatedToken })
</script>

<template>
  <Teleport to="body">
    <Transition name="dialog-fade">
      <div v-if="visible" class="dialog-overlay" @click.self="handleClose">
        <div class="dialog-content">
          <div class="dialog-header">
            <h3 class="dialog-title">
              <Key :size="16" />
              {{ t('developer.pat.createTitle') }}
            </h3>
            <button class="dialog-close" @click="handleClose">
              <X :size="16" />
            </button>
          </div>
          
          <div class="dialog-body">
            <!-- Created Token View -->
            <div v-if="createdToken" class="token-created">
              <div class="token-success-icon">
                <CheckCircle :size="32" />
              </div>
              <h4>{{ t('developer.pat.tokenCreated') }}</h4>
              <p class="token-warning">{{ t('developer.pat.tokenWarning') }}</p>
              <div class="token-display">
                <code>{{ createdToken }}</code>
                <button class="token-copy" @click="copyToken">
                  <Copy :size="14" />
                </button>
              </div>
              <button class="btn-done" @click="handleClose">
                {{ t('common.done') }}
              </button>
            </div>
            
            <!-- Create Form -->
            <div v-else class="pat-form">
              <div class="form-group">
                <label class="form-label">{{ t('developer.pat.name') }}</label>
                <input
                  v-model="form.name"
                  class="form-input"
                  :placeholder="t('developer.pat.namePlaceholder')"
                  maxlength="100"
                />
              </div>
              
              <div class="form-group">
                <label class="form-label">{{ t('developer.pat.scopes') }}</label>
                <div class="scope-options">
                  <div
                    v-for="option in scopeOptions"
                    :key="option.value"
                    class="scope-option"
                    :class="{ selected: form.scopes.includes(option.value) }"
                    @click="toggleScope(option.value)"
                  >
                    <div class="scope-check">
                      <CheckCircle v-if="form.scopes.includes(option.value)" :size="14" />
                      <div v-else class="scope-check-empty" />
                    </div>
                    <div class="scope-info">
                      <span class="scope-name">{{ option.label }}</span>
                      <span class="scope-desc">{{ option.description }}</span>
                    </div>
                  </div>
                </div>
              </div>
              
              <div class="form-group">
                <label class="form-label">{{ t('developer.pat.expiresIn') }}</label>
                <div class="expires-options">
                  <button
                    v-for="option in expiresOptions"
                    :key="option.value ?? 'never'"
                    class="expires-btn"
                    :class="{ active: form.expires_in_days === option.value }"
                    @click="form.expires_in_days = option.value"
                  >
                    {{ option.label }}
                  </button>
                </div>
              </div>
              
              <button
                class="btn-create"
                :disabled="!isValid || loading"
                @click="handleCreate"
              >
                <Key :size="14" />
                {{ loading ? t('common.creating') : t('developer.pat.create') }}
              </button>
            </div>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.dialog-overlay {
  position: fixed;
  inset: 0;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 1000;
  padding: 16px;
}

.dialog-content {
  background: var(--color-bg-elevated);
  border: 1.5px solid var(--color-border);
  border-radius: 16px;
  width: 100%;
  max-width: 480px;
  max-height: 90vh;
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

.dialog-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px 20px;
  border-bottom: 1px solid var(--color-border);
}

.dialog-title {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 16px;
  font-weight: 700;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  margin: 0;
}

.dialog-close {
  width: 32px;
  height: 32px;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast);
}

.dialog-close:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.dialog-body {
  padding: 20px;
  overflow-y: auto;
}

/* Token Created View */
.token-created {
  text-align: center;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 12px;
}

.token-success-icon {
  color: var(--color-success);
}

.token-created h4 {
  font-size: 16px;
  font-weight: 700;
  color: var(--color-text);
  margin: 0;
}

.token-warning {
  font-size: 13px;
  color: var(--color-warning);
  margin: 0;
}

.token-display {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 12px;
  background: var(--color-bg);
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  width: 100%;
}

.token-display code {
  flex: 1;
  font-family: monospace;
  font-size: 12px;
  color: var(--color-text);
  word-break: break-all;
  text-align: left;
}

.token-copy {
  width: 32px;
  height: 32px;
  display: flex;
  align-items: center;
  justify-content: center;
  border: 1.5px solid var(--color-border);
  border-radius: 6px;
  background: transparent;
  color: var(--color-text-secondary);
  cursor: pointer;
  transition: all var(--duration-fast);
  flex-shrink: 0;
}

.token-copy:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.btn-done {
  padding: 10px 24px;
  background: var(--color-primary);
  color: white;
  border: none;
  border-radius: 10px;
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-done:hover {
  opacity: 0.9;
}

/* PAT Form */
.pat-form {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.form-group {
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.form-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.form-input {
  padding: 10px 12px;
  border: 1.5px solid var(--color-border);
  border-radius: 10px;
  background: var(--color-bg);
  color: var(--color-text);
  font-size: 14px;
  transition: all var(--duration-fast);
}

.form-input:focus {
  outline: none;
  border-color: var(--color-primary);
  box-shadow: 0 0 0 3px var(--color-primary-bg);
}

/* Scope Options */
.scope-options {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.scope-option {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 12px;
  border: 1.5px solid var(--color-border);
  border-radius: 10px;
  cursor: pointer;
  transition: all var(--duration-fast);
}

.scope-option:hover {
  border-color: var(--color-primary);
}

.scope-option.selected {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.scope-check {
  width: 20px;
  height: 20px;
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-primary);
}

.scope-check-empty {
  width: 16px;
  height: 16px;
  border: 1.5px solid var(--color-border);
  border-radius: 50%;
}

.scope-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.scope-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.scope-desc {
  font-size: 12px;
  color: var(--color-text-tertiary);
}

/* Expires Options */
.expires-options {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.expires-btn {
  padding: 6px 12px;
  border: 1.5px solid var(--color-border);
  border-radius: 8px;
  background: transparent;
  color: var(--color-text-secondary);
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.expires-btn:hover {
  border-color: var(--color-primary);
  color: var(--color-primary);
}

.expires-btn.active {
  border-color: var(--color-primary);
  background: var(--color-primary);
  color: white;
}

/* Create Button */
.btn-create {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 12px;
  background: var(--color-primary);
  color: white;
  border: none;
  border-radius: 10px;
  font-size: 14px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
  margin-top: 8px;
}

.btn-create:hover:not(:disabled) {
  opacity: 0.9;
}

.btn-create:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

/* Transitions */
.dialog-fade-enter-active,
.dialog-fade-leave-active {
  transition: opacity 0.2s ease;
}

.dialog-fade-enter-from,
.dialog-fade-leave-to {
  opacity: 0;
}

.dialog-fade-enter-active .dialog-content,
.dialog-fade-leave-active .dialog-content {
  transition: transform 0.2s ease;
}

.dialog-fade-enter-from .dialog-content,
.dialog-fade-leave-to .dialog-content {
  transform: scale(0.95);
}

@media (max-width: 576px) {
  .dialog-content {
    max-width: 100%;
    margin: 0;
    border-radius: 16px 16px 0 0;
    max-height: 95vh;
  }
  
  .expires-options {
    flex-direction: column;
  }
  
  .expires-btn {
    width: 100%;
    text-align: center;
  }
}
</style>
