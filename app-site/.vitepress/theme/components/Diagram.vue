<script setup lang="ts">
import { withBase } from 'vitepress'

// One of the repository's architecture diagrams (SVG), with a base-path-safe URL and a caption.
defineProps<{ name: string; alt: string; caption?: string; width?: number; height?: number }>()
</script>

<template>
  <figure class="diagram">
    <img :src="withBase(`/diagrams/${name}.svg`)" :alt="alt" :width="width" :height="height" loading="lazy" decoding="async" />
    <figcaption v-if="caption">{{ caption }}</figcaption>
  </figure>
</template>

<style scoped>
.diagram {
  margin: 24px 0;
  text-align: center;
}
.diagram img {
  max-width: 100%;
  height: auto;
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
  background: #0a0a10;
}
.diagram figcaption {
  margin-top: 8px;
  font-size: 13px;
  color: var(--vp-c-text-2);
}
</style>
