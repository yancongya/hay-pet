<script setup lang="ts">
import { computed, ref } from 'vue'
import { PawPrint } from 'lucide-vue-next'
import QRCode from './QRCode.vue'

interface Props {
  year: number
  petName: string
  petAvatar?: string
  petType?: string
  petSpecies?: string
  petColor?: string
  stats: {
    label: string
    value: string
    icon?: string
  }[]
  achievements?: string[]
  shareLink?: string
}

const props = withDefaults(defineProps<Props>(), {
  petAvatar: '',
  petType: 'parrot',
  petSpecies: '',
  petColor: '',
  achievements: () => [],
  shareLink: 'https://github.com/haypet/haypet-2.0',
})

const posterRef = ref<HTMLElement>()
const avatarFailed = ref(false)

const title = computed(() => props.achievements[0] || '年度陪伴家')
const avatarSrc = computed(() => {
  if (avatarFailed.value || !props.petAvatar) return ''
  return props.petAvatar
})
const primaryStats = computed(() => props.stats.slice(0, 4))

defineExpose({
  posterRef,
})
</script>

<template>
  <div ref="posterRef" class="share-poster">
    <div class="poster-grid" />
    <img class="poster-doodle doodle-sprout" src="/report-doodles/sprout.svg" alt="" aria-hidden="true" />
    <img class="poster-doodle doodle-feather" src="/report-doodles/feather.svg" alt="" aria-hidden="true" />
    <img class="poster-doodle doodle-sparkle" src="/report-doodles/sparkle.svg" alt="" aria-hidden="true" />
    <div class="poster-washi washi-a" />
    <div class="poster-washi washi-b" />

    <div class="poster-header">
      <span>Hay!Pet</span>
      <strong>{{ year }} 涂鸦小传</strong>
    </div>

    <div class="pet-hero">
      <div class="poster-stamp">{{ year }}<br />年鉴</div>
      <div class="pet-avatar-frame">
        <div class="pet-avatar">
          <img v-if="avatarSrc" :src="avatarSrc" :alt="petName" @error="avatarFailed = true" />
          <PawPrint v-else :size="42" />
        </div>
        <span class="avatar-caption">{{ petName }}</span>
      </div>
      <div class="title-block">
        <span>年度称号</span>
        <h1>{{ title }}</h1>
        <p>这一年，每个普通日子都留下了自己的笔迹。</p>
      </div>
    </div>

    <div class="stats-board">
      <div v-for="(stat, index) in primaryStats" :key="stat.label" class="stat-card" :class="`stat-${index + 1}`">
        <strong>{{ stat.value }}</strong>
        <span>{{ stat.label }}</span>
      </div>
    </div>

    <div class="poster-note">
      <span>手账摘录</span>
      <strong>谢谢你把这些瞬间认真保存下来。</strong>
    </div>

    <div class="poster-footer">
      <div>
        <span>宠物成长记录</span>
        <strong>Hay!Pet 年度小传</strong>
      </div>
      <QRCode :text="shareLink" :size="64" />
    </div>
  </div>
</template>

<style scoped>
.share-poster {
  --poster-ink: #161616;
  --poster-ink-soft: #585858;
  --poster-paper: #f7f4ef;
  --poster-panel: rgba(255, 255, 255, 0.64);
  --poster-line: rgba(22, 22, 22, 0.24);
  --poster-grid-line: rgba(22, 22, 22, 0.06);
  --doodle-yellow: #f5d56a;
  --doodle-blue: #8fc7f2;
  --doodle-mint: #8ed7ad;
  --doodle-rose: #ee9ab0;

  position: relative;
  isolation: isolate;
  width: 360px;
  aspect-ratio: 9 / 16;
  overflow: hidden;
  border-radius: 18px 12px 22px 15px;
  border: 3px solid var(--poster-ink);
  background-color: var(--poster-paper);
  background-image:
    linear-gradient(90deg, rgba(22, 22, 22, 0.025) 0 1px, transparent 1px),
    linear-gradient(0deg, rgba(22, 22, 22, 0.025) 0 1px, transparent 1px);
  background-size: 18px 18px, 18px 18px;
  color: var(--poster-ink);
  font-family: var(--font-handwrite, var(--font-family, sans-serif));
  box-shadow: 10px 12px 0 rgba(0, 0, 0, 0.18);
}

