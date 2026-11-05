<script setup lang="ts">
import { ref, onMounted } from 'vue'
import MediaDisplay from '@/components/common/MediaDisplay.vue'
import type { AnnualReportData } from '@/utils/report'

defineProps<{
  data: AnnualReportData
}>()

const isVisible = ref(false)

onMounted(() => {
  setTimeout(() => {
    isVisible.value = true
  }, 100)
})
</script>

<template>
  <div class="page-welcome" :class="{ visible: isVisible }">
    <div class="bg-pattern" />

    <div class="content">
      <div class="eyebrow">Hay!Pet Year in Review</div>

      <div class="year-number">{{ data.year }}</div>

      <h1 class="title">
        <span class="pet-name">{{ data.petName }}</span>
        <span class="subtitle">的年度回顾</span>
      </h1>

      <div class="scroll-hint">向下滚动开始</div>
    </div>

    <div class="pet-avatar" v-if="data.petAvatar">
      <MediaDisplay :src="data.petAvatar" :alt="data.petName" />
    </div>
  </div>
</template>

<style scoped>
.page-welcome {
  position: relative;
  height: 100%;
  width: 100%;
  display: flex;
  align-items: center;
  overflow: hidden;
  background: #1a1510;
}

.bg-pattern {
  position: absolute;
  inset: 0;
  background:
    radial-gradient(ellipse at 20% 50%, rgba(255, 140, 66, 0.15) 0%, transparent 60%),
    radial-gradient(ellipse at 80% 20%, rgba(255, 140, 66, 0.08) 0%, transparent 50%);
}

.content {
  position: relative;
  z-index: 2;
  padding: 0 8vw;
  opacity: 0;
  transform: translateY(20px);
  transition: all 0.8s cubic-bezier(0.16, 1, 0.3, 1);
}

.page-welcome.visible .content {
  opacity: 1;
  transform: translateY(0);
}

.eyebrow {
  font-size: 0.65rem;
  letter-spacing: 0.35em;
  text-transform: uppercase;
  color: rgba(255, 255, 255, 0.35);
  margin-bottom: 2rem;
  font-family: var(--font-family, sans-serif);
}

.year-number {
  font-size: clamp(6rem, 20vw, 14rem);
  font-weight: 800;
  line-height: 0.9;
  letter-spacing: -0.03em;
  background: linear-gradient(135deg, #ff8c42 0%, #ffd700 50%, #ff8c42 100%);
  background-clip: text;
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  font-family: var(--font-handwrite, monospace);
  margin-bottom: 1.5rem;
}

.title {
  margin: 0;
}

.pet-name {
  display: block;
  font-size: clamp(2rem, 5vw, 3.5rem);
  font-weight: 700;
  color: white;
  font-family: var(--font-handwrite, sans-serif);
  line-height: 1.2;
}

.subtitle {
  display: block;
  font-size: clamp(1.25rem, 3vw, 2rem);
  font-weight: 400;
  color: rgba(255, 255, 255, 0.6);
  margin-top: 0.25rem;
}

.scroll-hint {
  margin-top: 4rem;
  font-size: 0.7rem;
  letter-spacing: 0.2em;
  text-transform: uppercase;
  color: rgba(255, 255, 255, 0.25);
  animation: pulse 2.5s ease-in-out infinite;
}

@keyframes pulse {
  0%, 100% { opacity: 0.25; }
  50% { opacity: 0.5; }
}

.pet-avatar {
  position: absolute;
  right: 8vw;
  bottom: 10vh;
  z-index: 2;
  opacity: 0;
  transform: translateX(20px);
  transition: all 1s cubic-bezier(0.16, 1, 0.3, 1) 0.3s;
}

.page-welcome.visible .pet-avatar {
  opacity: 1;
  transform: translateX(0);
}

.pet-avatar img {
  width: clamp(80px, 15vw, 160px);
  height: clamp(80px, 15vw, 160px);
  border-radius: 50%;
  object-fit: cover;
  border: 3px solid rgba(255, 140, 66, 0.3);
  box-shadow: 0 0 60px rgba(255, 140, 66, 0.2);
}

@media (max-width: 640px) {
  .content {
    padding: 0 6vw;
  }

  .pet-avatar {
    right: 6vw;
    bottom: 6vh;
  }

  .eyebrow {
    font-size: 0.55rem;
    margin-bottom: 1.5rem;
  }

  .scroll-hint {
    margin-top: 3rem;
  }
}
</style>
