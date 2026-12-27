<script setup lang="ts">
import { computed, h, onMounted, ref } from 'vue'
import MediaDisplay from '@/components/common/MediaDisplay.vue'
import { message, Modal } from 'ant-design-vue'
import {
  Bird,
  Braces,
  Database,
  Download,
  Gauge,
  Palette,
  Plus,
  RefreshCw,
  Save,
  Tags,
  Trash2,
  Upload,
} from 'lucide-vue-next'
import SettingsPageLayout from '@/components/layout/SettingsPageLayout.vue'
import HealthMetricGuidance from '@/components/settings/HealthMetricGuidance.vue'
import { useAuthStore } from '@/stores/auth'
import { petConfigApi, type PetConfig, type AccountAvatarPreset } from '@/api/petConfig'
import { isDemoMode } from '@/api/client'
import { usePetConfig } from '@/composables/usePetConfig'

type ConfigTab = 'types' | 'breeds' | 'taxonomy' | 'avatars' | 'json'
type RecordCategoryGroup = 'expense' | 'event' | 'photo_tags'

const authStore = useAuthStore()
const effectiveConfig = usePetConfig()
const loading = ref(false)
const saving = ref(false)
const config = ref<PetConfig | null>(null)
const loadedVersion = ref<number>()
const savedJson = ref('')
const upgradingCatalog = ref(false)
const savingPrivateAvatar = ref<string | null>(null)
const privateAvatarVersion = computed(() => effectiveConfig.config.value?.account_override_version)
const privateAvatarPresets = computed(() => effectiveConfig.config.value?.account_avatar_presets ?? [])
const activeTab = ref<ConfigTab>('types')
const jsonText = ref('')
const errorText = ref('')
const history = ref<Array<Record<string, any>>>([])
const uploadingAvatar = ref(false)

const isReadonly = computed(() => isDemoMode() || !authStore.isAdmin)
const petTypes = computed(() => config.value?.types || [])
const breeds = computed(() => config.value?.breeds || [])
const avatars = computed(() => config.value?.avatar_presets || [])
const recordCategories = computed(() => config.value?.record_categories || { expense: [], event: [], photo_tags: [] })
const enabledTypes = computed(() => petTypes.value.filter(item => item.enabled !== false))
const enabledBreeds = computed(() => breeds.value.filter(item => item.enabled !== false))
const weightUnit = computed(() => config.value?.units?.weight || 'g')
const currencyUnit = computed(() => config.value?.units?.currency || 'CNY')

const tabs: Array<{ key: ConfigTab; label: string; icon: any }> = [
  { key: 'types', label: '宠物类型', icon: Bird },
  { key: 'breeds', label: '品种基准', icon: Gauge },
  { key: 'taxonomy', label: '记录分类', icon: Tags },
  { key: 'avatars', label: '默认头像', icon: Palette },
  { key: 'json', label: '高级 JSON', icon: Braces },
]

const taxonomyGroups: Array<{ key: RecordCategoryGroup; label: string; description: string }> = [
  { key: 'expense', label: '花费分类', description: '用于记录花费、明细筛选和花费报告聚合。' },
  { key: 'event', label: '事件类型', description: '用于打卡事件、系统日志和事件报告聚合。' },
  { key: 'photo_tags', label: '相册标签', description: '固定来源标签用于识别体重、花费、事件记录上传的媒体。' },
]

function pretty(value: unknown) {
  return JSON.stringify(value, null, 2)
}

function validateConfig(raw: unknown): PetConfig {
  if (!raw || typeof raw !== 'object') throw new Error('配置必须是 JSON 对象')
  const data = raw as PetConfig
  for (const key of ['types', 'breeds', 'colors', 'avatar_presets'] as const) {
    if (!Array.isArray(data[key])) throw new Error(`${key} 必须是数组`)
  }
  if (data.record_categories) {
    for (const group of ['expense', 'event', 'photo_tags'] as const) {
      if (!Array.isArray(data.record_categories[group])) throw new Error(`record_categories.${group} 必须是数组`)
      const ids = data.record_categories[group].map(item => item.id).filter(Boolean)
      if (new Set(ids).size !== ids.length) throw new Error(`${group} 分类 id 不能重复`)
      data.record_categories[group].forEach(item => {
        if (!item.id || !item.label) throw new Error(`${group} 分类必须填写 id 和名称`)
        if (!/^#[0-9a-fA-F]{3}([0-9a-fA-F]{3})?$/.test(String(item.color || ''))) {
          throw new Error(`${item.label || item.id} 的颜色必须是 #RGB 或 #RRGGBB`)
        }
        if (!Number.isFinite(Number(item.sort))) throw new Error(`${item.label || item.id} 的排序必须是数字`)
        if (group === 'photo_tags' && item.fixed && item.enabled === false) {
          throw new Error(`固定相册标签 ${item.label || item.id} 不可禁用`)
        }
      })
    }
  }

  const typeIds = data.types.map(item => item.id).filter(Boolean)
  if (!typeIds.length) throw new Error('至少需要一个宠物类型')
  if (new Set(typeIds).size !== typeIds.length) throw new Error('宠物类型 id 不能重复')

  const breedIds = data.breeds.map(item => item.id).filter(Boolean)
  if (new Set(breedIds).size !== breedIds.length) throw new Error('品种 id 不能重复')

  const typeSet = new Set(typeIds)
  const invalidBreed = data.breeds.find(item => !typeSet.has(item.type))
  if (invalidBreed) throw new Error(`品种 ${invalidBreed.id || '未命名'} 引用了不存在的类型`)

  return data
}

