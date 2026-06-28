<script setup lang="ts">
import { ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { Download, Link, X, Check } from 'lucide-vue-next'
import { exportToPng, downloadImage, copyToClipboard, shareContent } from '@/utils/share'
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

const { t } = useI18n()
const posterRef = ref<InstanceType<typeof SharePoster>>()
const downloading = ref(false)
const copied = ref(false)

async function handleDownload() {
  if (!posterRef.value?.posterRef) return

  downloading.value = true
  try {
    const dataUrl = await exportToPng(posterRef.value.posterRef, {
      pixelRatio: 2,
      backgroundColor: '#1a1510',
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
  if (success) {
    copied.value = true
    setTimeout(() => {
      copied.value = false
    }, 2000)
  }
}

async function handleShare() {
  const success = await shareContent({
    title: `${props.petName} ${props.year} 年度报告`,
    text: `查看 ${props.petName} 的年度报告`,
    url: props.shareLink,
  })

  if (!success) {
    // 如果不支持 Web Share API，则下载图片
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
        <div class="share-dialog">
          <!-- 海报预览 -->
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

          <!-- 操作按钮 -->
          <div class="share-actions">
            <button class="action-btn primary" @click="handleDownload" :disabled="downloading">
              <Download :size="18" />
              <span>{{ downloading ? t('share.generating') : t('share.download') }}</span>
            </button>
            <button class="action-btn secondary" @click="handleCopyLink">
              <Check v-if="copied" :size="18" />
              <Link v-else :size="18" />
              <span>{{ copied ? t('share.copied') : t('share.copyLink') }}</span>
            </button>
            <button class="action-btn secondary" @click="handleShare">
              <span>{{ t('share.share') }}</span>
            </button>
          </div>

          <!-- 关闭按钮 -->
          <button class="close-btn" @click="handleClose">
            <X :size="20" />
          </button>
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
  background: rgba(0, 0, 0, 0.8);
  backdrop-filter: blur(8px);
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
}

.share-dialog {
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 24px;
  max-height: 90vh;
  overflow-y: auto;
}

.poster-preview {
  flex-shrink: 0;
}

.share-actions {
  display: flex;
  gap: 12px;
  flex-wrap: wrap;
  justify-content: center;
}

.action-btn {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 12px 24px;
  border-radius: 12px;
  border: none;
  font-size: 0.875rem;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s;
}

.action-btn.primary {
  background: linear-gradient(135deg, #ff8c42, #ffa366);
  color: white;
}

.action-btn.primary:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(255, 140, 66, 0.4);
}

.action-btn.primary:disabled {
  opacity: 0.5;
  cursor: not-allowed;
  transform: none;
}

.action-btn.secondary {
  background: rgba(255, 255, 255, 0.1);
  color: white;
  border: 1px solid rgba(255, 255, 255, 0.2);
}

.action-btn.secondary:hover {
  background: rgba(255, 255, 255, 0.2);
}

.close-btn {
  position: absolute;
  top: -40px;
  right: 0;
  width: 36px;
  height: 36px;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.1);
  border: none;
  color: rgba(255, 255, 255, 0.6);
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.2s;
}

.close-btn:hover {
  background: rgba(255, 255, 255, 0.2);
  color: white;
}

.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.3s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}

@media (max-width: 480px) {
  .share-overlay {
    padding: 12px;
  }

  .share-actions {
    flex-direction: column;
    width: 100%;
  }

  .action-btn {
    width: 100%;
    justify-content: center;
  }
}
</style>
