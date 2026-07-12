<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue'
import { BookOpen, Clock3, Headphones, Play, RotateCcw, Settings, Trash2 } from 'lucide-vue-next'
import { useI18n } from 'vue-i18n'
import MediaUpload from '@/components/library/MediaUpload.vue'
import { useOnlineLessonsStore } from '@/stores/onlineLessons'
import type { MediaItem } from '@/api/media'
import TagSelector from '@/components/tags/TagSelector.vue'
import TagChips from '@/components/tags/TagChips.vue'
import TagManager from '@/components/tags/TagManager.vue'
import { useUserTags } from '@/composables/useUserTags'

const { t } = useI18n()
const lessonsStore = useOnlineLessonsStore()
const userTags = useUserTags('online_lesson')

const activeAudio = ref<MediaItem | null>(null)
const loopCount = ref(1)
const timerMinutes = ref(10)
const playerRef = ref<HTMLAudioElement | null>(null)
const playingStartedAt = ref<number | null>(null)
const completedLoops = ref(0)
const selectedTagIds = ref<string[]>([])
const managerVisible = ref(false)
const scheduledAt = ref('')
let scheduleTimer: number | null = null

const totalMinutes = computed(() => Math.round(lessonsStore.stats.totalSeconds / 60))
const activeSrc = computed(() => activeAudio.value?.url || '')

onMounted(async () => {
  await Promise.all([lessonsStore.fetchAll(), userTags.load()])
  const saved = localStorage.getItem('online_lessons_schedule')
  if (saved) {
    try {
      const schedule = JSON.parse(saved)
      scheduledAt.value = schedule.scheduledAt || ''
      loopCount.value = Number(schedule.loopCount || 1)
      timerMinutes.value = Number(schedule.timerMinutes || 10)
      activeAudio.value = lessonsStore.currentAudio.find(item => item.id === schedule.audioId) || null
      armSchedule()
    } catch { /* ignore */ }
  }
})
onBeforeUnmount(() => { if (scheduleTimer !== null) window.clearTimeout(scheduleTimer) })

function formatSize(bytes?: number): string {
  if (!bytes) return '未知大小'
  if (bytes < 1024 * 1024) return `${Math.round(bytes / 1024)} KB`
  return `${(bytes / 1024 / 1024).toFixed(1)} MB`
}

function formatSeconds(seconds?: number): string {
  if (!seconds) return '未读取'
  const minutes = Math.floor(seconds / 60)
  const remain = seconds % 60
  return `${minutes}:${String(remain).padStart(2, '0')}`
}

function onUploadError(message: string) {
  lessonsStore.error = message
}

async function handleUpload(file: File) {
  const item = await lessonsStore.uploadAudio(file, selectedTagIds.value)
  if (item) activeAudio.value = item
}

function selectAudio(item: MediaItem) {
  activeAudio.value = item
  completedLoops.value = 0
  playingStartedAt.value = null
  selectedTagIds.value = Array.isArray(item.tags) ? [...item.tags] : []
}

async function saveAudioTags() {
  if (!activeAudio.value) return
  await lessonsStore.updateAudioTags(activeAudio.value.id, selectedTagIds.value)
}

async function startPlayback() {
  if (!playerRef.value || !activeAudio.value) return
  completedLoops.value = 0
  playingStartedAt.value = Date.now()
  await playerRef.value.play()
  if (timerMinutes.value > 0) {
    window.setTimeout(() => {
      if (!playerRef.value || playerRef.value.paused) return
      playerRef.value.pause()
      void commitPlayback(false, 'timer')
    }, timerMinutes.value * 60 * 1000)
  }
}

