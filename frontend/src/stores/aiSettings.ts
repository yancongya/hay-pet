import { defineStore } from 'pinia'
import { ref, computed } from 'vue'

export type AIProvider = 'openai' | 'claude' | 'deepseek' | 'qwen'

export interface AIProviderConfig {
  id: AIProvider
  name: string
  baseUrl: string
  models: string[]
  defaultModel: string
}

export interface AISettings {
  provider: AIProvider
  apiKey: string
  model: string
  baseUrl: string
  temperature: number
  maxTokens: number
}

const AI_PROVIDERS: AIProviderConfig[] = [
  {
    id: 'openai',
    name: 'OpenAI',
    baseUrl: 'https://api.openai.com/v1',
    models: ['gpt-4o', 'gpt-4o-mini', 'gpt-4-turbo', 'gpt-3.5-turbo'],
    defaultModel: 'gpt-4o-mini',
  },
  {
    id: 'claude',
    name: 'Claude',
    baseUrl: 'https://api.anthropic.com/v1',
    models: ['claude-sonnet-4-20250514', 'claude-3-5-sonnet-20241022', 'claude-3-haiku-20240307'],
    defaultModel: 'claude-sonnet-4-20250514',
  },
  {
    id: 'deepseek',
    name: 'DeepSeek',
    baseUrl: 'https://api.deepseek.com/v1',
    models: ['deepseek-chat', 'deepseek-coder'],
    defaultModel: 'deepseek-chat',
  },
  {
    id: 'qwen',
    name: '通义千问',
    baseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    models: ['qwen-turbo', 'qwen-plus', 'qwen-max'],
    defaultModel: 'qwen-turbo',
  },
]

const DEFAULT_SETTINGS: AISettings = {
  provider: 'openai',
  apiKey: '',
  model: 'gpt-4o-mini',
  baseUrl: 'https://api.openai.com/v1',
  temperature: 0.7,
  maxTokens: 2000,
}

function loadAISettings(): AISettings {
  try {
    const stored = localStorage.getItem('aiSettings')
    return stored ? { ...DEFAULT_SETTINGS, ...JSON.parse(stored) } : { ...DEFAULT_SETTINGS }
  } catch {
    return { ...DEFAULT_SETTINGS }
  }
}

export const useAISettingsStore = defineStore('aiSettings', () => {
  const settings = ref<AISettings>(loadAISettings())
  const testing = ref(false)
  const testResult = ref<{ success: boolean; message: string } | null>(null)

  const providers = computed(() => AI_PROVIDERS)

  const currentProvider = computed(() =>
    AI_PROVIDERS.find(p => p.id === settings.value.provider) || AI_PROVIDERS[0],
  )

  const availableModels = computed(() => currentProvider.value.models)

  function updateSettings(partial: Partial<AISettings>) {
    settings.value = { ...settings.value, ...partial }
    localStorage.setItem('aiSettings', JSON.stringify(settings.value))
  }

  function setProvider(provider: AIProvider) {
    const config = AI_PROVIDERS.find(p => p.id === provider)
    if (!config) return
    updateSettings({
      provider,
      model: config.defaultModel,
      baseUrl: config.baseUrl,
    })
  }

  function setApiKey(key: string) {
    updateSettings({ apiKey: key })
  }

  function setModel(model: string) {
    updateSettings({ model })
  }

  async function testConnection(): Promise<boolean> {
    if (!settings.value.apiKey) {
      testResult.value = { success: false, message: '请先输入 API Key' }
      return false
    }

    testing.value = true
    testResult.value = null

    try {
      const response = await fetch(`${settings.value.baseUrl}/models`, {
        method: 'GET',
        headers: {
          'Authorization': `Bearer ${settings.value.apiKey}`,
          'Content-Type': 'application/json',
        },
      })

      if (response.ok) {
        testResult.value = { success: true, message: '连接成功' }
        return true
      } else {
        const data = await response.json().catch(() => ({}))
        testResult.value = { success: false, message: data.error?.message || `HTTP ${response.status}` }
        return false
      }
    } catch (err: any) {
      testResult.value = { success: false, message: err.message || '网络错误' }
      return false
    } finally {
      testing.value = false
    }
  }

  function clearTestResult() {
    testResult.value = null
  }

  return {
    settings,
    providers,
    currentProvider,
    availableModels,
    testing,
    testResult,
    updateSettings,
    setProvider,
    setApiKey,
    setModel,
    testConnection,
    clearTestResult,
  }
})
