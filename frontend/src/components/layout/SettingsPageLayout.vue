<script setup lang="ts">
import { useRouter } from 'vue-router'
import { useI18n } from 'vue-i18n'
import { ArrowLeft } from 'lucide-vue-next'

interface Props {
  title: string
  description?: string
  backPath?: string
  icon?: any
  badge?: string
}

const props = withDefaults(defineProps<Props>(), {
  description: '',
  backPath: '/settings',
  icon: null,
  badge: '',
})

const router = useRouter()
const { t } = useI18n()
</script>

<template>
  <div class="settings-page">
    <!-- 返回导航 -->
    <nav class="page-nav">
      <button class="back-btn" @click="router.push(backPath)">
        <ArrowLeft :size="18" />
        <span>{{ t('nav.settings') }}</span>
      </button>
    </nav>

    <!-- 页面标题区 -->
    <header class="page-header">
      <div v-if="icon" class="header-icon">
        <component :is="icon" :size="24" />
      </div>
      <div class="header-content">
        <div v-if="badge" class="header-badge">
          <component v-if="icon" :is="icon" :size="12" />
          <span>{{ badge }}</span>
        </div>
        <h1 class="page-title">{{ title }}</h1>
        <p v-if="description" class="page-desc">{{ description }}</p>
      </div>
      <div class="header-actions">
        <slot name="actions" />
      </div>
    </header>

    <!-- 内容区 -->
    <main class="page-content">
      <slot />
    </main>
  </div>
</template>

<style scoped>
.settings-page {
  display: flex;
  flex-direction: column;
  gap: 24px;
  padding: 20px;
  max-width: 960px;
  margin: 0 auto;
  min-height: 100vh;
}

/* 返回导航 */
.page-nav {
  display: flex;
  align-items: center;
  margin-bottom: -8px;
}

.back-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 6px 12px;
  border: none;
  background: transparent;
  cursor: pointer;
  color: var(--color-text-secondary);
  font-size: 14px;
  font-family: var(--font-handwrite);
  border-radius: var(--sketch-radius-sm);
  min-height: auto;
  transition: all var(--duration-fast);
}

.back-btn:hover {
  color: var(--color-primary);
  background: var(--color-primary-bg);
}

/* 页面标题区 */
.page-header {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
}

.header-icon {
  width: 48px;
  height: 48px;
  background: var(--color-primary-bg);
  border-radius: var(--sketch-radius-sm);
  display: flex;
  align-items: center;
  justify-content: center;
  color: var(--color-primary);
  flex-shrink: 0;
}

.header-content {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.header-badge {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  font-weight: 600;
  color: var(--color-primary);
  text-transform: uppercase;
  letter-spacing: 0.05em;
}

.page-title {
  font-size: 28px;
  font-weight: 800;
  color: var(--color-text);
  font-family: var(--font-handwrite);
  margin: 0;
  line-height: 1.2;
}

.page-desc {
  font-size: 14px;
  color: var(--color-text-secondary);
  margin: 0;
}

.header-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  flex-shrink: 0;
}

/* 内容区 */
.page-content {
  display: flex;
  flex-direction: column;
  gap: 20px;
}

@media (max-width: 768px) {
  .settings-page {
    padding: 16px;
    gap: 16px;
  }

  .page-title {
    font-size: 24px;
  }

  .header-icon {
    width: 40px;
    height: 40px;
  }

  .page-header {
    flex-wrap: wrap;
  }

  .header-actions {
    width: 100%;
  }
}
</style>
