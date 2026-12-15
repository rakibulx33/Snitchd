<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from 'vue'

// Counts up to `to` once when scrolled into view. Server render and reduced-motion show the final number.
const props = withDefaults(defineProps<{ to: number; duration?: number }>(), { duration: 1200 })
const el = ref<HTMLElement | null>(null)
const shown = ref(props.to)
let io: IntersectionObserver | undefined
let raf = 0

onMounted(() => {
  if (typeof IntersectionObserver === 'undefined') return
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
  shown.value = 0
  io = new IntersectionObserver(([entry]) => {
    if (!entry.isIntersecting) return
    io?.disconnect()
    const start = performance.now()
    const tick = (now: number) => {
      const t = Math.min(1, (now - start) / props.duration)
      shown.value = Math.round(props.to * (1 - Math.pow(1 - t, 3)))
      if (t < 1) raf = requestAnimationFrame(tick)
    }
    raf = requestAnimationFrame(tick)
  })
  if (el.value) io.observe(el.value)
})
onBeforeUnmount(() => {
  io?.disconnect()
  cancelAnimationFrame(raf)
})
</script>

<template>
  <span ref="el">{{ shown }}</span>
</template>