function setDraft(next: PetConfig) {
  config.value = next
  jsonText.value = pretty(next)
  errorText.value = ''
}

function setSavedConfig(next: PetConfig) {
  setDraft(next)
  loadedVersion.value = next.version
  savedJson.value = pretty(next)
}

function patchListItem(listKey: 'types' | 'breeds' | 'avatar_presets', index: number, patch: Record<string, any>) {
  if (!config.value) return
  const list = [...config.value[listKey]]
  list[index] = { ...list[index], ...patch }
  setDraft({ ...config.value, [listKey]: list })
}

function ensureRecordCategories(configValue: PetConfig): NonNullable<PetConfig['record_categories']> {
  return {
    expense: [...(configValue.record_categories?.expense || [])],
    event: [...(configValue.record_categories?.event || [])],
    photo_tags: [...(configValue.record_categories?.photo_tags || [])],
  }
}

function patchTaxonomyItem(group: RecordCategoryGroup, index: number, patch: Record<string, any>) {
  if (!config.value) return
  const nextGroups = ensureRecordCategories(config.value)
  const list = [...nextGroups[group]]
  list[index] = { ...list[index], ...patch }
  nextGroups[group] = list
  setDraft({ ...config.value, record_categories: nextGroups })
}

function patchTaxonomyAliases(group: RecordCategoryGroup, index: number, value: string) {
  patchTaxonomyItem(group, index, {
    aliases: value.split(',').map(item => item.trim()).filter(Boolean),
  })
}

function addTaxonomyItem(group: RecordCategoryGroup) {
  if (!config.value || isReadonly.value) return
  const nextGroups = ensureRecordCategories(config.value)
  const index = nextGroups[group].length + 1
  const defaultLabels: Record<RecordCategoryGroup, string> = {
    expense: '花费分类',
    event: '事件类型',
    photo_tags: '相册标签',
  }
  nextGroups[group] = [
    ...nextGroups[group],
    {
      id: `custom_${group}_${index}`,
      label: `${defaultLabels[group]} ${index}`,
      icon: 'Tag',
      color: '#64748b',
      sort: index * 10,
      enabled: true,
      aliases: [],
      ...(group === 'event' ? { system: false } : {}),
      ...(group === 'photo_tags' ? { fixed: false } : {}),
    },
  ]
  setDraft({ ...config.value, record_categories: nextGroups })
}

function removeTaxonomyItem(group: RecordCategoryGroup, index: number) {
  if (!config.value || isReadonly.value) return
  const item = recordCategories.value[group]?.[index]
  if (group === 'photo_tags' && item?.fixed) {
    message.warning('固定相册标签不能删除')
    return
  }
  const nextGroups = ensureRecordCategories(config.value)
  nextGroups[group] = nextGroups[group].filter((_, itemIndex) => itemIndex !== index)
  setDraft({ ...config.value, record_categories: nextGroups })
}

function removeListItem(listKey: 'types' | 'breeds' | 'avatar_presets', index: number) {
  if (!config.value || isReadonly.value) return
  setDraft({
    ...config.value,
    [listKey]: config.value[listKey].filter((_, itemIndex) => itemIndex !== index),
  })
}

function addType() {
  if (!config.value || isReadonly.value) return
  const index = petTypes.value.length + 1
  setDraft({
    ...config.value,
    types: [
      ...config.value.types,
      { id: `custom_type_${index}`, label: `宠物类型 ${index}`, icon: 'PawPrint', enabled: true },
    ],
  })
}

function addBreed() {
  if (!config.value || isReadonly.value) return
  const type = enabledTypes.value[0]?.id || 'parrot'
  const index = breeds.value.length + 1
  setDraft({
    ...config.value,
    breeds: [
      ...config.value.breeds,
      {
        id: `custom_breed_${index}`,
        type,
        label: `品种 ${index}`,
        size: 'small',
        enabled: true,
        weight_ranges: { adult: { min: 0, max: 0, average: 0 } },
        monthly_expense: { min: 0, max: 0, average: 0 },
        common_events: [],
        colors: [],
      },
    ],
  })
}

function addAvatar() {
  if (!config.value || isReadonly.value) return
  const index = avatars.value.length + 1
  setDraft({
    ...config.value,
    avatar_presets: [
      ...config.value.avatar_presets,
      {
        id: `preset-avatar-${index}`,
        name: `默认头像 ${index}`,
        asset: '/defaults/bird-avatar-green.svg',
      },
    ],
  })
}

function patchAdultWeight(index: number, key: 'min' | 'max' | 'average', value: string) {
  const breed = breeds.value[index]
  if (!breed) return
  patchListItem('breeds', index, {
    weight_ranges: {
      ...(breed.weight_ranges || {}),
      adult: {
        ...(breed.weight_ranges?.adult || {}),
        [key]: Number(value) || 0,
      },
    },
  })
}

