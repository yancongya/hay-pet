<script setup lang="ts">
import { type Component } from 'vue'
import { useRouter } from 'vue-router'
import { ArrowUp, ArrowDown } from 'lucide-vue-next'

interface Props {
  icon?: Component
  label: string
  value: string | number
  change?: string
  changeUp?: boolean
  color?: string
  path?: string
  query?: Record<string, string>
}

const props = withDefaults(defineProps<Props>(), {
  color: '#ff8c42',
})

const emit = defineEmits<{
  click: []
}>()

const router = useRouter()

function handleClick() {
  if (props.path) {
    router.push({ path: props.path, query: props.query })
  }
  emit('click')
}
</script>

<template>
  <div class="stats-card al-icon-wrapper" :style="{ '--card-color': color }" @click="handleClick">
    <div class="stats-icon">
      <component v-if="icon" :is="icon" :size="22" :stroke-width="2" class="icon-component" />
    </div>
    <div class="stats-info">
      <span class="stats-value">{{ value }}</span>
      <span class="stats-label">{{ label }}</span>
    </div>
    <div v-if="change" class="stats-change" :class="{ up: changeUp, down: !changeUp }">
      <ArrowUp v-if="changeUp" :size="10" />
      <ArrowDown v-else :size="10" />
      {{ change }}
    </div>
    <div class="card-decoration">
      <component v-if="icon" :is="icon" :size="56" :stroke-width="1" />
    </div>
  </div>
</template>

<style scoped>
.stats-card {
  position: relative;
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 14px 12px;
  background: linear-gradient(135deg, var(--color-bg-elevated) 0%, var(--color-bg-warm) 100%);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border, #f0ebe3);
  overflow: hidden;
  transition: all var(--duration-normal, 0.3s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  cursor: pointer;
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
  min-width: 0;
}

.stats-card:hover {
  border-color: var(--card-color);
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow-lg, 2px 3px 0 rgba(255, 140, 66, 0.18));
}

.stats-card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
}

.stats-icon {
  width: 40px;
  height: 40px;
  border-radius: 10px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--card-color);
  flex-shrink: 0;
}

.icon-component {
  color: white;
}

.stats-info {
  flex: 1;
  display: flex;
  flex-direction: column;
  min-width: 0;
  gap: 1px;
}

.stats-value {
  font-size: 20px;
  font-weight: 800;
  color: var(--color-text, #2d3436);
  line-height: 1.1;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.stats-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text-tertiary, #b2bec3);
  white-space: nowrap;
}

.stats-change {
  position: absolute;
  top: 8px;
  right: 8px;
  font-size: 10px;
  font-weight: 700;
  padding: 2px 6px;
  border-radius: 6px;
  display: inline-flex;
  align-items: center;
  gap: 2px;
  white-space: nowrap;
}

.stats-change.up {
  color: var(--color-error, #ff6b6b);
  background: var(--color-error-bg, #fff0f0);
}

.stats-change.down {
  color: var(--color-success, #7ec8a0);
  background: var(--color-success-bg, #f0faf4);
}

.card-decoration {
  position: absolute;
  bottom: -6px;
  right: 0;
  width: 56px;
  height: 56px;
  pointer-events: none;
  color: var(--card-color);
  opacity: 0.06;
  display: flex;
  align-items: center;
  justify-content: center;
}
</style>
