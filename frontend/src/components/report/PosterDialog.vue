<script setup lang="ts">
import { ref } from 'vue'
import type { AnnualReportData } from '@/utils/report'

const props = defineProps<{
  data: AnnualReportData
  visible: boolean
}>()

const emit = defineEmits<{
  close: []
}>()

const isGenerating = ref(false)

const iconMap: Record<string, string> = {
  FileText: '📄',
  Flame: '🔥',
  Scale: '⚖️',
  Wallet: '💰',
  Calendar: '📅',
  Camera: '📷',
  Heart: '❤️',
  Award: '🏆',
}

async function handleDownload() {
  isGenerating.value = true

  try {
    const { toPng } = await import('html-to-image')
    const posterEl = document.getElementById('poster-content')

    if (posterEl) {
      const dataUrl = await toPng(posterEl, {
        pixelRatio: 2,
        backgroundColor: '#1a1a2e',
      })

      const link = document.createElement('a')
      link.download = `${props.data.petName}-${props.data.year}-年度报告.png`
      link.href = dataUrl
      link.click()
    }
  } catch (error) {
    console.error('Failed to generate poster:', error)
  } finally {
    isGenerating.value = false
  }
}

const topAchievements = props.data.achievements.filter(a => a.unlocked).slice(0, 6)
</script>

<template>
  <Teleport to="body">
    <div v-if="visible" class="poster-overlay" @click.self="emit('close')">
      <div class="poster-dialog">
        <div class="poster-header">
          <h3>年度报告海报</h3>
          <button class="close-btn" @click="emit('close')">✕</button>
        </div>

        <div id="poster-content" class="poster-content">
          <div class="poster-bg">
            <div class="poster-year">{{ data.year }}</div>
            <div class="poster-pet-name">{{ data.petName }}的年度报告</div>

            <div class="poster-stats">
              <div class="stat-item">
                <div class="stat-value">{{ data.totalRecords }}</div>
                <div class="stat-label">总记录</div>
              </div>
              <div class="stat-item">
                <div class="stat-value">{{ data.recordingDays }}</div>
                <div class="stat-label">记录天数</div>
              </div>
              <div class="stat-item">
                <div class="stat-value">{{ data.maxConsecutiveDays }}</div>
                <div class="stat-label">连续记录</div>
              </div>
            </div>

            <div class="poster-categories" v-if="data.topCategories.length > 0">
              <div class="category-title">Top 花费分类</div>
              <div class="category-item" v-for="cat in data.topCategories.slice(0, 3)" :key="cat.category">
                <span class="category-icon">{{ cat.icon }}</span>
                <span class="category-name">{{ cat.category }}</span>
                <span class="category-percent">{{ cat.percent.toFixed(0) }}%</span>
              </div>
            </div>

            <div class="poster-achievements" v-if="topAchievements.length > 0">
              <div class="achievements-title">解锁成就</div>
              <div class="achievements-list">
                <span v-for="a in topAchievements" :key="a.id" class="achievement-icon">
                  {{ iconMap[a.icon] || '🏅' }}
                </span>
              </div>
            </div>

            <div class="poster-footer">
              <div class="footer-text">Hay!Pet · 宠物成长记录</div>
            </div>
          </div>
        </div>

        <div class="poster-actions">
          <button class="download-btn" @click="handleDownload" :disabled="isGenerating">
            {{ isGenerating ? '生成中...' : '下载海报' }}
          </button>
        </div>
      </div>
    </div>
  </Teleport>
</template>

<style scoped>
.poster-overlay {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.7);
  display: flex;
  justify-content: center;
  align-items: center;
  z-index: 2000;
  backdrop-filter: blur(10px);
}

.poster-dialog {
  background: var(--color-bg-elevated);
  border-radius: 16px;
  width: 90%;
  max-width: 400px;
  max-height: 90vh;
  overflow: auto;
}

.poster-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 1rem 1.5rem;
  border-bottom: 1px solid var(--color-border);
}

.poster-header h3 {
  margin: 0;
  font-size: 1rem;
}

.close-btn {
  background: none;
  border: none;
  font-size: 1.25rem;
  cursor: pointer;
  color: var(--color-text-secondary);
  padding: 0.25rem;
}

.poster-content {
  padding: 1rem;
}

.poster-bg {
  background: linear-gradient(135deg, #1a1a2e 0%, #16213e 100%);
  border-radius: 12px;
  padding: 2rem;
  color: white;
  text-align: center;
}

.poster-year {
  font-size: 4rem;
  font-weight: 800;
  background: linear-gradient(to right, #ffd700, #ffec8b);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
  font-family: var(--font-handwrite, monospace);
  line-height: 1;
}

.poster-pet-name {
  font-size: 1.25rem;
  margin: 0.5rem 0 2rem;
  opacity: 0.9;
}

.poster-stats {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 1rem;
  margin-bottom: 2rem;
}

.stat-item {
  background: rgba(255, 255, 255, 0.1);
  border-radius: 8px;
  padding: 0.75rem;
}

.stat-value {
  font-size: 1.5rem;
  font-weight: 700;
}

.stat-label {
  font-size: 0.625rem;
  opacity: 0.7;
  margin-top: 0.25rem;
}

.poster-categories {
  margin-bottom: 1.5rem;
}

.category-title {
  font-size: 0.75rem;
  opacity: 0.7;
  margin-bottom: 0.5rem;
}

.category-item {
  display: flex;
  align-items: center;
  gap: 0.5rem;
  padding: 0.25rem 0;
  font-size: 0.75rem;
}

.category-icon {
  font-size: 1rem;
}

.category-name {
  flex: 1;
  text-align: left;
}

.category-percent {
  font-weight: 600;
}

.poster-achievements {
  margin-bottom: 1.5rem;
}

.achievements-title {
  font-size: 0.75rem;
  opacity: 0.7;
  margin-bottom: 0.5rem;
}

.achievements-list {
  display: flex;
  justify-content: center;
  gap: 0.5rem;
}

.achievement-icon {
  font-size: 1.5rem;
}

.poster-footer {
  padding-top: 1rem;
  border-top: 1px solid rgba(255, 255, 255, 0.1);
}

.footer-text {
  font-size: 0.625rem;
  opacity: 0.5;
}

.poster-actions {
  padding: 1rem 1.5rem;
  border-top: 1px solid var(--color-border);
}

.download-btn {
  width: 100%;
  padding: 0.75rem;
  background: var(--color-primary);
  color: white;
  border: none;
  border-radius: 8px;
  font-size: 0.875rem;
  font-weight: 600;
  cursor: pointer;
  transition: opacity 0.2s ease;
}

.download-btn:hover {
  opacity: 0.9;
}

.download-btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

@media (max-width: 768px) {
  .poster-dialog {
    width: 95%;
  }

  .poster-bg {
    padding: 1.5rem;
  }

  .poster-year {
    font-size: 3rem;
  }
}
</style>
