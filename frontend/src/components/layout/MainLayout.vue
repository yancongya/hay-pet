<script setup lang="ts">
import Sidebar from './Sidebar.vue'
</script>

<template>
  <a-layout style="min-height: 100vh">
    <Sidebar />
    <a-layout :style="{ marginLeft: '240px' }">
      <a-layout-content style="padding: 24px; min-height: calc(100vh - 64px)">
        <router-view />
      </a-layout-content>
    </a-layout>
  </a-layout>
</template>
