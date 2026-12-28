<script setup lang="ts">
import { computed, onMounted, reactive, ref } from 'vue'
import { storeToRefs } from 'pinia'
import { useRouter } from 'vue-router'
import { message, Modal } from 'ant-design-vue'
import {
  AlertTriangle,
  ArrowLeft,
  CheckCircle,
  Clock,
  Cloud,
  DatabaseBackup,
  Edit3,
  Play,
  Plus,
  RefreshCw,
  RotateCcw,
  Trash2,
} from 'lucide-vue-next'
import { backupApi, type BackupProvider, type BackupRemote } from '@/api/backup'
import { useAuthStore } from '@/stores/auth'
import { useBackupStore } from '@/stores/backup'

const router = useRouter()
const authStore = useAuthStore()
const backupStore = useBackupStore()
const { runs, remotes, schedules, loading, progress } = storeToRefs(backupStore)
const isAdmin = computed(() => authStore.isAdmin)

const backupOpen = ref(false)
const remoteOpen = ref(false)
const scheduleOpen = ref(false)
const busy = ref(false)
const editingRemoteId = ref<string>()
const editingScheduleId = ref<string>()
const backupForm = reactive({ password: '', remote_ids: [] as string[], include_attachments: true })
const remoteForm = reactive({
  name: '',
  provider: 'webdav' as BackupProvider,
  is_enabled: true,
  config: {} as Record<string, string>,
})
const scheduleForm = reactive({
  name: '',
  cron_expression: '0 4 * * *',
  retention_days: 30,
  remote_ids: [] as string[],
  include_attachments: true,
  encrypt: true,
  password: '',
  is_enabled: true,
})

const providerFields = computed(() => ({
  webdav: [
    ['url', 'WebDAV 地址', 'https://dav.example.com/remote.php/dav/files/user'],
    ['username', '用户名', 'backup-user'],
    ['password', '密码', ''],
    ['path', '远端目录', 'haypet-backups'],
  ],
  s3: [
    ['endpoint', 'S3 Endpoint', 'https://s3.example.com'],
    ['region', 'Region', 'us-east-1'],
    ['bucket', 'Bucket', 'haypet-backups'],
    ['access_key', 'Access Key', ''],
    ['secret_key', 'Secret Key', ''],
    ['path', '对象前缀', 'haypet-backups'],
  ],

}[remoteForm.provider]))

function resetRemote(provider: BackupProvider = 'webdav') {
  editingRemoteId.value = undefined
  Object.assign(remoteForm, { name: '', provider, is_enabled: true, config: {} })
}

function editRemote(remote: BackupRemote) {
  editingRemoteId.value = remote.id
  Object.assign(remoteForm, {
    name: remote.name,
    provider: remote.provider,
    is_enabled: remote.is_enabled,
    config: { ...remote.config },
  })
  remoteOpen.value = true
}

async function saveRemote() {
  busy.value = true
  try {
    await backupStore.saveRemote(
      {
        name: remoteForm.name,
        provider: remoteForm.provider,
        is_enabled: remoteForm.is_enabled,
        config: Object.fromEntries(providerFields.value.map(([key]) => [key, remoteForm.config[key] ?? ""])),
      },
      editingRemoteId.value,
    )
    remoteOpen.value = false
    message.success('远端配置已保存')
  } catch (error: any) {
    message.error(error.response?.data?.detail || '远端配置保存失败')
  } finally {
    busy.value = false
  }
}

async function testRemote(id: string) {
  try {
    await backupApi.testRemote(id)
    message.success('连接测试成功')
  } catch (error: any) {
    message.error(error.response?.data?.detail || '连接测试失败')
  }
}

async function toggleRemote(remote: BackupRemote, enabled: boolean) {
  await backupStore.saveRemote({
    name: remote.name,
    provider: remote.provider,
    config: remote.config,
    is_enabled: enabled,
  }, remote.id)
}

function removeRemote(id: string) {
  Modal.confirm({
    title: '删除远端配置？',
    content: '已有远端对象不会被删除。',
    async onOk() {
      await backupApi.deleteRemote(id)
      await backupStore.refresh()
    },
  })
}