function patchMonthlyExpense(index: number, key: 'min' | 'max' | 'average', value: string) {
  const breed = breeds.value[index]
  if (!breed) return
  patchListItem('breeds', index, {
    monthly_expense: {
      ...(breed.monthly_expense || {}),
      [key]: Number(value) || 0,
    },
  })
}

async function loadConfig() {
  loading.value = true
  errorText.value = ''
  try {
    const data = await petConfigApi.get()
    setSavedConfig(data)
    history.value = authStore.isAdmin ? await petConfigApi.history() : []
  } catch (error: any) {
    errorText.value = error.message === 'DEMO_MODE_SKIP'
      ? '演示模式不连接后端配置中心'
      : error.response?.data?.detail || '读取配置失败'
  } finally {
    loading.value = false
  }
}

function chooseAvatar(scope: 'global' | 'account') {
  const input = document.createElement('input')
  input.type = 'file'
  input.accept = 'image/png,image/jpeg,image/webp,image/gif,image/svg+xml'
  input.onchange = async () => {
    const file = input.files?.[0]
    if (!file) return
    const name = window.prompt('头像名称', file.name.replace(/\.[^.]+$/, ''))?.trim()
    if (!name) return
    uploadingAvatar.value = true
    try {
      const updated = scope === 'global'
        ? await petConfigApi.uploadAvatar(file, name)
        : await petConfigApi.uploadAccountAvatar(file, name)
      if (scope === 'global') {
        setSavedConfig(updated)
        history.value = await petConfigApi.history()
      } else {
        message.success('账号头像已上传，Web 与 Flutter 将读取账号覆盖配置')
      }
      await effectiveConfig.loadPetConfig(true)
      message.success(`头像“${name}”上传成功`)
    } catch (error: any) {
      message.error(error.response?.data?.detail || '头像上传失败')
    } finally {
      uploadingAvatar.value = false
    }
  }
  input.click()
}

function editPrivateAvatar(preset: AccountAvatarPreset) {
  if (isDemoMode() || privateAvatarVersion.value == null || savingPrivateAvatar.value) return
  const expectedVersion = privateAvatarVersion.value
  // Each save is scoped to this account and its independently versioned record.
  const name = window.prompt('头像名称', preset.name)?.trim()
  if (!name) return
  return savePrivateAvatar(preset.id, expectedVersion, { name })
}

async function savePrivateAvatar(id: string, expectedVersion: number, patch: { name?: string; enabled?: boolean; sort?: number }) {
  if (savingPrivateAvatar.value || isDemoMode()) return
  savingPrivateAvatar.value = id
  try {
    await petConfigApi.patchAccountAvatar(id, { expected_version: expectedVersion, ...patch })
    await effectiveConfig.loadPetConfig(true)
    message.success('私有头像配置已更新')
  } catch (error: any) {
    await effectiveConfig.loadPetConfig(true)
    message.error(error.response?.data?.detail || '头像保存失败，请刷新后重试')
  } finally {
    savingPrivateAvatar.value = null
  }
}

function setPrivateAvatarEnabled(preset: AccountAvatarPreset) {
  const expectedVersion = privateAvatarVersion.value
  if (expectedVersion == null || savingPrivateAvatar.value) return
  const enabled = preset.enabled === false
  Modal.confirm({
    title: enabled ? '恢复头像预设' : '停用头像预设',
    content: enabled ? '恢复后可再次选择该头像。' : '停用仅隐藏选择项，不删除文件或历史宠物头像。',
    okText: enabled ? '恢复' : '停用', cancelText: '取消',
    onOk: () => savePrivateAvatar(preset.id, expectedVersion, { enabled }),
  })
}

function changePrivateAvatarSort(preset: AccountAvatarPreset, value: string) {
  const expectedVersion = privateAvatarVersion.value
  const sort = Number(value)
  if (expectedVersion == null || !Number.isInteger(sort) || sort < 0 || sort > 100000) return
  if (sort === (preset.sort ?? 10)) return
  void savePrivateAvatar(preset.id, expectedVersion, { sort })
}

function rollbackVersion(version: number) {
  Modal.confirm({
    title: `回滚到 v${version}`,
    content: '回滚不会删除历史，而是基于该版本生成一个新的最新版本。',
    okText: '确认回滚',
    cancelText: '取消',
    async onOk() {
      const updated = await petConfigApi.rollback(version)
      setSavedConfig(updated)
      history.value = await petConfigApi.history()
      await effectiveConfig.loadPetConfig(true)
      message.success(`已生成回滚版本 v${updated.version}`)
    },
  })
}

function applyJsonDraft() {
  try {
    setDraft(validateConfig(JSON.parse(jsonText.value)))
    message.success('JSON 已应用到当前草稿')
  } catch (error: any) {
    errorText.value = error.message || 'JSON 格式错误'
  }
}