:global(.dark) .share-poster {
  --poster-ink: #171717;
  --poster-ink-soft: #5f5f5f;
  --poster-paper: #f3f0ea;
}

.poster-grid {
  position: absolute;
  inset: 0;
  z-index: -1;
  opacity: 0.28;
  background-image:
    linear-gradient(var(--poster-grid-line) 1px, transparent 1px),
    linear-gradient(90deg, var(--poster-grid-line) 1px, transparent 1px);
  background-size: 22px 22px;
}

.poster-grid::after {
  content: "";
  position: absolute;
  inset: 14px;
  border: 2px dashed rgba(22, 22, 22, 0.16);
  border-radius: 14px 9px 18px 12px;
}

.poster-doodle {
  position: absolute;
  z-index: 0;
  width: 74px;
  opacity: 0.66;
  filter: saturate(0.75) contrast(1.08);
  pointer-events: none;
}

.doodle-sprout {
  left: 18px;
  top: 230px;
  transform: rotate(-12deg);
}

.doodle-feather {
  right: 19px;
  bottom: 112px;
  transform: rotate(12deg);
}

.doodle-sparkle {
  left: 28px;
  bottom: 82px;
  width: 62px;
  transform: rotate(-8deg);
}

.poster-washi {
  position: absolute;
  z-index: 1;
  height: 20px;
  border: 2px solid rgba(22, 22, 22, 0.28);
  border-radius: 999px;
  opacity: 0.78;
  pointer-events: none;
}

.washi-a {
  left: 34px;
  top: 66px;
  width: 132px;
  background: color-mix(in srgb, var(--doodle-yellow) 58%, transparent);
  transform: rotate(-4deg);
}

.washi-b {
  right: 36px;
  top: 178px;
  width: 98px;
  background: color-mix(in srgb, var(--doodle-rose) 48%, transparent);
  transform: rotate(9deg);
}

.poster-stamp {
  position: absolute;
  left: 23px;
  top: 35px;
  z-index: 3;
  display: grid;
  place-items: center;
  width: 58px;
  height: 58px;
  border: 3px solid var(--poster-ink);
  border-radius: 50%;
  color: var(--poster-ink);
  background: color-mix(in srgb, var(--doodle-blue) 28%, var(--poster-paper));
  font-size: 0.55rem;
  font-weight: 900;
  line-height: 1.1;
  text-align: center;
  transform: rotate(-11deg);
}

.poster-header,
.pet-hero,
.stats-board,
.poster-note,
.poster-footer {
  position: relative;
  z-index: 2;
}

.poster-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 24px 24px 0 92px;
  font-size: 0.72rem;
  color: var(--poster-ink-soft);
}

.poster-header strong {
  color: var(--poster-ink);
  text-decoration: underline;
  text-decoration-thickness: 2px;
  text-underline-offset: 5px;
}

.pet-hero {
  display: grid;
  grid-template-columns: 118px 1fr;
  align-items: end;
  gap: 16px;
  padding: 38px 24px 14px;
  text-align: left;
}

.pet-avatar-frame {
  position: relative;
  display: grid;
  justify-items: center;
  gap: 8px;
  transform: rotate(-4deg);
}

.pet-avatar {
  width: 108px;
  aspect-ratio: 1;
  display: grid;
  place-items: center;
  overflow: hidden;
  border-radius: 16px 12px 18px 14px;
  border: 4px solid var(--poster-ink);
  background: #fff;
  color: var(--poster-ink);
  box-shadow: 7px 8px 0 rgba(0, 0, 0, 0.12);
}

