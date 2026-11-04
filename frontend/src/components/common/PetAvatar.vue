<script setup lang="ts">
import { computed, type Component } from 'vue'
import { Cat, Dog, Bird, Fish, Rabbit, Mouse, PawPrint } from 'lucide-vue-next'
import { resolveMediaUrl } from '@/api/media'

interface Pet {
  avatar_url?: string
  type?: string
}

const props = withDefaults(defineProps<{
  pet?: Pet | null
  size?: number
}>(), {
  size: 40,
})

const petIcons: Record<string, Component> = {
  cat: Cat,
  dog: Dog,
  bird: Bird,
  fish: Fish,
  rabbit: Rabbit,
  hamster: Mouse,
  other: PawPrint,
}

const iconComponent = computed(() => {
  return petIcons[props.pet?.type || ''] || PawPrint
})

const iconSize = computed(() => Math.round(props.size * 0.5))
</script>

<template>
  <div class="pet-avatar" :style="{ width: size + 'px', height: size + 'px' }">
    <img v-if="pet?.avatar_url" :src="resolveMediaUrl(pet.avatar_url)" class="pet-avatar-img" />
    <component v-else :is="iconComponent" :size="iconSize" :stroke-width="1.5" class="pet-avatar-icon" />
  </div>
</template>

<style scoped>
.pet-avatar {
  border-radius: 50%;
  background: var(--color-primary-bg);
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
  overflow: hidden;
  vertical-align: middle;
}

.pet-avatar-img {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.pet-avatar-icon {
  color: var(--color-primary);
}
</style>