function exportConfig() {
  if (!config.value) return
  const blob = new Blob([pretty(config.value)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const link = document.createElement('a')
  link.href = url
  link.download = `haypet-pet-config-v${config.value.version || 'draft'}.json`
  link.click()
  URL.revokeObjectURL(url)
}

function importConfig() {
  const input = document.createElement('input')
  input.type = 'file'
  input.accept = '.json,application/json'
  input.onchange = async () => {
    const file = input.files?.[0]
    if (!file) return
    try {
      const parsed = validateConfig(JSON.parse(await file.text()))
      setDraft(parsed)
      message.success('配置已导入草稿，保存后才会生效')
    } catch (error: any) {
      message.error(error.message || '导入失败')
    }
  }
  input.click()
}

async function upgradeCatalog() {
  if (isReadonly.value || !config.value || upgradingCatalog.value) return
  if (pretty(config.value) !== savedJson.value || jsonText.value !== savedJson.value) {
    message.warning('请先保存或重新加载当前草稿，再预览预设升级')
    return
  }
  upgradingCatalog.value = true
  try {
    const plan = await petConfigApi.catalogUpgradePreview()
    if (!plan.available) {
      message.info('暂无可用目录升级')
      return
    }
    if (plan.current_version !== loadedVersion.value) {
      message.warning('服务器配置已变更，请刷新后再次预览')
      return
    }
    Modal.confirm({
      title: `预设目录 r${plan.from_catalog_revision} → r${plan.to_catalog_revision}`,
      content: h('div', [
        h('p', `新增 ${plan.added.breeds.length} 个品种、${plan.added.colors.length} 个颜色、${Object.values(plan.added.record_categories || {}).flat().length} 个记录分类；已有管理员配置和删除项保留。`),
        h('p', `跳过 ${plan.skipped.length} 项冲突或缺失依赖。升级历史可回滚，不改宠物档案。`),
        ...(plan.skipped.length ? [h('ul', { style: 'max-height:120px; overflow:auto' }, plan.skipped.map(item =>
          h('li', `${item.id || ''} · ${item.reason}`)))] : []),
      ]),
      okText: '确认升级',
      cancelText: '取消',
      async onOk() {
        upgradingCatalog.value = true
        try {
          const result = await petConfigApi.applyCatalogUpgrade(plan)
          setSavedConfig(result.config)
          history.value = await petConfigApi.history()
          await effectiveConfig.loadPetConfig(true)
          message.success(`目录升级完成，配置 v${result.config.version}`)
        } catch (error: any) {
          message.error(error.response?.data?.detail || '目录升级失败，请重新预览')
        } finally {
          upgradingCatalog.value = false
        }
      },
    })
  } catch (error: any) {
    message.error(error.response?.data?.detail || '预设升级预览失败')
  } finally {
    upgradingCatalog.value = false
  }
}

async function saveConfig() {
  if (!config.value || isReadonly.value) return
  let parsed: PetConfig
  try {
    parsed = validateConfig(config.value)
  } catch (error: any) {
    errorText.value = error.message || '配置校验失败'
    return
  }

  Modal.confirm({
    title: '保存宠物配置',
    content: '保存后会生成新的配置版本，Web 与 Flutter 后续都应读取这一份配置。',
    okText: '保存',
    cancelText: '取消',
    async onOk() {
      saving.value = true
      try {
        const updated = await petConfigApi.update(parsed, loadedVersion.value)
        setSavedConfig(updated)
        await effectiveConfig.loadPetConfig(true)
        message.success(`配置已保存为 v${updated.version}`)
      } catch (error: any) {
        message.error(error.response?.data?.detail || '保存失败')
      } finally {
        saving.value = false
      }
    },
  })
}

onMounted(() => { void loadConfig(); void effectiveConfig.loadPetConfig() })
</script>

<template>
  <SettingsPageLayout
    title="宠物配置中心"
    description="管理宠物类型、品种体重基准、颜色和默认头像列表。Flutter 后续读取同一份配置并缓存。"
    :icon="Database"
  >
    <template #actions>
      <button class="btn-action" :disabled="loading" @click="loadConfig">
        <RefreshCw :size="14" />
        刷新
      </button>
      <button v-if="!isReadonly" class="btn-action" :disabled="loading || saving || upgradingCatalog || !config" @click="upgradeCatalog">
        <RefreshCw :size="14" />
        预设升级
      </button>
      <button class="btn-action" @click="exportConfig">
        <Download :size="14" />
        导出
      </button>
      <button class="btn-action" @click="importConfig">
        <Upload :size="14" />
        导入
      </button>
      <button class="btn-action primary" :disabled="isReadonly || saving" @click="saveConfig">
        <Save :size="14" />
        保存
      </button>
    </template>

    <div v-if="isReadonly" class="notice-card">
      <strong>{{ isDemoMode() ? '演示模式' : '只读权限' }}</strong>
      <span>只有管理员账号可以保存配置；普通账号和演示模式可查看、导出。</span>
    </div>

    <section class="summary-grid">
      <article class="summary-card">
        <span>配置版本</span>
        <strong>v{{ config?.version || '-' }}</strong>
        <small :title="config?.updated_at">{{ config?.updated_at ? new Date(config.updated_at).toLocaleString('zh-CN') : '未加载' }}</small>
      </article>
      <article class="summary-card">
        <span>宠物类型</span>
        <strong>{{ enabledTypes.length }}</strong>
        <small>启用 / {{ petTypes.length }} 总数</small>
      </article>
      <article class="summary-card">
        <span>品种基准</span>
        <strong>{{ enabledBreeds.length }}</strong>
        <small>成年体重 {{ weightUnit }}、花费 {{ currencyUnit }}、常用事件</small>
      </article>
      <article class="summary-card">
        <span>默认头像</span>
        <strong>{{ avatars.length }}</strong>
        <small>头像名和文件路径</small>
      </article>
      <article class="summary-card">
        <span>记录分类</span>
        <strong>{{ (recordCategories.expense?.length || 0) + (recordCategories.event?.length || 0) + (recordCategories.photo_tags?.length || 0) }}</strong>
        <small>花费、事件、相册标签统一配置</small>
      </article>
    </section>

    <nav class="config-tabs">
      <button
        v-for="tab in tabs"
        :key="tab.key"
        :class="{ active: activeTab === tab.key }"
        @click="activeTab = tab.key"
      >
        <component :is="tab.icon" :size="15" />
        {{ tab.label }}
      </button>
    </nav>

    <section v-if="activeTab === 'types'" class="panel-shell">
      <div class="panel-header">
        <div>
          <h2>宠物类型</h2>
          <p>控制档案页和 Flutter 创建宠物时可选择的大类。</p>
        </div>
        <button class="btn-action" :disabled="isReadonly" @click="addType">
          <Plus :size="14" />
          新增类型
        </button>
      </div>
      <div class="table-list">
        <div class="table-head type-grid">
          <span>ID</span><span>名称</span><span>图标</span><span>启用</span><span></span>
        </div>
        <div v-for="(item, index) in petTypes" :key="`${item.id}-${index}`" class="table-row type-grid">
          <input :value="item.id" :disabled="isReadonly" @input="patchListItem('types', index, { id: ($event.target as HTMLInputElement).value })">
          <input :value="item.label" :disabled="isReadonly" @input="patchListItem('types', index, { label: ($event.target as HTMLInputElement).value })">
          <input :value="item.icon" :disabled="isReadonly" @input="patchListItem('types', index, { icon: ($event.target as HTMLInputElement).value })">
          <label class="switch-line">
            <input type="checkbox" :checked="item.enabled !== false" :disabled="isReadonly" @change="patchListItem('types', index, { enabled: ($event.target as HTMLInputElement).checked })">
            <span>{{ item.enabled === false ? '关闭' : '启用' }}</span>
          </label>
          <button class="icon-action danger" :disabled="isReadonly" @click="removeListItem('types', index)">
            <Trash2 :size="14" />
          </button>
        </div>
      </div>
    </section>

    <section v-else-if="activeTab === 'breeds'" class="panel-shell">
      <div class="panel-header">
        <div>
          <h2>品种基准</h2>
          <p>用于健康分析、成年体重均值判断、默认事件建议和后续报告基准；体重单位为 {{ weightUnit }}，花费单位为 {{ currencyUnit }}。</p>
        </div>
        <button class="btn-action" :disabled="isReadonly" @click="addBreed">
          <Plus :size="14" />
          新增品种
        </button>
      </div>
      <HealthMetricGuidance :weight-unit="weightUnit" :currency-unit="currencyUnit" />
      <div class="breed-list">
        <article v-for="(breed, index) in breeds" :key="`${breed.id}-${index}`" class="breed-card">
          <div class="breed-title">
            <input :value="breed.label" :disabled="isReadonly" placeholder="品种名称" @input="patchListItem('breeds', index, { label: ($event.target as HTMLInputElement).value })">
            <button class="icon-action danger" :disabled="isReadonly" @click="removeListItem('breeds', index)">
              <Trash2 :size="14" />
            </button>
          </div>
          <div class="breed-fields">
            <label>ID<input :value="breed.id" :disabled="isReadonly" @input="patchListItem('breeds', index, { id: ($event.target as HTMLInputElement).value })"></label>
            <label>类型
              <select :value="breed.type" :disabled="isReadonly" @change="patchListItem('breeds', index, { type: ($event.target as HTMLSelectElement).value })">
                <option v-for="type in enabledTypes" :key="type.id" :value="type.id">{{ type.label || type.id }}</option>
              </select>
            </label>
            <label>体型
              <select :value="breed.size || 'small'" :disabled="isReadonly" @change="patchListItem('breeds', index, { size: ($event.target as HTMLSelectElement).value })">
                <option value="small">小型</option>
                <option value="medium">中型</option>
                <option value="large">大型</option>
              </select>
            </label>
            <label>成年体重下限（{{ weightUnit }}）<input type="number" :value="breed.weight_ranges?.adult?.min || 0" :disabled="isReadonly" @input="patchAdultWeight(index, 'min', ($event.target as HTMLInputElement).value)"></label>
            <label>成年体重均值（{{ weightUnit }}）<input type="number" :value="breed.weight_ranges?.adult?.average || 0" :disabled="isReadonly" @input="patchAdultWeight(index, 'average', ($event.target as HTMLInputElement).value)"></label>
            <label>成年体重上限（{{ weightUnit }}）<input type="number" :value="breed.weight_ranges?.adult?.max || 0" :disabled="isReadonly" @input="patchAdultWeight(index, 'max', ($event.target as HTMLInputElement).value)"></label>
            <label>月均花费下限（{{ currencyUnit }}）<input type="number" :value="breed.monthly_expense?.min || 0" :disabled="isReadonly" @input="patchMonthlyExpense(index, 'min', ($event.target as HTMLInputElement).value)"></label>
            <label>月均花费均值（{{ currencyUnit }}）<input type="number" :value="breed.monthly_expense?.average || 0" :disabled="isReadonly" @input="patchMonthlyExpense(index, 'average', ($event.target as HTMLInputElement).value)"></label>
            <label>月均花费上限（{{ currencyUnit }}）<input type="number" :value="breed.monthly_expense?.max || 0" :disabled="isReadonly" @input="patchMonthlyExpense(index, 'max', ($event.target as HTMLInputElement).value)"></label>
          </div>
        </article>
      </div>
    </section>

    <section v-else-if="activeTab === 'avatars'" class="panel-shell">
      <div class="panel-header">
        <div>
          <h2>默认头像列表</h2>
          <p>只维护头像素材池：头像文件和头像名。类型、品种不和头像绑定。</p>
        </div>
        <div class="panel-actions">
          <button class="btn-action" :disabled="uploadingAvatar" @click="chooseAvatar('account')">
            <Upload :size="14" /> 上传账号头像
          </button>
          <button v-if="authStore.isAdmin" class="btn-action primary" :disabled="uploadingAvatar" @click="chooseAvatar('global')">
            <Upload :size="14" /> 上传全局头像
          </button>
          <button class="btn-action" :disabled="isReadonly" @click="addAvatar">
            <Plus :size="14" /> 新增路径项
          </button>
        </div>
      </div>
      <div class="avatar-list">
        <article v-for="(preset, index) in avatars" :key="`${preset.id}-${index}`" class="avatar-row">
          <div class="avatar-preview">
            <MediaDisplay v-if="String(preset.asset || '').startsWith('/') || String(preset.asset || '').startsWith('http')" :src="preset.asset" alt="" />
            <span v-else>{{ String(preset.name || preset.id || '?').slice(0, 1) }}</span>
          </div>
          <div class="avatar-fields">
            <input :value="preset.id" :disabled="isReadonly" placeholder="id" @input="patchListItem('avatar_presets', index, { id: ($event.target as HTMLInputElement).value })">
            <input :value="preset.name || preset.label" :disabled="isReadonly" placeholder="头像名" @input="patchListItem('avatar_presets', index, { name: ($event.target as HTMLInputElement).value })">
            <input :value="preset.asset" :disabled="isReadonly" placeholder="头像文件路径，如 /defaults/bird-avatar-green.svg" @input="patchListItem('avatar_presets', index, { asset: ($event.target as HTMLInputElement).value })">
          </div>
          <button class="icon-action danger" :disabled="isReadonly" @click="removeListItem('avatar_presets', index)">
            <Trash2 :size="14" />
          </button>
        </article>
      </div>
      <div v-if="!isDemoMode()" class="version-history">
        <h3>我的头像预设 <small v-if="privateAvatarVersion !== undefined">v{{ privateAvatarVersion }}</small></h3>
        <p class="muted">只能管理本账号上传的头像。停用不会改动已使用头像的历史档案。</p>
        <div v-if="privateAvatarVersion == null" class="notice-card">当前服务端未返回账号头像版本，请刷新或更新服务端后管理。</div>
        <div v-else-if="!privateAvatarPresets.length" class="notice-card">尚未上传私有头像。</div>
        <article v-for="preset in privateAvatarPresets" :key="preset.id" class="avatar-row">
          <div class="avatar-preview"><MediaDisplay :src="preset.asset" alt="" /></div>
          <div class="avatar-fields">
            <strong>{{ preset.name }} · {{ preset.enabled === false ? '已停用' : '启用' }}</strong>
            <label>排序 <input type="number" min="0" max="100000" :value="preset.sort ?? 10" :disabled="!!savingPrivateAvatar" @change="changePrivateAvatarSort(preset, ($event.target as HTMLInputElement).value)"></label>
          </div>
          <div class="panel-actions">
            <button class="btn-action" :disabled="!!savingPrivateAvatar" @click="editPrivateAvatar(preset)">改名</button>
            <button class="btn-action" :disabled="!!savingPrivateAvatar" @click="setPrivateAvatarEnabled(preset)">{{ preset.enabled === false ? '恢复' : '停用' }}</button>
          </div>
        </article>
      </div>
      <div v-if="authStore.isAdmin" class="version-history">
        <h3>配置版本历史</h3>
        <article v-for="item in history" :key="item.id" class="version-row">
          <div>
            <strong>v{{ item.version }}</strong>
            <span>{{ new Date(item.created_at).toLocaleString('zh-CN') }}</span>
            <small>类型 {{ item.summary?.types || 0 }} · 品种 {{ item.summary?.breeds || 0 }} · 头像 {{ item.summary?.avatar_presets || 0 }}</small>
          </div>
          <button class="btn-action" :disabled="item.version === config?.version" @click="rollbackVersion(item.version)">
            {{ item.version === config?.version ? '当前版本' : '回滚到此版本' }}
          </button>
        </article>
      </div>
    </section>

    <section v-else-if="activeTab === 'taxonomy'" class="panel-shell">
      <div class="panel-header">
        <div>
          <h2>记录分类与标签</h2>
          <p>Web 在这里统一管理分类、图标、颜色、排序和别名；Flutter 只读取这份配置。</p>
        </div>
      </div>

      <div class="taxonomy-board">
        <article v-for="group in taxonomyGroups" :key="group.key" class="taxonomy-group">
          <div class="taxonomy-group-head">
            <div>
              <h3>{{ group.label }}</h3>
              <p>{{ group.description }}</p>
            </div>
            <button class="btn-action" :disabled="isReadonly" @click="addTaxonomyItem(group.key)">
              <Plus :size="14" />
              新增
            </button>
          </div>

          <div class="taxonomy-table">
            <div class="taxonomy-head taxonomy-grid">
              <span>ID</span>
              <span>名称</span>
              <span>图标</span>
              <span>颜色</span>
              <span>排序</span>
              <span>别名</span>
              <span>启用</span>
              <span></span>
            </div>
            <div
              v-for="(item, index) in recordCategories[group.key] || []"
              :key="`${group.key}-${item.id}-${index}`"
              class="taxonomy-row taxonomy-grid"
            >
              <input :value="item.id" :disabled="isReadonly || item.fixed" @input="patchTaxonomyItem(group.key, index, { id: ($event.target as HTMLInputElement).value })">
              <input :value="item.label" :disabled="isReadonly" @input="patchTaxonomyItem(group.key, index, { label: ($event.target as HTMLInputElement).value })">
              <input :value="item.icon" :disabled="isReadonly" @input="patchTaxonomyItem(group.key, index, { icon: ($event.target as HTMLInputElement).value })">
              <label class="color-cell">
                <input type="color" :value="item.color || '#64748b'" :disabled="isReadonly" @input="patchTaxonomyItem(group.key, index, { color: ($event.target as HTMLInputElement).value })">
                <input :value="item.color" :disabled="isReadonly" @input="patchTaxonomyItem(group.key, index, { color: ($event.target as HTMLInputElement).value })">
              </label>
              <input type="number" :value="item.sort || 0" :disabled="isReadonly" @input="patchTaxonomyItem(group.key, index, { sort: Number(($event.target as HTMLInputElement).value) || 0 })">
              <input :value="(item.aliases || []).join(', ')" :disabled="isReadonly" placeholder="旧 id，逗号分隔" @input="patchTaxonomyAliases(group.key, index, ($event.target as HTMLInputElement).value)">
              <label class="switch-line">
                <input
                  type="checkbox"
                  :checked="item.enabled !== false"
                  :disabled="isReadonly || (group.key === 'photo_tags' && item.fixed)"
                  @change="patchTaxonomyItem(group.key, index, { enabled: ($event.target as HTMLInputElement).checked })"
                >
                <span>{{ item.enabled === false ? '关闭' : '启用' }}</span>
              </label>
              <button class="icon-action danger" :disabled="isReadonly || (group.key === 'photo_tags' && item.fixed)" @click="removeTaxonomyItem(group.key, index)">
                <Trash2 :size="14" />
              </button>
            </div>
          </div>
        </article>
      </div>
    </section>

    <section v-else class="panel-shell">
      <div class="panel-header">
        <div>
          <h2>高级 JSON</h2>
          <p>批量调整、迁移和备份用。应用后会同步到上面的管理面板。</p>
        </div>
        <button class="btn-action" @click="applyJsonDraft">应用 JSON</button>
      </div>
      <textarea v-model="jsonText" class="config-editor" spellcheck="false" :disabled="loading" />
      <p v-if="errorText" class="error-text">{{ errorText }}</p>
    </section>

    <p v-if="errorText && activeTab !== 'json'" class="error-text">{{ errorText }}</p>
  </SettingsPageLayout>
</template>

<style scoped>
.btn-action {
  display: inline-flex;
  white-space: nowrap;
  align-items: center;
  justify-content: center;
  gap: 6px;
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg-elevated);
  color: var(--color-text);
  padding: 8px 12px;
  min-height: 36px;
  cursor: pointer;
}

.btn-action.primary {
  background: var(--color-primary);
  border-color: var(--color-primary);
  color: white;
}

.panel-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  justify-content: flex-end;
}