.pet-avatar img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.avatar-caption {
  display: inline-flex;
  padding: 0.24rem 0.55rem;
  border: 2px solid var(--poster-ink);
  border-radius: 999px;
  background: color-mix(in srgb, var(--doodle-mint) 38%, var(--poster-paper));
  color: var(--poster-ink);
  font-size: 0.78rem;
  font-weight: 900;
}

.title-block span {
  display: inline-flex;
  padding: 0.16rem 0.5rem;
  border-radius: 999px;
  background: color-mix(in srgb, var(--doodle-yellow) 48%, transparent);
  color: var(--poster-ink);
  font-size: 0.7rem;
  font-weight: 900;
}

.title-block p {
  margin: 0.55rem 0 0;
  color: var(--poster-ink-soft);
  font-size: 0.78rem;
  font-weight: 800;
  line-height: 1.55;
}

.title-block h1 {
  margin: 0.48rem 0 0;
  color: var(--poster-ink);
  font-size: 2.08rem;
  line-height: 1.08;
  letter-spacing: 0;
}

.stats-board {
  position: relative;
  min-height: 218px;
  margin: 8px 22px 0;
}

.stat-card {
  position: absolute;
  min-height: 72px;
  display: flex;
  flex-direction: column;
  justify-content: center;
  padding: 12px 14px;
  border-radius: 14px 10px 18px 12px;
  border: 3px solid var(--poster-ink);
  background: var(--poster-panel);
  box-shadow: 4px 5px 0 rgba(0, 0, 0, 0.1);
}

.stat-1 {
  left: 0;
  top: 4px;
  width: 154px;
  background: color-mix(in srgb, var(--doodle-blue) 26%, white);
  transform: rotate(-2deg);
}

.stat-2 {
  right: 8px;
  top: 24px;
  width: 122px;
  background: color-mix(in srgb, var(--doodle-yellow) 34%, white);
  transform: rotate(3deg);
}

.stat-3 {
  left: 22px;
  top: 122px;
  width: 132px;
  background: color-mix(in srgb, var(--doodle-rose) 24%, white);
  transform: rotate(3deg);
}

.stat-4 {
  right: 20px;
  top: 132px;
  width: 124px;
  background: color-mix(in srgb, var(--doodle-mint) 28%, white);
  transform: rotate(-3deg);
}

.stat-card strong {
  color: var(--poster-ink);
  font-size: 1.55rem;
  line-height: 1;
}

.stat-card span {
  margin-top: 8px;
  color: var(--poster-ink-soft);
  font-size: 0.78rem;
  font-weight: 700;
}

.poster-note {
  margin: 0 22px;
  padding: 12px 14px;
  border-radius: 14px 10px 16px 12px;
  border: 3px solid var(--poster-ink);
  background:
    linear-gradient(transparent 0 84%, color-mix(in srgb, var(--doodle-yellow) 44%, transparent) 84% 100%),
    rgba(255, 255, 255, 0.72);
  color: var(--poster-ink);
  font-size: 0.86rem;
  line-height: 1.6;
  transform: rotate(-1deg);
}

.poster-note span {
  display: block;
  color: var(--poster-ink-soft);
  font-size: 0.68rem;
  font-weight: 900;
}

.poster-note strong {
  display: block;
  margin-top: 0.18rem;
  color: var(--poster-ink);
  font-size: 0.88rem;
}

.poster-footer {
  position: absolute;
  left: 22px;
  right: 22px;
  bottom: 18px;
  display: flex;
  align-items: flex-end;
  justify-content: space-between;
  gap: 16px;
}

.poster-footer div {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.poster-footer span {
  color: var(--poster-ink-soft);
  font-size: 0.72rem;
}

.poster-footer strong {
  color: var(--poster-ink);
  font-size: 0.78rem;
}

@media (max-width: 400px) {
  .share-poster {
    width: 100%;
  }
}
</style>
