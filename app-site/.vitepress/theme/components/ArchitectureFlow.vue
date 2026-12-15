<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from 'vue'
import { withBase } from 'vitepress'

// Mirrors the real sampling cycle in bin/snitchd (cmd_sample) and docs/ARCHITECTURE.md.
const steps = [
  {
    n: '1',
    title: 'Cron or systemd timer',
    file: 'snitchd install',
    text: 'Runs snitchd sample every few minutes (default 5). A flock lock skips a run if the previous one is still going.',
  },
  {
    n: '2',
    title: 'Linux /proc collectors',
    file: 'lib/mem.sh · proc.sh · cpu.sh',
    text: 'Read the kernel directly from /proc, without ps, top or free. Disk space comes from df.',
  },
  {
    n: '3',
    title: 'Monitoring logic',
    file: 'lib/rules.sh',
    text: 'Compares each reading with your limits. CPU, zombie and leftover rules need two samples in a row.',
  },
  {
    n: '4',
    title: 'State and CSV history',
    file: '~/.local/state/snitchd',
    text: 'memory.csv, cpu.csv, procs.csv and events.csv, plus cool-down markers, trimmed at 100,000 rows.',
  },
  {
    n: '5',
    title: 'Alerts and reports',
    file: 'lib/notify.sh · report.sh',
    text: 'Telegram or email, a daily summary, and an optional heartbeat ping to an outside service.',
  },
]

// One sample travels through the five parts in order. It runs once when the section comes into view
// (under five seconds) and again only when the visitor asks for it.
const at = ref(-1)
const flow = ref<HTMLElement | null>(null)
let timer: ReturnType<typeof setTimeout> | undefined
let io: IntersectionObserver | undefined

function run() {
  clearTimeout(timer)
  at.value = 0
  const next = () => {
    at.value = at.value + 1 < steps.length ? at.value + 1 : -1
    if (at.value >= 0) timer = setTimeout(next, 850)
  }
  timer = setTimeout(next, 850)
}
onMounted(() => {
  if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) return
  io = new IntersectionObserver(([e]) => {
    if (!e.isIntersecting) return
    io?.disconnect()
    run()
  }, { threshold: 0.5 })
  if (flow.value) io.observe(flow.value)
})
onBeforeUnmount(() => {
  clearTimeout(timer)
  io?.disconnect()
})
</script>

<template>
  <section class="arch" aria-labelledby="arch-title">
    <div class="wrap">
      <h2 id="arch-title">One small check, every five minutes.</h2>
      <p class="sub">
        Each check is called a sample. The dashboard and the Telegram bot read the same state and are
        the only things that act on processes, and only when you ask.
      </p>

      <ol ref="flow" class="flow">
        <li v-for="(s, i) in steps" :key="s.n" class="step" :class="{ on: at === i }">
          <span class="num" aria-hidden="true">{{ s.n }}</span>
          <h3>{{ s.title }}</h3>
          <code>{{ s.file }}</code>
          <p>{{ s.text }}</p>
        </li>
      </ol>

      <button type="button" class="run" :disabled="at >= 0" @click="run">{{ at >= 0 ? 'Sampling…' : 'Run a sample' }}</button>

      <div class="acts">
        <div class="acts-line" aria-hidden="true" />
        <div class="acts-grid">
          <div class="act">
            <h3>Terminal dashboard</h3>
            <p>Reads the state folder and /proc live. Pause or kill a process after you confirm.</p>
          </div>
          <div class="act">
            <h3>Telegram bot (optional)</h3>
            <p>Answers commands from your private chat and handles one-time alert buttons.</p>
          </div>
        </div>
      </div>

      <p class="more">
        <a :href="withBase('/getting-started/how-it-works')">Read the full walkthrough</a>
        <a :href="withBase('/development/architecture')">Architecture diagrams</a>
      </p>
    </div>
  </section>
</template>

<style scoped>
.arch {
  padding: 72px 24px;
  background: var(--vp-c-bg-alt);
  border-top: 1px solid var(--vp-c-divider);
  border-bottom: 1px solid var(--vp-c-divider);
}
.wrap {
  max-width: 1152px;
  margin: 0 auto;
}
h2 {
  margin: 0;
  border: 0 !important;
  padding: 0 !important;
  font-size: var(--size-section);
  line-height: 1.08;
}
.sub {
  max-width: 680px;
  margin: 12px 0 36px;
  color: var(--vp-c-text-2);
  line-height: 1.7;
}
.flow {
  display: grid;
  grid-template-columns: repeat(5, minmax(0, 1fr));
  gap: 18px;
  margin: 0;
  padding: 0;
  list-style: none;
}
.step {
  position: relative;
  padding: 18px 16px 16px;
  background: var(--vp-c-bg-elv);
  border: 1px solid var(--vp-c-divider);
  border-radius: 12px;
}
/* the part a sample is passing through */
.step::after {
  content: '';
  position: absolute;
  inset: -1px;
  border: 2px solid var(--vp-c-brand-1);
  border-radius: inherit;
  opacity: 0;
  transition: opacity 0.25s;
  pointer-events: none;
}
.step.on::after {
  opacity: 1;
}
.run {
  min-height: 44px;
  margin-top: 20px;
  padding: 0 18px;
  border: 1px solid var(--vp-c-divider);
  border-radius: 10px;
  font-weight: 600;
  cursor: pointer;
  transition: border-color 0.15s;
}
.run:hover {
  border-color: var(--vp-c-brand-1);
}
.run:disabled {
  color: var(--vp-c-text-2);
  cursor: default;
}
.num {
  display: inline-grid;
  place-items: center;
  width: 28px;
  height: 28px;
  margin-bottom: 10px;
  border-radius: 8px;
  background: var(--vp-c-brand-soft);
  color: var(--vp-c-brand-1);
  font-weight: 700;
  font-size: 13px;
  transition: background-color 0.25s, color 0.25s;
}
.on .num {
  background: #7a2bff;
  color: #fff;
}
h3 {
  margin: 0 0 6px;
  font-size: 15px;
  letter-spacing: 0;
}
code {
  display: block;
  margin-bottom: 8px;
  font-size: 11.5px;
  color: var(--snitchd-cyan);
  background: transparent;
  padding: 0;
  overflow-wrap: anywhere;
}
.step p {
  margin: 0;
  font-size: 13px;
  line-height: 1.6;
  color: var(--vp-c-text-2);
}
.acts {
  margin-top: 26px;
}
.acts-line {
  height: 26px;
  margin: 0 auto;
  width: 1px;
  background: repeating-linear-gradient(to bottom, var(--vp-c-divider) 0 4px, transparent 4px 8px);
}
.acts-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 18px;
}
.act {
  padding: 16px;
  border: 1px dashed var(--snitchd-border);
  border-radius: 12px;
}
.act h3 {
  margin-bottom: 4px;
}
.act p {
  margin: 0;
  font-size: 13px;
  color: var(--vp-c-text-2);
  line-height: 1.6;
}
.more {
  display: flex;
  flex-wrap: wrap;
  gap: 20px;
  margin: 28px 0 0;
}
.more a {
  display: inline-flex;
  align-items: center;
  min-height: 44px;
  font-weight: 600;
  text-decoration: none;
}
@media (max-width: 1024px) {
  .flow {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}
@media (max-width: 560px) {
  .flow,
  .acts-grid {
    grid-template-columns: minmax(0, 1fr);
  }
}
</style>