.version-history {
  display: grid;
  gap: 10px;
  margin-top: 20px;
  padding-top: 18px;
  border-top: 1px solid var(--color-border);
}

.version-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 12px;
  border: 1px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
}

.version-row > div {
  display: grid;
  gap: 3px;
}

.version-row span,
.version-row small {
  color: var(--color-text-secondary);
}

.btn-action:disabled,
.icon-action:disabled {
  opacity: 0.45;
  cursor: not-allowed;
}

.notice-card,
.summary-card,
.panel-shell {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius);
  background: var(--color-bg-elevated);
}

.notice-card {
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding: 14px 16px;
  color: var(--color-text-secondary);
}

.notice-card strong,
.summary-card strong,
.panel-header h2 {
  color: var(--color-text);
}

.summary-grid {
  display: grid;
  grid-template-columns: repeat(5, minmax(0, 1fr));
  gap: 12px;
}

.summary-card {
  display: flex;
  flex-direction: column;
  min-width: 0;
  gap: 6px;
  padding: 16px;
}

.summary-card span,
.summary-card small,
.panel-header p {
  color: var(--color-text-secondary);
  font-size: 12px;
}

.summary-card strong {
  font-size: 28px;
  line-height: 1;
}

.summary-card small {
  overflow-wrap: anywhere;
}

