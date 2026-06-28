<script setup lang="ts">
import { ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { useAISettingsStore } from '@/stores/aiSettings'
import SettingsPageLayout from '@/components/layout/SettingsPageLayout.vue'
import {
  Bot,
  Zap,
  CheckCircle,
  XCircle,
  Trash2,
  Edit3,
  Server,
} from 'lucide-vue-next'
import { message, Modal } from 'ant-design-vue'

const { t } = useI18n()
const aiStore = useAISettingsStore()

const editingProvider = ref<string | null>(null)

function handleDeleteProvider(id: string) {
  Modal.confirm({
    title: t('settings.ai.deleteProviderConfirm'),
    content: t('settings.ai.deleteProviderConfirm'),
    okText: t('common.action.delete'),
    okType: 'danger',
    cancelText: t('common.action.cancel'),
    onOk() {
      aiStore.removeProvider(id)
      message.success(t('common.success.deleted'))
    },
  })
}
</script>

<template>
  <SettingsPageLayout
    :title="t('settings.section.ai')"
    :description="t('settings.ai.description')"
    :icon="Bot"
  >
    <div class="provider-list">
      <div v-for="provider in aiStore.providers" :key="provider.id" class="provider-item">
        <div class="provider-header" @click="editingProvider = editingProvider === provider.id ? null : provider.id">
          <div class="provider-icon">
            <Server :size="16" />
          </div>
          <div class="provider-info">
            <span class="provider-name">{{ provider.name }}</span>
            <span class="provider-model">{{ provider.textModel || '-' }}</span>
          </div>
          <div class="provider-meta">
            <span class="provider-key">{{ provider.apiKey ? 'sk-•••' + provider.apiKey.slice(-4) : t('settings.ai.noKey') }}</span>
            <Edit3 :size="14" class="edit-icon" />
          </div>
        </div>

        <!-- 编辑表单 -->
        <div v-if="editingProvider === provider.id" class="provider-form">
          <div class="form-group">
            <label class="form-label">{{ t('settings.ai.name') }}</label>
            <input
              :value="provider.name"
              @input="(e: any) => aiStore.updateProvider(provider.id, { name: e.target.value })"
              class="form-input"
            />
          </div>
          <div class="form-group">
            <label class="form-label">{{ t('settings.ai.baseUrl') }}</label>
            <input
              :value="provider.baseUrl"
              @input="(e: any) => aiStore.updateProvider(provider.id, { baseUrl: e.target.value })"
              class="form-input"
            />
          </div>
          <div class="form-group">
            <label class="form-label">{{ t('settings.ai.apiKey') }}</label>
            <input
              type="password"
              :value="provider.apiKey"
              @input="(e: any) => aiStore.updateProvider(provider.id, { apiKey: e.target.value })"
              class="form-input"
            />
          </div>
          <div class="form-group">
            <label class="form-label">{{ t('settings.ai.textModel') }}</label>
            <input
              :value="provider.textModel"
              @input="(e: any) => aiStore.updateProvider(provider.id, { textModel: e.target.value })"
              class="form-input"
            />
          </div>
          <div class="form-group">
            <label class="form-label">{{ t('settings.ai.visionModel') }}</label>
            <input
              :value="provider.visionModel"
              @input="(e: any) => aiStore.updateProvider(provider.id, { visionModel: e.target.value })"
              class="form-input"
            />
          </div>
          <div class="form-actions">
            <button
              class="btn-test"
              :disabled="!provider.apiKey"
              @click="aiStore.testProvider(provider.id, 'text')"
            >
              <Zap :size="12" />
              {{ t('settings.ai.testText') }}
            </button>
            <button
              class="btn-test"
              :disabled="!provider.apiKey"
              @click="aiStore.testProvider(provider.id, 'vision')"
            >
              <Zap :size="12" />
              {{ t('settings.ai.testVision') }}
            </button>
            <button class="btn-delete" @click="handleDeleteProvider(provider.id)">
              <Trash2 :size="12" />
            </button>
          </div>
          <div
            v-if="aiStore.getTestState(provider.id, 'text').result"
            class="test-result"
            :class="aiStore.getTestState(provider.id, 'text').result?.success ? 'success' : 'error'"
          >
            <CheckCircle v-if="aiStore.getTestState(provider.id, 'text').result?.success" :size="12" />
            <XCircle v-else :size="12" />
            <span>{{ t('settings.ai.textLabel') }}: {{ aiStore.getTestState(provider.id, 'text').result?.message }}</span>
          </div>
          <div
            v-if="aiStore.getTestState(provider.id, 'vision').result"
            class="test-result"
            :class="aiStore.getTestState(provider.id, 'vision').result?.success ? 'success' : 'error'"
          >
            <CheckCircle v-if="aiStore.getTestState(provider.id, 'vision').result?.success" :size="12" />
            <XCircle v-else :size="12" />
            <span>{{ t('settings.ai.visionLabel') }}: {{ aiStore.getTestState(provider.id, 'vision').result?.message }}</span>
          </div>
        </div>
      </div>

      <!-- 添加服务商 -->
      <div class="add-provider">
        <a-select
          :value="undefined"
          :placeholder="t('settings.ai.addProvider')"
          @change="(val: any) => { aiStore.addProvider(val); editingProvider = aiStore.providers[aiStore.providers.length - 1].id }"
        >
          <a-select-option v-for="(_, type) in aiStore.providerPresets" :key="type" :value="type">
            {{ aiStore.providerPresets[type].name }}
          </a-select-option>
        </a-select>
      </div>
    </div>
  </SettingsPageLayout>
</template>

<style scoped>
/* 服务商列表 */
.provider-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.provider-item {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
  overflow: hidden;
  transition: all var(--duration-fast);
}

.provider-item:hover {
  border-color: var(--color-primary);
}

.provider-header {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 16px;
  cursor: pointer;
  transition: background var(--duration-fast);
}

.provider-header:hover {
  background: var(--color-bg);
}

.provider-icon {
  width: 40px;
  height: 40px;
  background: var(--color-primary-bg);
  border-radius: var(--sketch-radius-sm);
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-primary);
  flex-shrink: 0;
}

