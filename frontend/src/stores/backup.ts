import { defineStore } from 'pinia'
import { computed, ref } from 'vue'
import {
  backupApi,
  type BackupRemote,
  type BackupRun,
  type BackupSchedule,
  type RemotePayload,
  type SchedulePayload,
} from '@/api/backup'

export const useBackupStore = defineStore('backup', () => {
  const runs = ref<BackupRun[]>([])
  const remotes = ref<BackupRemote[]>([])
  const schedules = ref<BackupSchedule[]>([])
  const loading = ref(false)
  const progress = ref(0)
  const activeRun = computed(() =>
    runs.value.find((run) => run.status === 'running' || run.status === 'pending'),
  )

  async function refresh() {
    loading.value = true
    try {
      const result = await Promise.all([
        backupApi.runs(),
        backupApi.remotes(),
        backupApi.schedules(),
      ])
      runs.value = result[0]
      remotes.value = result[1]
      schedules.value = result[2]
    } finally {
      loading.value = false
    }
  }

  async function create(password: string, remoteIds: string[], includeAttachments = true) {
    progress.value = 5
    try {
      await backupApi.run({
        password,
        remote_ids: remoteIds,
        include_attachments: includeAttachments,
      })
      progress.value = 100
      await refresh()
    } finally {
      window.setTimeout(() => {
        progress.value = 0
      }, 800)
    }
  }

  async function saveRemote(payload: RemotePayload, id?: string) {
    if (id) await backupApi.updateRemote(id, payload)
    else await backupApi.createRemote(payload)
    await refresh()
  }

  async function saveSchedule(payload: SchedulePayload, id?: string) {
    if (id) await backupApi.updateSchedule(id, payload)
    else await backupApi.createSchedule(payload)
    await refresh()
  }

  return {
    runs,
    remotes,
    schedules,
    loading,
    progress,
    activeRun,
    refresh,
    create,
    saveRemote,
    saveSchedule,
  }
})
