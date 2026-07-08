<script setup lang="ts">
import { ref } from 'vue'
import { Check, Download, Link, Share2, X } from 'lucide-vue-next'
import { copyToClipboard, downloadImage, exportToPng, shareContent } from '@/utils/share'
import SharePoster from './SharePoster.vue'

interface Props {
  visible: boolean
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

const emit = defineEmits<{
  'update:visible': [value: boolean]
}>()

const posterRef = ref<InstanceType<typeof SharePoster>>()
const downloading = ref(false)
const copied = ref(false)

async function handleDownload() {
  if (!posterRef.value?.posterRef) return

  downloading.value = true
  try {
    const dataUrl = await exportToPng(posterRef.value.posterRef, {
      pixelRatio: 2,
      backgroundColor: '#f7f4ef',
      fileName: `haypet-${props.year}-${props.petName}.png`,
    })
    downloadImage(dataUrl, `haypet-${props.year}-${props.petName}.png`)
  } catch (error) {
    console.error('Failed to download poster:', error)
  } finally {
    downloading.value = false
  }
}

async function handleCopyLink() {
  const success = await copyToClipboard(props.shareLink)
  if (!success) return
  copied.value = true
  window.setTimeout(() => {
    copied.value = false
  }, 2000)
}

async function handleShare() {
  const success = await shareContent({
    title: `${props.petName} 的 ${props.year} 年度成长卡`,
    text: `看看 ${props.petName} 这一年的成长小故事`,
    url: props.shareLink,
  })

  if (!success) {
    await handleDownload()
  }
}

function handleClose() {
  emit('update:visible', false)
}
</script>

<template>
  <Teleport to="body">
    <div v-if="visible" class="share-overlay" @click.self="handleClose">
      <div class="share-dialog" role="dialog" aria-modal="true" aria-label="分享年度报告">
        <button class="close-btn" type="button" title="关闭" @click="handleClose">
          <X :size="20" />
        </button>

        <div class="printer" aria-hidden="true">
          <div class="printer-body">
            <span class="printer-light" />
          </div>
          <div class="printer-slot" />
        </div>

        <div class="paper-wrap">
          <div class="paper-window">
            <div class="poster-preview">
              <SharePoster
                ref="posterRef"
                :year="year"
                :pet-name="petName"
                :pet-avatar="petAvatar"
                :pet-type="petType"
                :pet-species="petSpecies"
                :pet-color="petColor"
                :stats="stats"
                :achievements="achievements"
                :share-link="shareLink"
              />
            </div>
          </div>
        </div>