function armSchedule() {
  if (scheduleTimer !== null) window.clearTimeout(scheduleTimer)
  scheduleTimer = null
  if (!scheduledAt.value || !activeAudio.value) return
  const delay = new Date(scheduledAt.value).getTime() - Date.now()
  if (delay <= 0) return
  scheduleTimer = window.setTimeout(async () => {
    try {
      await nextTick()
      await startPlayback()
      clearSchedule()
    } catch {
      lessonsStore.error = '浏览器阻止了自动播放，请点击开始播放'
    }
  }, Math.min(delay, 2_147_483_647))
}

function saveSchedule() {
  if (!activeAudio.value || !scheduledAt.value) return
  localStorage.setItem('online_lessons_schedule', JSON.stringify({
    audioId: activeAudio.value.id,
    scheduledAt: scheduledAt.value,
    loopCount: loopCount.value,
    timerMinutes: timerMinutes.value,
  }))
  armSchedule()
}

function clearSchedule() {
  if (scheduleTimer !== null) window.clearTimeout(scheduleTimer)
  scheduleTimer = null
  scheduledAt.value = ''
  localStorage.removeItem('online_lessons_schedule')
}

async function handleEnded() {
  if (!playerRef.value || !activeAudio.value) return
  completedLoops.value += 1
  if (completedLoops.value < loopCount.value) {
    playerRef.value.currentTime = 0
    await playerRef.value.play()
    return
  }
  await commitPlayback(true, 'completed')
}

async function commitPlayback(completed: boolean, stoppedReason: 'completed' | 'timer' | 'manual') {
  if (!activeAudio.value) return
  const playedSeconds = playingStartedAt.value
    ? Math.max(1, Math.round((Date.now() - playingStartedAt.value) / 1000))
    : Math.max(1, Math.round(playerRef.value?.currentTime || 0))
  playingStartedAt.value = null
  await lessonsStore.recordPlayback(activeAudio.value, {
    played_seconds: playedSeconds,
    loop_count: Math.max(1, completedLoops.value || loopCount.value),
    completed,
    stopped_reason: stoppedReason,
  })
}
</script>

