<script setup lang="ts">
import PetSidebar from '@/components/pet/PetSidebar.vue'
</script>

<template>
  <a-layout style="min-height: 100vh; background: #fafafa">
    <PetSidebar />
    <a-layout style="margin-left: 240px">
      <a-layout-content style="padding: 0">
        <router-view v-slot="{ Component }">
          <transition name="fade" mode="out-in">
            <component :is="Component" />
          </transition>
        </router-view>
      </a-layout-content>
    </a-layout>
  </a-layout>
</template>

<style scoped>
.fade-enter-active,
.fade-leave-active {
  transition: opacity 0.15s ease;
}

.fade-enter-from,
.fade-leave-to {
  opacity: 0;
}
</style>
