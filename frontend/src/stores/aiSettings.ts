import { defineStore } from 'pinia'
import { ref, computed } from 'vue'

export type AIProviderType = 'openai' | 'claude' | 'deepseek' | 'qwen' | 'custom'

export interface AIProvider {
  id: string
  name: string
  type: AIProviderType
  apiKey: string
  baseUrl: string
  textModel: string
  visionModel: string
  isBuiltIn: boolean
}

export interface AICapabilityBinding {
  textProviderId: string
  textModel: string
  visionProviderId: string
  visionModel: string
}

const PROVIDER_PRESETS: Record<AIProviderType, { name: string; baseUrl: string; textModel: string; visionModel: string }> = {
  openai: {
    name: 'OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    textModel: 'gpt-4o-mini',
    visionModel: 'gpt-4o',
  },
  claude: {
    name: 'Claude',
    baseUrl: 'https://api.anthropic.com/v1',
    textModel: 'claude-sonnet-4-20250514',
    visionModel: 'claude-sonnet-4-20250514',
  },
  deepseek: {
    name: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    textModel: 'deepseek-chat',
    visionModel: 'deepseek-chat',
  },
  qwen: {
    name: '通义千问',
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    textModel: 'qwen-turbo',
    visionModel: 'qwen-vl-plus',
  },
  custom: {
    name: '自定义',
    baseUrl: '',
    textModel: '',
    visionModel: '',
  },
}

function generateId(): string {
  return `ai-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`
}

function loadProviders(): AIProvider[] {
  try {
    const stored = localStorage.getItem('aiProviders')
    if (stored) return JSON.parse(stored)
  } catch { /* ignore */ }

  // Default: one OpenAI provider (empty key)
  return [{
    id: generateId(),
    name: 'OpenAI',
    type: 'openai',
    apiKey: '',
    baseUrl: PROVIDER_PRESETS.openai.baseUrl,
    textModel: PROVIDER_PRESETS.openai.textModel,
    visionModel: PROVIDER_PRESETS.openai.visionModel,
    isBuiltIn: false,
  }]
}

function loadBindings(): AICapabilityBinding {
  try {
    const stored = localStorage.getItem('aiBindings')
    if (stored) return JSON.parse(stored)
  } catch { /* ignore */ }
  return { textProviderId: '', textModel: '', visionProviderId: '', visionModel: '' }
}

export const useAISettingsStore = defineStore('aiSettings', () => {
  const providers = ref<AIProvider[]>(loadProviders())
  const bindings = ref<AICapabilityBinding>(loadBindings())
  const testing = ref<Record<string, { running: boolean; result: { success: boolean; message: string } | null }>>({})

  function save() {
    localStorage.setItem('aiProviders', JSON.stringify(providers.value))
    localStorage.setItem('aiBindings', JSON.stringify(bindings.value))
  }

  // --- Provider CRUD ---
  function addProvider(type: AIProviderType) {
    const preset = PROVIDER_PRESETS[type]
    const provider: AIProvider = {
      id: generateId(),
      name: preset.name,
      type,
      apiKey: '',
      baseUrl: preset.baseUrl,
      textModel: preset.textModel,
      visionModel: preset.visionModel,
      isBuiltIn: false,
    }
    providers.value.push(provider)
    save()
    return provider
  }

  function updateProvider(id: string, patch: Partial<AIProvider>) {
    const idx = providers.value.findIndex(p => p.id === id)
    if (idx === -1) return
    providers.value[idx] = { ...providers.value[idx], ...patch }
    save()
  }

  function removeProvider(id: string) {
    providers.value = providers.value.filter(p => p.id !== id)
    // Clear bindings referencing this provider
    if (bindings.value.textProviderId === id) {
      bindings.value.textProviderId = ''
      bindings.value.textModel = ''
    }
    if (bindings.value.visionProviderId === id) {
      bindings.value.visionProviderId = ''
      bindings.value.visionModel = ''
    }
    save()
  }

  // --- Capability Bindings ---
  function setTextBinding(providerId: string, model: string) {
    bindings.value.textProviderId = providerId
    bindings.value.textModel = model
    save()
  }

  function setVisionBinding(providerId: string, model: string) {
    bindings.value.visionProviderId = providerId
    bindings.value.visionModel = model
    save()
  }

  // --- Test Connection ---
  async function testProvider(id: string, capability: 'text' | 'vision'): Promise<boolean> {
    const provider = providers.value.find(p => p.id === id)
    if (!provider || !provider.apiKey) return false

    const key = `${id}-${capability}`
    testing.value[key] = { running: true, result: null }

    try {
      const model = capability === 'vision' ? provider.visionModel : provider.textModel
      const response = await fetch(`${provider.baseUrl}/chat/completions`, {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${provider.apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          model,
          messages: [{ role: 'user', content: 'Hi' }],
          max_tokens: 5,
        }),
      })

      if (response.ok) {
        testing.value[key] = { running: false, result: { success: true, message: '连接成功' } }
        return true
      } else {
        const data = await response.json().catch(() => ({}))
        testing.value[key] = { running: false, result: { success: false, message: data.error?.message || `HTTP ${response.status}` } }
        return false
      }
    } catch (err: any) {
      testing.value[key] = { running: false, result: { success: false, message: err.message || '网络错误' } }
      return false
    }
  }

  function getTestState(id: string, capability: 'text' | 'vision') {
    return testing.value[`${id}-${capability}`] || { running: false, result: null }
  }

  function clearTestResult(id: string, capability: 'text' | 'vision') {
    delete testing.value[`${id}-${capability}`]
  }

  // --- Presets ---
  const providerPresets = computed(() => PROVIDER_PRESETS)

  return {
    providers,
    bindings,
    testing,
    providerPresets,
    addProvider,
    updateProvider,
    removeProvider,
    setTextBinding,
    setVisionBinding,
    testProvider,
    getTestState,
    clearTestResult,
  }
})
