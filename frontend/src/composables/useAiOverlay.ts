import { ref } from 'vue'

const isAiOverlayOpen = ref(false)

export function useAiOverlay() {
  function openAiOverlay() {
    isAiOverlayOpen.value = true
  }

  function closeAiOverlay() {
    isAiOverlayOpen.value = false
  }

  return {
    isAiOverlayOpen,
    openAiOverlay,
    closeAiOverlay,
  }
}
