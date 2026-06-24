<script setup lang="ts">
import { type Component } from 'vue'
import { ArrowUp, ArrowDown } from 'lucide-vue-next'

interface Props {
  icon?: Component
  label: string
  value: string | number
  change?: string
  changeUp?: boolean
  color?: string
  path?: string
}

const props = withDefaults(defineProps<Props>(), {
  color: '#ff8c42',
})

const emit = defineEmits<{
  click: []
}>()

function handleClick() {
  if (props.path) {
    window.location.hash = props.path
  }
  emit('click')
}
</script>

<template>
  <div class="stats-card al-icon-wrapper" :style="{ '--card-color': color }" @click="handleClick">
    <div class="stats-icon">
      <component v-if="icon" :is="icon" :size="24" :stroke-width="2" class="icon-component" />
    </div>
    <div class="stats-content">
      <span class="stats-value">{{ value }}</span>
      <span class="stats-label">{{ label }}</span>
    </div>
    <div v-if="change" class="stats-change" :class="{ up: changeUp, down: !changeUp }">
      <ArrowUp v-if="changeUp" :size="14" />
      <ArrowDown v-else :size="14" />
      {{ change }}
    </div>
    <!-- 图标纹理装饰 -->
    <div class="card-decoration">
      <component v-if="icon" :is="icon" :size="64" :stroke-width="1" />
    </div>
  </div>
</template>

<style scoped>
.stats-card {
  position: relative;
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 18px 20px;
  background: linear-gradient(135deg, white 0%, var(--color-bg-warm, #fff8f0) 100%);
  border-radius: var(--sketch-radius, 14px 10px 16px 12px);
  border: 2px solid var(--color-border, #f0ebe3);
  overflow: hidden;
  transition: all var(--duration-normal, 0.3s) var(--ease-bounce, cubic-bezier(0.68, -0.55, 0.265, 1.55));
  cursor: pointer;
  box-shadow: var(--sketch-shadow, 2px 2px 0 rgba(255, 140, 66, 0.12));
  font-family: var(--font-handwrite, 'ZCOOL KuaiLe', cursive);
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
  width: 52px;
  height: 52px;
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  justify-content: center;
  background: linear-gradient(135deg, var(--card-color) 0%, var(--card-color) 100%);
  box-shadow: 1px 2px 0 rgba(0, 0, 0, 0.08);
  flex-shrink: 0;
  border: 2px solid rgba(255, 255, 255, 0.5);
}

.icon-component {
  color: white;
}

.stats-content {
  flex: 1;
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.stats-value {
  font-size: 24px;
  font-weight: 800;
  color: var(--color-text, #2d3436);
  line-height: 1.2;
  letter-spacing: -0.5px;
}

.stats-label {
  font-size: 13px;
  font-weight: 600;
  color: var(--color-text-tertiary, #b2bec3);
  margin-top: 2px;
}

.stats-change {
  position: absolute;
  top: 12px;
  right: 12px;
  font-size: 12px;
  font-weight: 700;
  padding: 4px 10px;
  border-radius: var(--sketch-radius-sm, 10px 8px 12px 10px);
  display: flex;
  align-items: center;
  gap: 4px;
  border: 1px solid currentColor;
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
  bottom: -8px;
  right: -4px;
  width: 72px;
  height: 72px;
  pointer-events: none;
  color: var(--card-color);
  opacity: 0.08;
  display: flex;
  align-items: center;
  justify-content: center;
}
</style>
