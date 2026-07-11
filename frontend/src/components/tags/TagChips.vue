<script setup lang="ts">
import type { ResolvedTag } from '@/utils/userTagResolver'
defineProps<{ tags: ResolvedTag[]; removable?: boolean }>()
defineEmits<{ remove: [id: string] }>()
</script>
<template><div class="tag-chips"><span v-for="tag in tags" :key="tag.id" class="tag-chip" :style="{ borderColor: tag.color, color: tag.color }">{{ tag.label }}<button v-if="removable" type="button" :aria-label="`移除${tag.label}`" @click="$emit('remove', tag.id)">×</button></span></div></template>
<style scoped>.tag-chips{display:flex;flex-wrap:wrap;gap:6px}.tag-chip{display:inline-flex;align-items:center;gap:4px;padding:3px 8px;border:1px solid;border-radius:6px;background:var(--color-bg-elevated);font-size:12px}.tag-chip button{border:0;background:transparent;color:inherit;cursor:pointer;padding:0;min-height:auto!important}</style>
