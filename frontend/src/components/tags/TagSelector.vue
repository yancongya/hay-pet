<script setup lang="ts">
import { computed } from 'vue'
import type { UserTag } from '@/api/userTags'
const props = defineProps<{ tags: UserTag[]; modelValue: string[]; disabled?: boolean }>()
const emit = defineEmits<{ 'update:modelValue': [ids: string[]] }>()
const selected = computed(() => new Set(props.modelValue))
function toggle(id:string){const next=new Set(props.modelValue);next.has(id)?next.delete(id):next.add(id);emit('update:modelValue',[...next])}
</script>
<template><div class="tag-selector"><button v-for="tag in tags" :key="tag.id" type="button" :disabled="disabled" :class="{selected:selected.has(tag.id)}" :style="{ '--tag-color': tag.color || '#64748b' }" @click="toggle(tag.id)">{{ tag.name }}</button></div></template>
<style scoped>.tag-selector{display:flex;flex-wrap:wrap;gap:8px}.tag-selector button{padding:6px 10px;border:1px solid var(--tag-color);border-radius:6px;background:var(--color-bg-elevated);color:var(--tag-color);cursor:pointer;min-height:auto!important}.tag-selector button.selected{background:var(--tag-color);color:white}</style>