function resetSchedule() {
  editingScheduleId.value = undefined
  Object.assign(scheduleForm, {
    name: '', cron_expression: '0 4 * * *', retention_days: 30,
    remote_ids: [], include_attachments: true, encrypt: true,
    password: '', is_enabled: true,
  })
}

function editSchedule(schedule: typeof schedules.value[number]) {
  editingScheduleId.value = schedule.id
  const available = new Set(remotes.value.map(remote => remote.id))
  const selected = schedule.remote_ids.filter(id => available.has(id))
  if (selected.length !== schedule.remote_ids.length) message.warning('旧远端已停用，请确认新的备份目标后保存')
  Object.assign(scheduleForm, { ...schedule, remote_ids: selected, password: '' })
  scheduleOpen.value = true
}

async function saveSchedule() {
  if (!editingScheduleId.value && !scheduleForm.password) {
    message.warning('新计划必须设置加密密码')
    return
  }
  busy.value = true
  try {
    await backupStore.saveSchedule({ ...scheduleForm }, editingScheduleId.value)
    scheduleOpen.value = false
    message.success('备份计划已保存')
  } catch (error: any) {
    message.error(error.response?.data?.detail || '备份计划保存失败')
  } finally {
    busy.value = false
  }
}

function removeSchedule(id: string) {
  Modal.confirm({
    title: '删除备份计划？',
    async onOk() {
      await backupApi.deleteSchedule(id)
      await backupStore.refresh()
    },
  })
}

async function createBackup() {
  if (!backupForm.password) return message.warning('请输入快照加密密码')
  busy.value = true
  try {
    await backupStore.create(
      backupForm.password,
      backupForm.remote_ids,
      backupForm.include_attachments,
    )
    backupOpen.value = false
    backupForm.password = ''
    message.success('服务器快照已完成')
  } catch (error: any) {
    message.error(error.response?.data?.detail || '备份失败')
  } finally {
    busy.value = false
  }
}

function restoreBackup(runId: string) {
  let password = ''
  Modal.confirm({
    title: '恢复整个服务器快照？',
    content: () => '该操作会覆盖所有账号数据库和附件。请确认当前服务已停止写入。',
    okText: '覆盖并恢复',
    okType: 'danger',
    async onOk() {
      password = window.prompt('输入快照加密密码') || ''
      if (!password) throw new Error('需要快照密码')
      await backupApi.restore(runId, password)
      message.success('恢复完成，请重启服务')
      await backupStore.refresh()
    },
  })
}

