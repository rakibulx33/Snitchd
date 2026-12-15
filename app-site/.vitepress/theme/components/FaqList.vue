<script setup lang="ts">
import { withBase } from 'vitepress'
import { faqs } from '../data/faq'

// Accordion built on native <details>: works without JavaScript and is keyboard accessible.
defineProps<{ limit?: number }>()
</script>

<template>
  <div class="faq">
    <details v-for="f in faqs.slice(0, limit ?? faqs.length)" :key="f.q" v-reveal>
      <summary>{{ f.q }}</summary>
      <p>
        {{ f.a }}
        <a v-if="f.link" :href="withBase(f.link.href)">{{ f.link.text }} →</a>
      </p>
    </details>
  </div>
</template>

<style scoped>
.faq { display: grid; gap: 10px; }
details {
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
  background: var(--vp-c-bg-elv);
  transition: border-color 0.15s;
}
details[open] { border-color: var(--snitchd-accent); }
summary {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  min-height: 56px;
  padding: 0 20px;
  font-weight: 600;
  cursor: pointer;
  list-style: none;
}
summary::-webkit-details-marker { display: none; }
summary::after {
  content: '+';
  flex: none;
  font-size: 22px;
  line-height: 1;
  color: var(--vp-c-brand-1);
  transition: transform 0.2s;
}
details[open] summary::after { transform: rotate(45deg); }
p { margin: 0; padding: 0 20px 18px; line-height: 1.7; color: var(--vp-c-text-2); }
p a { margin-left: 6px; font-weight: 600; white-space: nowrap; }
</style>