<template>
  <main class="online-lessons-page">
    <section class="lesson-hero">
      <div>
        <p class="eyebrow">{{ t('onlineLessons.eyebrow') }}</p>
        <h1>{{ t('onlineLessons.title') }}</h1>
        <p>{{ t('onlineLessons.subtitle') }}</p>
      </div>
      <MediaUpload
        accept="audio/*"
        :label="t('onlineLessons.action.upload')"
        :hint="t('onlineLessons.uploadHint')"
        :max-bytes="100 * 1024 * 1024"
        :disabled="lessonsStore.loading"
        @select="handleUpload"
        @error="onUploadError"
      />
    </section>

    <section class="stats-row">
      <article>
        <BookOpen :size="20" />
        <strong>{{ lessonsStore.stats.totalAudio }}</strong>
        <span>{{ t('onlineLessons.stats.audio') }}</span>
      </article>
      <article>
        <Play :size="20" />
        <strong>{{ lessonsStore.stats.totalSessions }}</strong>
        <span>{{ t('onlineLessons.stats.sessions') }}</span>
      </article>
      <article>
        <Clock3 :size="20" />
        <strong>{{ totalMinutes }}</strong>
        <span>{{ t('onlineLessons.stats.minutes') }}</span>
      </article>
      <article>
        <RotateCcw :size="20" />
        <strong>{{ lessonsStore.stats.activeDays }}</strong>
        <span>{{ t('onlineLessons.stats.days') }}</span>
      </article>
    </section>

    <p v-if="lessonsStore.error" class="error-text">{{ lessonsStore.error }}</p>

    <section class="tag-tools">
      <div><strong>网课标签</strong><TagSelector v-model="selectedTagIds" :tags="userTags.tags.value" /></div>
      <button type="button" class="icon-action" title="管理网课标签" @click="managerVisible = true"><Settings :size="18" /></button>
    </section>

    <section v-if="activeAudio" class="player-card">
      <div class="player-title">
        <Headphones :size="22" />
        <div>
          <strong>{{ activeAudio.name }}</strong>
          <span>{{ formatSize(activeAudio.size_bytes) }} · {{ formatSeconds(activeAudio.duration_seconds) }}</span>
        </div>
      </div>
      <audio ref="playerRef" :src="activeSrc" controls @ended="handleEnded" />
      <TagChips :tags="selectedTagIds.map(userTags.resolve)" />
      <div class="player-controls">
        <label>
          循环次数
          <input v-model.number="loopCount" type="number" min="1" max="99">
        </label>
        <label>
          定时关闭（分钟）
          <input v-model.number="timerMinutes" type="number" min="0" max="240">
        </label>
        <button type="button" class="primary-action" @click="startPlayback">
          <Play :size="18" />
          开始播放
        </button>
        <button type="button" class="primary-action" @click="saveAudioTags">保存标签</button>
      </div>
      <div class="schedule-row">
        <label>定时开始<input v-model="scheduledAt" type="datetime-local"></label>
        <button type="button" class="primary-action" @click="saveSchedule">保存本地计划</button>
        <button v-if="scheduledAt" type="button" class="icon-action" @click="clearSchedule">取消计划</button>
      </div>
      <small>浏览器需保持页面打开，并可能要求用户先授权音频播放。</small>
    </section>

    <section class="content-grid">
      <div class="panel">
        <div class="panel-head">
          <h2>{{ t('onlineLessons.library') }}</h2>
          <span>{{ lessonsStore.currentAudio.length }} 个音频</span>
        </div>
        <div v-if="lessonsStore.currentAudio.length" class="audio-list">
          <article
            v-for="item in lessonsStore.currentAudio"
            :key="item.id"
            class="audio-card"
            :class="{ active: activeAudio?.id === item.id }"
            @click="selectAudio(item)"
          >
            <div class="audio-icon"><Headphones :size="22" /></div>
            <div>
              <strong>{{ item.name }}</strong>
              <span>{{ formatSize(item.size_bytes) }} · {{ item.mime_type || 'audio' }}</span>
              <TagChips :tags="(Array.isArray(item.tags) ? item.tags : []).map(userTags.resolve)" />
            </div>
            <button type="button" class="icon-action" @click.stop="lessonsStore.deleteAudio(item.id)">
              <Trash2 :size="17" />
            </button>
          </article>
        </div>
        <div v-else class="empty-state">
          <Headphones :size="36" />
          <strong>{{ t('onlineLessons.empty.title') }}</strong>
          <span>{{ t('onlineLessons.empty.desc') }}</span>
        </div>
      </div>

      <div class="panel">
        <div class="panel-head">
          <h2>{{ t('onlineLessons.recent') }}</h2>
          <span>{{ lessonsStore.currentEvents.length }} 条记录</span>
        </div>
        <div v-if="lessonsStore.currentEvents.length" class="event-list">
          <article v-for="event in lessonsStore.currentEvents.slice(0, 8)" :key="event.id">
            <strong>{{ event.description }}</strong>
            <span>{{ new Date(event.date).toLocaleString('zh-CN') }}</span>
          </article>
        </div>
        <div v-else class="empty-state compact">
          <Clock3 :size="30" />
          <span>{{ t('onlineLessons.empty.noSessions') }}</span>
        </div>
      </div>
    </section>
    <TagManager :visible="managerVisible" scope="online_lesson" :tags="userTags.allTags.value" title="管理网课标签" @update:visible="managerVisible = $event" @create="userTags.create" @update="userTags.update" @remove="userTags.remove" @reorder="userTags.store.reorder('online_lesson', $event)" />
  </main>
</template>

<style scoped>
.online-lessons-page {
  display: grid;
  gap: 18px;
  padding-bottom: 96px;
}

.lesson-hero,
.player-card,
.panel,
.stats-row article {
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius);
  background: var(--color-bg-elevated);
  box-shadow: var(--sketch-shadow);
}

.lesson-hero {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(220px, 320px);
  gap: 16px;
  align-items: center;
  padding: 22px;
}

