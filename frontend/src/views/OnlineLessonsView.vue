<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { BookOpen, Clock3, Headphones, Play, RotateCcw, Settings, Trash2 } from 'lucide-vue-next'
import { useI18n } from 'vue-i18n'
import MediaUpload from '@/components/library/MediaUpload.vue'
import { useOnlineLessonsStore } from '@/stores/onlineLessons'
import type { MediaItem } from '@/api/media'
import TagSelector from '@/components/tags/TagSelector.vue'
import TagChips from '@/components/tags/TagChips.vue'
import TagManager from '@/components/tags/TagManager.vue'
import { useUserTags } from '@/composables/useUserTags'
import { useMediaPlayback } from '@/composables/useMediaSource'
import { captureMediaSession, ownedUploadPath } from '@/api/mediaAccess'
import { useAuthStore } from '@/stores/auth'
import { usePetStore } from '@/stores/pet'

const { t } = useI18n()
const lessonsStore = useOnlineLessonsStore()
const userTags = useUserTags('online_lesson')
const auth = useAuthStore()
const pets = usePetStore()

const activeAudio = ref<MediaItem | null>(null)
const loopCount = ref(1)
const timerMinutes = ref(10)
const playerRef = ref<HTMLAudioElement | null>(null)
const completedLoops = ref(0)
const starting = ref(false)
const selectedTagIds = ref<string[]>([])
const managerVisible = ref(false)
const scheduledAt = ref('')
let scheduleTimer: number | null = null
let stopTimer: number | null = null
let selectionVersion = 0
let disposed = false
interface PlaybackRun {
  audio: MediaItem
  current: () => boolean
  startedAt: number
  claimed: boolean
  looping: boolean
}
let playbackRun: PlaybackRun | null = null

const totalMinutes = computed(() => Math.round(lessonsStore.stats.totalSeconds / 60))
const playback = useMediaPlayback(() => activeAudio.value?.url, playerRef)
const { src: activeSrc, error: mediaError } = playback

function cancelPlayback() {
  selectionVersion++
  playbackRun = null
  starting.value = false
  playerRef.value?.pause()
  if (stopTimer !== null) window.clearTimeout(stopTimer)
  stopTimer = null
}

function captureSelection() {
  const current = captureMediaSession()
  const version = selectionVersion
  const id = activeAudio.value?.id
  return () => !disposed && current() && version === selectionVersion && activeAudio.value?.id === id
}

watch([() => auth.user?.id, () => auth.token, () => pets.activePetId], () => {
  cancelPlayback()
  activeAudio.value = null
  clearSchedule()
}, { flush: 'sync' })

onMounted(async () => {
  const current = captureSelection()
  await Promise.all([lessonsStore.fetchAll(), userTags.load()])
  if (!current()) return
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
onBeforeUnmount(() => {
  disposed = true
  cancelPlayback()
  if (scheduleTimer !== null) window.clearTimeout(scheduleTimer)
  if (stopTimer !== null) window.clearTimeout(stopTimer)
})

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
  const current = captureSelection()
  const item = await lessonsStore.uploadAudio(file, selectedTagIds.value)
  if (item && current()) selectAudio(item)
}

function selectAudio(item: MediaItem) {
  cancelPlayback()
  activeAudio.value = item
  completedLoops.value = 0
  selectedTagIds.value = Array.isArray(item.tags) ? [...item.tags] : []
}

async function saveAudioTags() {
  if (!activeAudio.value) return
  await lessonsStore.updateAudioTags(activeAudio.value.id, selectedTagIds.value)
}

async function startPlayback() {
  if (!activeAudio.value || starting.value) return
  const current = captureSelection()
  starting.value = true
  try {
    const player = await playback.ready()
    if (!current()) return
    await player.play()
    if (!current()) { player.pause(); return }
    beginPlaybackRun()
  } catch {
    if (current()) lessonsStore.error = '音频暂时无法播放，请重试'
  } finally {
    if (current()) starting.value = false
  }
}

function beginPlaybackRun() {
  if (!activeAudio.value || !activeSrc.value || mediaError.value || playback.restoring.value) return
  if (playbackRun && !playbackRun.claimed && playbackRun.current()) return
  const run: PlaybackRun = {
    audio: activeAudio.value, current: captureSelection(), startedAt: Date.now(), claimed: false, looping: false,
  }
  playbackRun = run
  completedLoops.value = 0
  if (stopTimer !== null) window.clearTimeout(stopTimer)
  if (timerMinutes.value > 0) {
    stopTimer = window.setTimeout(() => {
      if (!run.current() || run.claimed || !playerRef.value || playerRef.value.paused) return
      playerRef.value.pause()
      void commitPlayback(run, false, 'timer')
    }, timerMinutes.value * 60 * 1000)
  }
}

function handlePlay() {
  if (!starting.value) beginPlaybackRun()
}

function armSchedule() {
  if (scheduleTimer !== null) window.clearTimeout(scheduleTimer)
  scheduleTimer = null
  if (!scheduledAt.value || !activeAudio.value) return
  const delay = new Date(scheduledAt.value).getTime() - Date.now()
  if (delay <= 0) return
  const current = captureSelection()
  scheduleTimer = window.setTimeout(async () => {
    try {
      await nextTick()
      if (!current()) return
      await startPlayback()
      if (current()) clearSchedule()
    } catch {
      if (current()) lessonsStore.error = '浏览器阻止了自动播放，请点击开始播放'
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
  const run = playbackRun
  const player = playerRef.value
  if (!run || run.claimed || run.looping || !run.current() || !player?.ended ||
      !activeSrc.value || mediaError.value || playback.restoring.value) return
  completedLoops.value += 1
  if (completedLoops.value < loopCount.value) {
    run.looping = true
    player.currentTime = 0
    try {
      await player.play()
      if (!run.current() || playbackRun !== run || run.claimed) player.pause()
    } catch {
      if (run.current()) lessonsStore.error = '音频暂时无法播放，请重试'
    } finally { run.looping = false }
    return
  }
  await commitPlayback(run, true, 'completed')
}

async function commitPlayback(run: PlaybackRun, completed: boolean, stoppedReason: 'completed' | 'timer') {
  if (run.claimed || playbackRun !== run || !run.current()) return
  // Claim before awaiting: duplicate ended events and timer races must never
  // repeat an ambiguous business POST, even when persistence fails.
  run.claimed = true
  if (stopTimer !== null) window.clearTimeout(stopTimer)
  stopTimer = null
  try {
    await lessonsStore.recordPlayback(run.audio, {
      played_seconds: Math.max(1, Math.round((Date.now() - run.startedAt) / 1000)),
      loop_count: Math.max(1, completedLoops.value || loopCount.value),
      completed,
      stopped_reason: stoppedReason,
    })
  } catch {
    if (run.current()) lessonsStore.error = '播放记录保存失败，请刷新确认'
  }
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
      <audio ref="playerRef" :src="activeSrc || undefined" :crossorigin="ownedUploadPath(activeAudio?.url) ? 'anonymous' : undefined" controls referrerpolicy="no-referrer" @play="handlePlay" @error="playback.retry" @loadedmetadata="playback.loadedMetadata" @canplay="playback.loaded" @ended="handleEnded" />
      <p v-if="mediaError" class="error-text">音频暂时无法播放，请重试</p>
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
        <button type="button" class="primary-action" :disabled="starting" @click="startPlayback">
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
