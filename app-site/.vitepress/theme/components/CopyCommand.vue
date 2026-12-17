<script setup lang="ts">
import { ref } from 'vue'

// A terminal-style command box with a working copy button (used on the landing page).
// `lines` are shown with a "$" prompt; copying puts the plain commands on the clipboard.
// `prompt` is the symbol shown before each line: "$" for a Unix shell, "PS>" for PowerShell.
const props = withDefaults(defineProps<{ lines: string[]; label?: string; prompt?: string }>(), { prompt: '$' })

const copied = ref(false)
let timer: ReturnType<typeof setTimeout> | undefined

async function copy() {
  const text = props.lines.join('\n')
  try {
    await navigator.clipboard.writeText(text)
  } catch {
    // Fallback for non-secure contexts or older browsers.
    const area = document.createElement('textarea')
    area.value = text
    area.setAttribute('readonly', '')
    area.style.position = 'fixed'
    area.style.opacity = '0'
    document.body.appendChild(area)
    area.select()
    document.execCommand('copy')
    document.body.removeChild(area)
  }
  copied.value = true
  clearTimeout(timer)
  timer = setTimeout(() => (copied.value = false), 1800)
}
</script>

<template>
  <div class="cmd">
    <pre class="cmd-body" tabindex="0" :aria-label="label ?? 'Terminal commands'"><code><span v-for="(l, i) in lines" :key="i" class="cmd-line"><span class="cmd-prompt" aria-hidden="true">{{ prompt }} </span>{{ l }}
</span></code></pre>
    <button class="cmd-copy" type="button" :aria-label="copied ? 'Copied' : 'Copy commands'" @click="copy">
      <svg v-if="!copied" viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15V6a2 2 0 0 1 2-2h9"/></svg>
      <svg v-else viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2.4" aria-hidden="true"><path d="m5 12 5 5 9-10"/></svg>
      <span>{{ copied ? 'Copied' : 'Copy' }}</span>
    </button>
  </div>
</template>

<style scoped>
.cmd {
  --snitchd-cyan: #28d9e8; /* always on a dark terminal */
  position: relative;
  background: var(--snitchd-terminal-bg);
  border: 1px solid var(--vp-c-divider);
  border-radius: 10px;
}
.cmd-body {
  margin: 0;
  padding: 16px 96px 16px 18px;
  overflow-x: auto;
  font-family: var(--vp-font-family-mono);
  font-size: 14px;
  line-height: 1.75;
  color: #e9e9f0;
}
.cmd-line {
  display: block;
  white-space: pre;
}
.cmd-prompt {
  color: var(--snitchd-cyan);
  user-select: none;
}
.cmd-copy {
  position: absolute;
  top: 10px;
  right: 10px;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  min-height: 36px;
  padding: 0 12px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 8px;
  background: rgba(255, 255, 255, 0.04);
  color: #d8d8e2;
  font-size: 13px;
  cursor: pointer;
  transition: border-color 0.15s, color 0.15s, background 0.15s;
}
.cmd-copy:hover,
.cmd-copy:focus-visible {
  border-color: var(--vp-c-brand-1);
  color: #fff;
  background: rgba(139, 53, 255, 0.18);
}
/* Phones: the button gets its own row, so it never covers a command. */
@media (max-width: 560px) {
  .cmd-body {
    padding: 62px 18px 16px;
  }
  .cmd-copy {
    min-height: 44px;
  }
}
</style>