.config-tabs {
  display: grid;
  grid-template-columns: repeat(5, minmax(0, 1fr));
  gap: 10px;
}

.config-tabs button {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
  padding: 11px 10px;
  cursor: pointer;
  font-weight: 700;
}

.config-tabs button.active {
  color: var(--color-primary);
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.panel-shell {
  padding: 16px;
}

.panel-header {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 16px;
  margin-bottom: 14px;
}

.panel-header h2 {
  margin: 0 0 4px;
}

.panel-header p {
  margin: 0;
}

.table-list,
.breed-list,
.avatar-list,
.taxonomy-board {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.type-grid {
  display: grid;
  grid-template-columns: 1.2fr 1.2fr 1fr 110px 40px;
  gap: 10px;
  align-items: center;
}

.table-head {
  color: var(--color-text-secondary);
  font-size: 12px;
  padding: 0 10px;
}

.table-row,
.breed-card,
.avatar-row,
.taxonomy-group {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg);
  padding: 10px;
}

.taxonomy-group-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 14px;
  margin-bottom: 10px;
}

.taxonomy-group-head h3 {
  color: var(--color-text);
  margin: 0 0 4px;
}

.taxonomy-group-head p {
  color: var(--color-text-secondary);
  font-size: 12px;
  margin: 0;
}

