<script setup lang="ts">
import { withBase } from 'vitepress'

// A real repository screenshot with a caption. All screenshots use invented demo data.
defineProps<{ name: string; alt: string; caption?: string }>()
</script>

<template>
  <figure class="shot">
    <img :src="withBase(`/images/${name}.png`)" :alt="alt" width="1719" height="1068" loading="lazy" decoding="async" />
    <figcaption v-if="caption">{{ caption }} <span class="demo">(demo data)</span></figcaption>
  </figure>
</template>

<style scoped>
.shot {
  margin: 20px 0;
}
.shot img {
  display: block;
  width: 100%;
  height: auto;
  border: 1px solid var(--vp-c-divider);
  border-radius: 10px;
  background: #0c0f18;
}
.shot figcaption {
  margin-top: 8px;
  font-size: 13px;
  color: var(--vp-c-text-2);
}
.demo {
  color: var(--vp-c-text-3);
}
</style>