.provider-info {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.provider-name {
  font-size: 14px;
  font-weight: 600;
  color: var(--color-text);
}

.provider-model {
  font-size: 12px;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

.provider-meta {
  display: flex;
  align-items: center;
  gap: 8px;
}

.provider-key {
  font-size: 12px;
  color: var(--color-text-secondary);
  font-family: var(--font-handwrite);
}

.edit-icon {
  color: var(--color-text-tertiary);
}

/* 编辑表单 */
.provider-form {
  padding: 0 16px 16px;
  border-top: 1px solid var(--color-border);
}

.form-group {
  margin-bottom: 12px;
}

.form-label {
  display: block;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-secondary);
  margin-bottom: 4px;
}

.form-input {
  width: 100%;
  padding: 8px 12px;
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg);
  color: var(--color-text);
  font-size: 14px;
  transition: border-color var(--duration-fast);
}

.form-input:focus {
  outline: none;
  border-color: var(--color-primary);
}

.form-actions {
  display: flex;
  gap: 8px;
  margin-bottom: 12px;
}

.btn-test {
  display: flex;
  align-items: center;
  gap: 4px;
  padding: 6px 12px;
  background: var(--color-primary-bg);
  color: var(--color-primary);
  border: none;
  border-radius: var(--sketch-radius-sm);
  font-size: 12px;
  font-weight: 600;
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-test:hover:not(:disabled) {
  background: var(--color-primary);
  color: white;
}

.btn-test:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.btn-delete {
  padding: 6px 12px;
  background: var(--color-error-bg);
  color: var(--color-error);
  border: none;
  border-radius: var(--sketch-radius-sm);
  cursor: pointer;
  transition: all var(--duration-fast);
  min-height: auto;
}

.btn-delete:hover {
  background: var(--color-error);
  color: white;
}

.test-result {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  padding: 8px;
  border-radius: var(--sketch-radius-sm);
  margin-bottom: 8px;
}

.test-result.success {
  background: var(--color-success-bg);
  color: var(--color-success);
}

.test-result.error {
  background: var(--color-error-bg);
  color: var(--color-error);
}

/* 添加服务商 */
.add-provider {
  margin-top: 8px;
}

@media (max-width: 768px) {
  .provider-header {
    padding: 12px;
  }

  .provider-icon {
    width: 36px;
    height: 36px;
  }

  .form-actions {
    flex-wrap: wrap;
  }
}
</style>