.taxonomy-table {
  display: flex;
  flex-direction: column;
  gap: 8px;
  overflow-x: auto;
}

.taxonomy-grid {
  display: grid;
  grid-template-columns: minmax(120px, 1fr) minmax(110px, 1fr) minmax(110px, 1fr) minmax(150px, 1.2fr) 84px minmax(150px, 1.2fr) 92px 36px;
  gap: 8px;
  align-items: center;
  min-width: 980px;
}

.taxonomy-head {
  color: var(--color-text-secondary);
  font-size: 12px;
  padding: 0 8px;
}

.taxonomy-row {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg-elevated);
  padding: 8px;
}

.color-cell {
  display: grid;
  grid-template-columns: 38px 1fr;
  gap: 6px;
}

.color-cell input[type="color"] {
  padding: 3px;
}

input,
select,
textarea {
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg-elevated);
  color: var(--color-text);
}

input,
select {
  min-width: 0;
  height: 36px;
  padding: 0 10px;
}

.switch-line {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  color: var(--color-text-secondary);
}

.switch-line input {
  width: 16px;
  height: 16px;
}

.icon-action {
  width: 34px;
  height: 34px;
  border: 1.5px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  background: var(--color-bg-elevated);
  color: var(--color-text);
  cursor: pointer;
}

