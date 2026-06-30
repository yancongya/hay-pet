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
    const posterStyle = getComputedStyle(posterRef.value.posterRef)
    const rootStyle = getComputedStyle(document.documentElement)
    const backgroundColor = posterStyle.backgroundColor || rootStyle.getPropertyValue('--color-bg').trim()
    const dataUrl = await exportToPng(posterRef.value.posterRef, {
      pixelRatio: 2,
      backgroundColor,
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
    <Transition name="fade">
      <div v-if="visible" class="share-overlay" @click.self="handleClose">
        <div class="share-dialog" role="dialog" aria-modal="true" aria-label="分享年度报告">
          <button class="close-btn" type="button" title="关闭" @click="handleClose">
            <X :size="20" />
          </button>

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
    </Transition>
  </Teleport>
</template>

<style scoped>
.share-overlay {
  position: fixed;
  inset: 0;
  z-index: 2000;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 1.25rem;
  background: rgba(45, 52, 54, 0.56);
  backdrop-filter: blur(10px);
}

.share-dialog {
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 1rem;
  max-height: 92vh;
  overflow-y: auto;
  padding: 0.25rem;
}

.poster-preview {
  flex-shrink: 0;
}

.share-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 0.75rem;
  width: 100%;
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
  border: 2px solid var(--color-border);
  box-shadow: var(--sketch-shadow);
  font-size: 0.9rem;
  font-weight: 800;
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
}

.action-btn.primary {
  color: var(--color-bg-elevated);
  border-color: var(--color-primary-hover);
  background: linear-gradient(135deg, var(--color-primary), var(--color-primary-hover));
}

.action-btn.secondary {
  color: var(--color-text);
  background: var(--color-bg-elevated);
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
  top: 0.25rem;
  right: 0.25rem;
  z-index: 2;
  width: 40px;
  height: 40px;
  display: grid;
  place-items: center;
  border-radius: var(--radius-full);
  border: 2px solid var(--color-border);
  background: var(--color-bg-elevated);
  color: var(--color-text-secondary);
  box-shadow: var(--sketch-shadow);
  cursor: pointer;
  transition: all var(--duration-fast) var(--ease-out);
}

.close-btn:hover {
  color: var(--color-primary);
  border-color: var(--color-primary);
}

.fade-enter-active,
.fade-leave-active {
  transition: opacity var(--duration-normal) var(--ease-out);
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}

@media (max-width: 480px) {
  .share-overlay {
    padding: 0.75rem;
  }

  .share-actions {
    flex-direction: column;
  }

  .action-btn {
    width: 100%;
  }
}
</style>
