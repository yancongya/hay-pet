<script setup lang="ts">
import { computed, onScopeDispose, ref, watch } from 'vue'
import { ImageOff } from 'lucide-vue-next'
import { ownedUploadPath } from '@/api/mediaAccess'
import { registerMediaExport, useMediaPlayback, useMediaSource } from '@/composables/useMediaSource'

defineOptions({ inheritAttrs: false })
const props = withDefaults(defineProps<{
  src?: string | null
  type?: 'img' | 'video' | 'audio'
  poster?: string
}>(), { type: 'img', src: '' })
const emit = defineEmits<{ error: [event: Event]; load: [event: Event] }>()
const root = ref<HTMLElement | null>(null)
const player = computed(() => props.type === 'img' ? null : root.value as HTMLMediaElement | null)
const access = useMediaPlayback(() => props.src, player)
const { src, loading, error } = access
const { src: posterSrc } = useMediaSource(() => props.poster)
const tag = computed(() => props.type === 'img' && !src.value ? 'span' : props.type)
const state = computed(() => loading.value ? 'loading' : error.value ? 'error' : 'ready')

async function ready() {
  await access.sourceReady()
}

let unregister: (() => void) | undefined
watch(root, element => {
  unregister?.()
  if (element) unregister = registerMediaExport(element, ready)
}, { flush: 'post' })
onScopeDispose(() => unregister?.())

watch(error, failed => { if (failed) emit('error', new Event('error')) })

async function failed() { await access.retry() }
function loaded(event: Event) {
  access.loaded()
  emit('load', event)
}
async function metadata(event: Event) {
  loaded(event)
  await access.loadedMetadata()
}
defineExpose({ ready, element: root })
</script>

<template>
  <component
    :is="tag"
    ref="root"
    v-bind="$attrs"
    :src="src || undefined"
    :poster="posterSrc || undefined"
    :data-media-source="props.src || ''"
    :data-media-state="state"
    :aria-busy="loading || undefined"
    :crossorigin="ownedUploadPath(props.src) || ownedUploadPath(props.poster) ? 'anonymous' : $attrs.crossorigin"
    referrerpolicy="no-referrer"
    @error="failed"
    @load="loaded"
    @loadedmetadata="metadata"
  ><slot v-if="tag === 'span'"><ImageOff v-if="error" :size="24" /></slot></component>
</template>