function formatSize(bytes: number) {
  if (bytes < 1024) return `${bytes} B`
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`
  return `${(bytes / 1024 / 1024).toFixed(1)} MB`
}

onMounted(async () => {
  if (!authStore.user) await authStore.fetchCurrentUser()
  if (authStore.isAdmin) await backupStore.refresh()
})
</script>

<template>
  <main class="backup-page">
    <header class="page-header">
      <a-button class="icon-button" aria-label="返回" @click="router.back()"><ArrowLeft :size="18" /></a-button>
      <div class="heading"><h1>服务器快照备份</h1><p>管理员实例级灾备</p></div>
      <a-button :loading="loading" aria-label="刷新" @click="backupStore.refresh"><RefreshCw :size="16" /></a-button>
    </header>

    <a-alert v-if="!isAdmin" type="error" show-icon message="仅管理员可访问服务器快照"
      description="快照包含所有账号数据库和附件，普通账号不能创建、查看或恢复。" />

    <template v-else>
      <a-alert type="warning" show-icon message="实例级安全边界"
        description="这里创建和恢复的是完整服务器快照，包含所有账号。恢复会覆盖当前数据库及附件，只能由管理员执行。" />

      <section class="toolbar">
        <div><h2>手动备份</h2><p>创建 AES-256 加密快照，可同时上传到已启用远端。</p></div>
        <a-button type="primary" @click="backupOpen = true"><DatabaseBackup :size="16" />创建快照</a-button>
      </section>
      <a-progress v-if="progress" :percent="progress" />

      <section class="section">
        <div class="section-title"><div><h2>外部存储</h2><p>凭证加密保存在服务器。</p></div>
          <a-button @click="resetRemote(); remoteOpen = true"><Plus :size="16" />新增远端</a-button></div>
        <a-empty v-if="!remotes.length" description="暂无远端配置" />
        <div v-else class="rows">
          <div v-for="remote in remotes" :key="remote.id" class="row">
            <Cloud :size="20" /><div class="grow"><strong>{{ remote.name }}</strong><span>{{ remote.provider.toUpperCase() }}</span></div>
            <a-switch :checked="remote.is_enabled" @change="(v: boolean) => toggleRemote(remote, v)" />
            <a-button aria-label="连接测试" @click="testRemote(remote.id)"><Play :size="15" /></a-button>
            <a-button aria-label="编辑" @click="editRemote(remote)"><Edit3 :size="15" /></a-button>
            <a-button danger aria-label="删除" @click="removeRemote(remote.id)"><Trash2 :size="15" /></a-button>
          </div>
        </div>
      </section>

      <section class="section">
        <div class="section-title"><div><h2>定时计划</h2><p>使用标准五段 cron 表达式。</p></div>
          <a-button @click="resetSchedule(); scheduleOpen = true"><Plus :size="16" />新增计划</a-button></div>
        <a-empty v-if="!schedules.length" description="暂无备份计划" />
        <div v-else class="rows">
          <div v-for="schedule in schedules" :key="schedule.id" class="row">
            <Clock :size="20" /><div class="grow"><strong>{{ schedule.name }}</strong><span>{{ schedule.cron_expression }} · 保留 {{ schedule.retention_days }} 天</span></div>
            <a-tag :color="schedule.is_enabled ? 'green' : 'default'">{{ schedule.is_enabled ? '启用' : '停用' }}</a-tag>
            <a-button aria-label="编辑" @click="editSchedule(schedule)"><Edit3 :size="15" /></a-button>
            <a-button danger aria-label="删除" @click="removeSchedule(schedule.id)"><Trash2 :size="15" /></a-button>
          </div>
        </div>
      </section>

      <section class="section">
        <div class="section-title"><div><h2>运行历史</h2><p>恢复操作会覆盖整个实例。</p></div></div>
        <a-empty v-if="!runs.length" description="暂无备份历史" />
        <div v-else class="rows">
          <div v-for="run in runs" :key="run.id" class="row">
            <CheckCircle v-if="run.status === 'completed'" class="success" :size="20" />
            <AlertTriangle v-else class="warning" :size="20" />
            <div class="grow"><strong>{{ run.status }}</strong><span>{{ new Date(run.started_at).toLocaleString() }} · {{ formatSize(run.file_size) }}</span><small v-if="run.error_message">{{ run.error_message }}</small></div>
            <a-button v-if="run.status === 'completed' && run.download_available" danger @click="restoreBackup(run.id)"><RotateCcw :size="15" />恢复</a-button>
          </div>
        </div>
      </section>
    </template>

    <a-modal v-model:open="backupOpen" title="创建服务器快照" :confirm-loading="busy" @ok="createBackup">
      <a-form layout="vertical"><a-form-item label="加密密码" required><a-input-password v-model:value="backupForm.password" /></a-form-item>
        <a-form-item label="上传远端"><a-select v-model:value="backupForm.remote_ids" mode="multiple" :options="remotes.filter(r => r.is_enabled).map(r => ({ label: r.name, value: r.id }))" /></a-form-item>
        <a-checkbox v-model:checked="backupForm.include_attachments">包含全部账号附件</a-checkbox></a-form>
    </a-modal>

    <a-modal wrap-class-name="backup-remote-modal" v-model:open="remoteOpen" :title="editingRemoteId ? '编辑远端' : '新增远端'" :confirm-loading="busy" @ok="saveRemote">
      <a-form layout="vertical"><a-form-item label="名称" required><a-input v-model:value="remoteForm.name" /></a-form-item>
        <a-form-item label="提供商" required><a-segmented v-model:value="remoteForm.provider" :options="[{label:'WebDAV',value:'webdav'},{label:'S3',value:'s3'}]" /></a-form-item>
        <a-form-item v-for="field in providerFields" :key="field[0]" :label="field[1]" required>
          <a-input-password v-if="['password','secret_key'].includes(field[0])" v-model:value="remoteForm.config[field[0]]" :placeholder="field[2]" />
          <a-input v-else v-model:value="remoteForm.config[field[0]]" :placeholder="field[2]" />
        </a-form-item><a-checkbox v-model:checked="remoteForm.is_enabled">启用此远端</a-checkbox></a-form>
    </a-modal>

    <a-modal v-model:open="scheduleOpen" :title="editingScheduleId ? '编辑计划' : '新增计划'" :confirm-loading="busy" @ok="saveSchedule">
      <a-form layout="vertical"><a-form-item label="名称" required><a-input v-model:value="scheduleForm.name" /></a-form-item>
        <a-form-item label="Cron" required><a-input v-model:value="scheduleForm.cron_expression" /></a-form-item>
        <a-form-item label="保留天数"><a-input-number v-model:value="scheduleForm.retention_days" :min="1" :max="3650" /></a-form-item>
        <a-form-item label="上传远端"><a-select v-model:value="scheduleForm.remote_ids" mode="multiple" :options="remotes.filter(r => r.is_enabled).map(r => ({ label: r.name, value: r.id }))" /></a-form-item>
        <a-form-item label="加密密码" :required="!editingScheduleId"><a-input-password v-model:value="scheduleForm.password" :placeholder="editingScheduleId ? '留空则保持现有密码' : ''" /></a-form-item>
        <a-space><a-checkbox v-model:checked="scheduleForm.include_attachments">包含附件</a-checkbox><a-checkbox v-model:checked="scheduleForm.is_enabled">启用计划</a-checkbox></a-space></a-form>
    </a-modal>
  </main>
</template>

<style scoped>
.backup-page { max-width: 1040px; margin: 0 auto; padding: 24px; display: grid; gap: 18px; color: var(--color-text); }
.page-header, .toolbar, .section-title, .row { display: flex; align-items: center; gap: 12px; }
.heading, .grow { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 3px; }
h1, h2, p { margin: 0; } h1 { font-size: 22px; } h2 { font-size: 16px; }
p, .row span, .row small { color: var(--color-text-secondary); font-size: 13px; }
.toolbar, .section { padding: 18px; background: var(--color-bg-elevated); border: 1px solid var(--color-border); border-radius: var(--sketch-radius-sm); }
.toolbar > div, .section-title > div { flex: 1; } .section { display: grid; gap: 14px; }
.rows { border-top: 1px solid var(--color-border); } .row { min-height: 62px; padding: 10px 0; border-bottom: 1px solid var(--color-border); }
.row:last-child { border-bottom: 0; } .success { color: var(--color-success); } .warning { color: var(--color-warning); }
.icon-button { width: 36px; padding: 0; } :deep(.ant-btn) { display: inline-flex; align-items: center; justify-content: center; gap: 6px; }
@media (max-width: 700px) { .backup-page { padding: 14px; } .toolbar, .section-title { align-items: flex-start; flex-wrap: wrap; } .row { flex-wrap: wrap; } .row .grow { flex-basis: calc(100% - 40px); } }
/* Keep form actions visible at desktop and phone heights. Only the body scrolls. */
:global(.backup-remote-modal .ant-modal) { top: 24px; padding-bottom: 0; max-width: calc(100vw - 32px); }
:global(.backup-remote-modal .ant-modal-content) { display: flex; flex-direction: column; max-height: calc(100dvh - 48px); }
:global(.backup-remote-modal .ant-modal-header), :global(.backup-remote-modal .ant-modal-footer) { flex: 0 0 auto; }
:global(.backup-remote-modal .ant-modal-body) { min-height: 0; overflow-y: auto; overscroll-behavior: contain; }
:global(.backup-remote-modal .ant-form-item) { margin-bottom: 14px; }
@media (max-width: 700px) {
  :global(.backup-remote-modal .ant-modal) { top: 12px; max-width: calc(100vw - 24px); }
  :global(.backup-remote-modal .ant-modal-content) { max-height: calc(100dvh - 24px); }
}

</style>
