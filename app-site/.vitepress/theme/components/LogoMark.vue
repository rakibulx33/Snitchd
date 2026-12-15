<script setup lang="ts">
import { CURSOR, EAR, EAR_PIVOT, HEAD, PROMPT, VIEWBOX } from '../../../brand/mark.mjs'

// The living logo. The ear shows the mood: up = alert, slightly back = calm, flat = asleep.
// It takes its colour from `color` and its size from the parent. Decorative unless given a label.
withDefaults(defineProps<{ state?: 'alert' | 'calm' | 'sleep'; wake?: boolean; label?: string }>(), { state: 'alert' })
</script>

<template>
  <svg
    class="mark"
    :class="[state, { wake }]"
    :viewBox="VIEWBOX"
    :role="label ? 'img' : undefined"
    :aria-label="label"
    :aria-hidden="label ? undefined : 'true'"
  >
    <path fill="currentColor" fill-rule="evenodd" :d="`${HEAD} ${PROMPT} ${CURSOR}`" />
    <path fill="none" stroke="currentColor" stroke-width="3" stroke-linejoin="round" :d="HEAD" />
    <path class="ear" fill="currentColor" stroke="currentColor" stroke-width="3" stroke-linejoin="round" :d="EAR" :style="{ transformOrigin: `${EAR_PIVOT[0]}px ${EAR_PIVOT[1]}px` }" />
    <!-- Filling the cursor hole "closes" it: that is the blink. -->
    <path class="blink" fill="currentColor" :d="CURSOR" />
  </svg>
</template>

<style scoped>
.mark { display: block; width: 100%; height: auto; overflow: visible; }
.ear { transition: transform 0.45s cubic-bezier(0.3, 1.6, 0.5, 1); }
.calm .ear { transform: rotate(-16deg); }
.sleep .ear { transform: rotate(-38deg); }
.blink { opacity: 0; }
.wake .ear { animation: perk 0.9s 0.35s cubic-bezier(0.3, 1.5, 0.5, 1) backwards; }
.wake .blink { animation: blink 0.9s 1.2s steps(1) 3; }
@keyframes perk { from { transform: rotate(-38deg); } }
@keyframes blink { 50% { opacity: 1; } }
</style>