        <div class="share-actions">
          <button class="action-btn primary" type="button" :disabled="downloading" @click="handleDownload">
            <Download :size="18" />
            <span>{{ downloading ? '生成中...' : '下载图片' }}</span>
          </button>
          <button class="action-btn secondary" type="button" @click="handleCopyLink">
            <Check v-if="copied" :size="18" />
            <Link v-else :size="18" />
            <span>{{ copied ? '已复制' : '复制链接' }}</span>
          </button>
          <button class="action-btn secondary" type="button" @click="handleShare">
            <Share2 :size="18" />
            <span>系统分享</span>
          </button>
        </div>
      </div>
    </div>
  </Teleport>
</template>

<style scoped>
.share-overlay {
  position: fixed;
  inset: 0;
  z-index: 10000;
  display: flex;
  align-items: flex-start;
  justify-content: center;
  padding: 0 0.75rem 1rem;
  overflow-y: auto;
  background: rgba(18, 18, 18, 0.68);
  backdrop-filter: blur(10px);
}

.share-dialog {
  position: relative;
  z-index: 10001;
  isolation: isolate;
  width: min(418px, 100%);
  display: grid;
  justify-items: center;
  align-items: center;
  gap: 0;
  padding: 0 0 1rem;
}

.poster-preview {
  position: relative;
  z-index: 1;
  flex-shrink: 0;
  background: #f7f4ef;
  border-radius: 18px 12px 22px 15px;
  animation: paperFeed 3.05s 0.72s cubic-bezier(0.72, 0, 0.28, 1) both;
}

.printer {
  position: relative;
  z-index: 7;
  width: min(404px, calc(100vw - 0.5rem));
  height: 86px;
  margin-top: -42px;
  margin-bottom: -43px;
  filter: drop-shadow(0 12px 16px rgba(0, 0, 0, 0.22));
  animation: printerEnter 0.78s cubic-bezier(0.18, 0.82, 0.22, 1) both;
}

.printer-body {
  position: absolute;
  inset: 0;
  border-radius: 20px 20px 13px 13px;
  border: 2px solid rgba(20, 20, 20, 0.22);
  background: linear-gradient(#ffffff, #d8d8d8);
}

.printer-light {
  position: absolute;
  right: 24px;
  bottom: 15px;
  width: 12px;
  height: 12px;
  border-radius: 50%;
  background: #8ed7ad;
  box-shadow:
    0 0 0 3px rgba(142, 215, 173, 0.2),
    0 0 18px rgba(142, 215, 173, 0.78);
  animation: printerStatusPulse 1.15s ease-in-out infinite;
}

.printer-slot {
  position: absolute;
  left: 46px;
  right: 58px;
  bottom: 18px;
  height: 13px;
  border-radius: 999px;
  background: #101010;
  box-shadow: inset 0 2px 6px rgba(255, 255, 255, 0.2);
}

.paper-wrap {
  width: 100%;
  display: grid;
  justify-items: center;
}

.paper-window {
  width: min(380px, calc(100vw - 1rem));
  max-height: 0;
  overflow: hidden;
  display: grid;
  justify-items: center;
  padding-top: 43px;
  animation:
    annualPaperWindowPrint 3.05s 0.72s cubic-bezier(0.72, 0, 0.28, 1) both,
    paperMicroJitter 0.28s 0.9s ease-in-out 9;
}

.share-actions {
  width: 100%;
  display: grid;
  gap: 10px;
  margin-top: 14px;
  animation: actionsReveal 0.36s 3.62s ease-out both;
}

.action-btn,
.close-btn {
  min-height: auto;
  font-family: var(--font-handwrite, sans-serif);
}

.action-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 0.5rem;
  min-height: 40px;
  padding: 0.7rem 1rem;
  border-radius: var(--sketch-radius-sm);
  border: 2px solid #1a1a1a;
  box-shadow: 4px 5px 0 rgba(0, 0, 0, 0.16);
  font-size: 0.9rem;
  font-weight: 800;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
}

.action-btn.primary {
  color: #f7f4ef;
  border-color: #1a1a1a;
  background: #1a1a1a;
}

.action-btn.secondary {
  color: #1a1a1a;
  background: #f7f4ef;
}

.action-btn:hover:not(:disabled) {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow-lg);
}

.action-btn:active:not(:disabled) {
  transform: scale(0.97);
}

.action-btn:disabled {
  cursor: not-allowed;
  opacity: 0.55;
}

.close-btn {
  position: absolute;
  top: 46px;
  right: 0.25rem;
  z-index: 10;
  width: 40px;
  height: 40px;
  display: grid;
  place-items: center;
  border-radius: var(--radius-full);
  border: 2px solid #1a1a1a;
  background: #f7f4ef;
  color: #1a1a1a;
  box-shadow: 4px 5px 0 rgba(0, 0, 0, 0.16);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
}

.close-btn:hover {
  color: #1a1a1a;
  border-color: #1a1a1a;
  transform: rotate(4deg);
}

@media (max-width: 480px) {
  .share-overlay {
    padding: 0 0.75rem 1rem;
  }

  .share-actions {
    display: grid;
  }

  .action-btn {
    width: 100%;
  }
}

@keyframes printerEnter {
  from {
    opacity: 0;
    transform: translateY(-78px) scale(0.98);
  }
  72% {
    opacity: 1;
    transform: translateY(3px) scale(1);
  }
  to {
    opacity: 1;
    transform: translateY(0) scale(1);
  }
}

@keyframes printerStatusPulse {
  0%,
  100% {
    opacity: 0.52;
    transform: scale(0.82);
  }
  45% {
    opacity: 1;
    transform: scale(1);
  }
}

@keyframes annualPaperWindowPrint {
  0% {
    max-height: 0;
  }
  100% {
    max-height: 760px;
  }
}

@keyframes paperFeed {
  0% {
    opacity: 0.86;
    filter: brightness(1.18) contrast(0.88);
    transform: translateY(-72px);
  }
  18% {
    opacity: 0.92;
    filter: brightness(1.12) contrast(0.92);
    transform: translateY(-60px);
  }
  76% {
    filter: brightness(1.04) contrast(0.98);
    transform: translateY(-6px);
  }
  100% {
    opacity: 1;
    filter: brightness(1) contrast(1);
    transform: translateY(0);
  }
}

@keyframes paperMicroJitter {
  0%,
  100% {
    transform: translateX(0);
  }
  50% {
    transform: translateX(0.45px);
  }
}

@keyframes actionsReveal {
  from {
    opacity: 0;
    transform: translateY(-10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}
</style>