.icon-action.danger {
  color: var(--color-danger);
}

.breed-title {
  display: grid;
  grid-template-columns: 1fr 34px;
  gap: 10px;
  margin-bottom: 10px;
}

.breed-fields {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: 10px;
}

.breed-fields label {
  display: flex;
  flex-direction: column;
  gap: 5px;
  color: var(--color-text-secondary);
  font-size: 12px;
}

.avatar-row {
  display: grid;
  grid-template-columns: 48px 1fr 34px;
  align-items: center;
  gap: 12px;
}

.avatar-preview {
  width: 44px;
  height: 44px;
  border: 1.5px solid var(--color-border);
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-bg-elevated);
  color: var(--color-text);
  font-weight: 800;
  overflow: hidden;
}

.avatar-preview img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.avatar-fields {
  display: grid;
  grid-template-columns: minmax(120px, 1fr) minmax(140px, 1fr) minmax(220px, 2fr);
  gap: 8px;
}

.config-editor {
  width: 100%;
  min-height: 520px;
  resize: vertical;
  padding: 14px;
  font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
  font-size: 12px;
  line-height: 1.55;
}

.error-text {
  color: var(--color-danger);
  margin: 10px 0 0;
}

@media (max-width: 900px) {
  .summary-grid,
  .config-tabs {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }

  .type-grid,
  .breed-fields,
  .avatar-fields {
    grid-template-columns: 1fr;
  }

  .avatar-row {
    grid-template-columns: 44px 1fr;
  }

  .avatar-row .icon-action {
    grid-column: 2;
    justify-self: end;
  }

  .panel-header {
    flex-direction: column;
  }
}
</style>
