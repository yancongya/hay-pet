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
  border-radius: var(--sketch-radius);
  border: 2px solid var(--color-border);
  overflow: hidden;
  transition: all var(--duration-normal) var(--ease-bounce);
  cursor: pointer;
  box-shadow: var(--sketch-shadow);
  font-family: var(--font-handwrite);
  min-width: 0;
}

.stats-card:hover {
  border-color: var(--card-color);
  transform: translateY(-2px);
  box-shadow: var(--sketch-shadow);
}

.stats-card:active {
  transform: translateY(-1px);
  box-shadow: var(--sketch-shadow);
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
  color: var(--color-text$1);
  line-height: 1.1;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.stats-label {
  font-size: 12px;
  font-weight: 600;
  color: var(--color-text$1);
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
  color: var(--color-error$1);
  background: var(--color-error$1);
}

.stats-change.down {
  color: var(--color-success$1);
  background: var(--color-success$1);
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