.eyebrow {
  margin: 0 0 4px;
  color: var(--color-primary);
  font-weight: 900;
}

.lesson-hero h1,
.panel h2 {
  margin: 0;
  color: var(--color-text);
}

.lesson-hero p {
  color: var(--color-text-secondary);
}

.stats-row {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 12px;
}

.stats-row article {
  display: grid;
  gap: 4px;
  padding: 14px;
  color: var(--color-text-secondary);
}

.stats-row strong {
  color: var(--color-text);
  font-size: 28px;
}

.player-card,
.panel {
  padding: 18px;
}
.tag-tools{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:14px;border:2px solid var(--color-border);border-radius:8px;background:var(--color-bg-elevated)}.tag-tools>div{display:grid;gap:8px}

.player-title,
.audio-card {
  display: flex;
  align-items: center;
  gap: 12px;
}

.player-title strong,
.audio-card strong,
.event-list strong {
  display: block;
  color: var(--color-text);
}

.player-title span,
.audio-card span,
.event-list span {
  color: var(--color-text-secondary);
  font-size: 13px;
}

audio {
  width: 100%;
  margin: 14px 0;
}

.player-controls {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr)) auto;
  gap: 12px;
  align-items: end;
}

.player-controls label {
  display: grid;
  gap: 6px;
  color: var(--color-text-secondary);
  font-weight: 800;
}

.player-controls input {
  min-height: 42px;
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg);
  color: var(--color-text);
  padding: 0 10px;
  font-weight: 900;
}
.schedule-row{display:flex;align-items:end;gap:10px;flex-wrap:wrap}.schedule-row label{display:grid;gap:6px}.schedule-row input{min-height:40px;padding:6px 10px;border:1px solid var(--color-border);border-radius:6px;background:var(--color-bg);color:var(--color-text)}

.primary-action,
.icon-action {
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  cursor: pointer;
  transition: transform var(--duration-fast), box-shadow var(--duration-fast), border-color var(--duration-fast);
}

.primary-action {
  min-height: 42px;
  padding: 0 16px;
  background: var(--color-primary);
  color: var(--color-bg-elevated);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  font-weight: 900;
}

.primary-action:hover,
.audio-card:hover,
.icon-action:hover {
  transform: translateY(-2px);
  border-color: var(--color-primary);
  box-shadow: var(--sketch-shadow-lg);
}

.content-grid {
  display: grid;
  grid-template-columns: minmax(0, 1.2fr) minmax(280px, 0.8fr);
  gap: 16px;
}

.panel-head {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 12px;
  margin-bottom: 14px;
  color: var(--color-text-secondary);
}

.audio-list,
.event-list {
  display: grid;
  gap: 10px;
}

.audio-card,
.event-list article {
  border: 2px solid var(--color-border);
  border-radius: var(--sketch-radius-sm);
  background: var(--color-bg);
  padding: 12px;
}

.audio-card {
  cursor: pointer;
}

.audio-card.active {
  border-color: var(--color-primary);
  background: var(--color-primary-bg);
}

.audio-icon {
  width: 42px;
  height: 42px;
  display: grid;
  place-items: center;
  border-radius: 50%;
  background: var(--color-primary-bg);
  color: var(--color-primary);
}

.icon-action {
  margin-left: auto;
  width: 34px;
  height: 34px;
  display: grid;
  place-items: center;
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
}

.empty-state {
  min-height: 220px;
  display: grid;
  place-items: center;
  align-content: center;
  gap: 8px;
  color: var(--color-text-secondary);
  text-align: center;
}

.empty-state.compact {
  min-height: 120px;
}

.error-text {
  margin: 0;
  color: var(--color-error);
  font-weight: 800;
}

@media (max-width: 768px) {
  .lesson-hero,
  .content-grid,
  .player-controls {
    grid-template-columns: 1fr;
  }

  .stats-row {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}
</style>
